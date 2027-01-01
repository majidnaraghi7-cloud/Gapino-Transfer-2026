-- Gapino private chat request gate
-- 6 free new requests per Tehran calendar day; then 10 coins per new request.
-- This migration is intentionally isolated on a feature branch and MUST NOT be
-- applied to production until the migration-history reconciliation is complete.

begin;

alter table public.gold_transactions
  drop constraint if exists gold_transactions_transaction_type_check;

alter table public.gold_transactions
  add constraint gold_transactions_transaction_type_check
  check (transaction_type = any (array[
    'reward','purchase','refund','admin_adjustment','gift_sent','gift_received','chat_request'
  ]::text[]));

create or replace function private.apply_wallet_bucket_ledger_delta()
returns trigger
language plpgsql
security definer
set search_path to 'pg_catalog', 'pg_temp'
as $function$
declare
  v_balance bigint;
  v_purchased bigint;
  v_bonus bigint;
  v_amount bigint := new.amount;
  v_take_bonus bigint;
  v_take_purchased bigint;
begin
  if v_amount is null or v_amount = 0 then
    raise exception 'Wallet ledger amount must be non-zero';
  end if;

  select wa.balance, wa.purchased_balance, wa.bonus_balance
    into v_balance, v_purchased, v_bonus
  from public.wallet_accounts wa
  where wa.user_id = new.user_id
  for update;

  if not found then
    raise exception 'Wallet account missing for ledger transaction';
  end if;

  if v_balance <> new.balance_after then
    raise exception 'Wallet ledger balance does not match wallet account';
  end if;

  if v_amount > 0 then
    if new.transaction_type in ('purchase', 'refund') then
      v_purchased := v_purchased + v_amount;
    elsif new.transaction_type in ('reward', 'admin_adjustment', 'gift_received') then
      v_bonus := v_bonus + v_amount;
    else
      raise exception 'Unsupported positive wallet transaction type: %', new.transaction_type;
    end if;
  else
    v_amount := -v_amount;

    if new.transaction_type = 'refund' then
      if v_purchased < v_amount then
        raise exception 'Purchased coin balance is insufficient; manual refund review required';
      end if;
      v_purchased := v_purchased - v_amount;
    elsif new.transaction_type in ('purchase', 'gift_sent', 'admin_adjustment', 'chat_request') then
      -- Spend promotional/bonus coins first, preserving purchased coins where possible.
      v_take_bonus := least(v_bonus, v_amount);
      v_take_purchased := v_amount - v_take_bonus;

      if v_purchased < v_take_purchased then
        raise exception 'Insufficient total coin balance';
      end if;

      v_bonus := v_bonus - v_take_bonus;
      v_purchased := v_purchased - v_take_purchased;
    else
      raise exception 'Unsupported negative wallet transaction type: %', new.transaction_type;
    end if;
  end if;

  update public.wallet_accounts
  set purchased_balance = v_purchased,
      bonus_balance = v_bonus
  where user_id = new.user_id;

  return new;
end;
$function$;

create table public.private_chat_requests (
  id uuid primary key default gen_random_uuid(),
  requester_id uuid not null references public.profiles(id) on delete cascade,
  recipient_id uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending'
    check (status in ('pending','accepted','declined')),
  intro_message text,
  charged_coins smallint not null default 0
    check (charged_coins in (0,10)),
  idempotency_key uuid not null,
  conversation_id uuid references public.conversations(id) on delete set null,
  created_at timestamptz not null default now(),
  responded_at timestamptz,
  constraint private_chat_requests_distinct_users check (requester_id <> recipient_id),
  constraint private_chat_requests_intro_length check (
    intro_message is null or char_length(intro_message) <= 500
  ),
  constraint private_chat_requests_idempotency_unique unique (requester_id,idempotency_key)
);

create unique index private_chat_requests_one_pending_pair
  on public.private_chat_requests(requester_id,recipient_id)
  where status = 'pending';

create index private_chat_requests_recipient_pending
  on public.private_chat_requests(recipient_id,created_at desc)
  where status = 'pending';

create index private_chat_requests_requester_created
  on public.private_chat_requests(requester_id,created_at desc);

alter table public.private_chat_requests enable row level security;

drop policy if exists private_chat_requests_select_participant
  on public.private_chat_requests;
create policy private_chat_requests_select_participant
  on public.private_chat_requests
  for select to authenticated
  using (requester_id = (select auth.uid()) or recipient_id = (select auth.uid()));

revoke all on table public.private_chat_requests from public, anon, authenticated;
grant select on public.private_chat_requests to authenticated;

-- Direct conversation membership can no longer be created by a client-side
-- INSERT. The recipient is added only by the acceptance RPC below.
drop policy if exists conversation_members_insert_authorized
  on public.conversation_members;
create policy conversation_members_insert_authorized
  on public.conversation_members
  for insert to authenticated
  with check (
    (
      user_id = (select auth.uid())
      and exists (
        select 1
        from public.conversations c
        where c.id = conversation_members.conversation_id
          and (
            (c.kind = 'direct' and c.created_by = (select auth.uid()))
            or
            (c.kind = 'group' and private.is_group_member(c.group_id))
          )
      )
    )
    or
    (
      exists (
        select 1
        from public.conversations c
        where c.id = conversation_members.conversation_id
          and c.kind = 'group'
          and private.can_manage_group(c.group_id)
      )
      and exists (
        select 1
        from public.group_members gm
        join public.conversations c on c.group_id = gm.group_id
        where c.id = conversation_members.conversation_id
          and gm.user_id = conversation_members.user_id
          and gm.status = 'active'
      )
    )
  );

create or replace function private.send_private_chat_request(
  p_peer_id uuid,
  p_idempotency_key uuid,
  p_intro_message text default null,
  p_allow_charge boolean default false
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_wallet_balance bigint;
  v_new_balance bigint;
  v_used_today integer;
  v_cost smallint;
  v_day_start timestamptz;
  v_request_at timestamptz;
  v_request public.private_chat_requests%rowtype;
  v_conversation_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  if p_peer_id is null or p_peer_id = v_user_id or p_idempotency_key is null then
    raise exception 'Invalid private chat request parameters';
  end if;
  if p_intro_message is not null and char_length(p_intro_message) > 500 then
    raise exception 'Intro message is too long';
  end if;

  perform private.lock_social_pair(v_user_id, p_peer_id);

  if private.is_blocked_pair(v_user_id, p_peer_id) then
    raise exception 'Conversation unavailable due to block settings';
  end if;

  select c.id into v_conversation_id
  from public.conversations c
  join public.conversation_members mine
    on mine.conversation_id = c.id and mine.user_id = v_user_id
  join public.conversation_members peer
    on peer.conversation_id = c.id and peer.user_id = p_peer_id
  where c.kind = 'direct' and c.group_id is null
  order by c.created_at
  limit 1;

  if v_conversation_id is not null then
    return jsonb_build_object(
      'status','already_connected',
      'conversation_id',v_conversation_id,
      'charged_coins',0
    );
  end if;

  perform private.ensure_wallet(v_user_id);
  select wa.balance into v_wallet_balance
  from public.wallet_accounts wa
  where wa.user_id = v_user_id
  for update;

  select * into v_request
  from public.private_chat_requests r
  where r.requester_id = v_user_id
    and r.idempotency_key = p_idempotency_key;
  if found then
    if v_request.recipient_id <> p_peer_id then
      raise exception 'Idempotency key was already used for a different recipient';
    end if;
    return jsonb_build_object(
      'status',v_request.status,
      'request_id',v_request.id,
      'charged_coins',v_request.charged_coins,
      'conversation_id',v_request.conversation_id
    );
  end if;

  if exists (
    select 1 from public.gold_transactions gt
    where gt.user_id = v_user_id and gt.idempotency_key = p_idempotency_key
  ) then
    raise exception 'Idempotency key was already used by another wallet operation';
  end if;

  select * into v_request
  from public.private_chat_requests r
  where r.requester_id = v_user_id
    and r.recipient_id = p_peer_id
    and r.status = 'pending'
  limit 1;
  if found then
    return jsonb_build_object(
      'status','request_pending',
      'request_id',v_request.id,
      'charged_coins',v_request.charged_coins
    );
  end if;

  select * into v_request
  from public.private_chat_requests r
  where r.requester_id = p_peer_id
    and r.recipient_id = v_user_id
    and r.status = 'pending'
  limit 1;
  if found then
    return jsonb_build_object(
      'status','incoming_request',
      'request_id',v_request.id,
      'charged_coins',0
    );
  end if;

  -- Profile discoverability is required only for a genuinely new request.
  -- Existing conversations and idempotent retries remain usable if visibility
  -- settings change after the original request or acceptance.
  if not exists (
    select 1 from public.profiles p
    where p.id = p_peer_id
      and p.visibility = 'public'
      and p.discoverable_by_username is true
  ) then
    raise exception 'Profile unavailable';
  end if;

  -- Capture wall-clock time only after the sender wallet lock has been acquired.
  -- now() is the transaction start time and can be stale after lock contention
  -- across Tehran midnight.
  v_request_at := clock_timestamp();
  v_day_start :=
    date_trunc('day', v_request_at at time zone 'Asia/Tehran')
    at time zone 'Asia/Tehran';

  select count(*)::integer into v_used_today
  from public.private_chat_requests r
  where r.requester_id = v_user_id
    and r.created_at >= v_day_start
    and r.created_at < v_day_start + interval '1 day';

  v_cost := case when v_used_today < 6 then 0 else 10 end;

  if v_cost > 0 and not coalesce(p_allow_charge,false) then
    return jsonb_build_object(
      'status','charge_required',
      'required_coins',10,
      'free_requests_used',v_used_today,
      'free_requests_remaining',0
    );
  end if;

  if v_wallet_balance < v_cost then
    raise exception 'Insufficient coin balance';
  end if;

  insert into public.private_chat_requests(
    requester_id,recipient_id,intro_message,charged_coins,idempotency_key,created_at
  )
  values(
    v_user_id,p_peer_id,nullif(btrim(p_intro_message),''),v_cost,p_idempotency_key,v_request_at
  )
  returning * into v_request;

  if v_cost > 0 then
    v_new_balance := v_wallet_balance - v_cost;
    update public.wallet_accounts
      set balance = v_new_balance, updated_at = now()
      where user_id = v_user_id;

    insert into public.gold_transactions(
      user_id,amount,balance_after,transaction_type,description,reference_id,idempotency_key
    )
    values(
      v_user_id,-v_cost,v_new_balance,'chat_request',
      'هزینه درخواست گفت‌وگوی خصوصی',v_request.id,p_idempotency_key
    );
  end if;

  insert into public.notifications(
    user_id,actor_id,kind,title,body,target_type,target_id
  )
  values(
    p_peer_id,v_user_id,'system','درخواست گفت‌وگوی خصوصی',
    'یک کاربر برای شروع گفت‌وگوی خصوصی با شما درخواست فرستاده است.',
    'profile',v_user_id
  );

  return jsonb_build_object(
    'status','request_sent',
    'request_id',v_request.id,
    'charged_coins',v_cost,
    'free_requests_used',v_used_today + 1,
    'free_requests_remaining',greatest(0,5 - v_used_today)
  );
end;
$function$;

create or replace function private.accept_private_chat_request(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_request public.private_chat_requests%rowtype;
  v_conversation_id uuid;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select * into v_request
  from public.private_chat_requests r
  where r.id = p_request_id;
  if not found or v_request.recipient_id <> v_user_id then
    raise exception 'Private chat request unavailable';
  end if;

  perform private.lock_social_pair(v_request.requester_id,v_request.recipient_id);

  select * into v_request
  from public.private_chat_requests r
  where r.id = p_request_id
  for update;

  if v_request.status = 'accepted' then
    return jsonb_build_object(
      'status','accepted',
      'conversation_id',v_request.conversation_id
    );
  end if;
  if v_request.status <> 'pending' then
    raise exception 'Private chat request is no longer pending';
  end if;
  if private.is_blocked_pair(v_request.requester_id,v_request.recipient_id) then
    raise exception 'Conversation unavailable due to block settings';
  end if;

  select c.id into v_conversation_id
  from public.conversations c
  join public.conversation_members mine
    on mine.conversation_id = c.id and mine.user_id = v_request.requester_id
  join public.conversation_members peer
    on peer.conversation_id = c.id and peer.user_id = v_request.recipient_id
  where c.kind = 'direct' and c.group_id is null
  order by c.created_at
  limit 1;

  if v_conversation_id is null then
    insert into public.conversations(created_by,kind,group_id)
    values(v_user_id,'direct',null)
    returning id into v_conversation_id;

    -- Both participants must be members before the request is marked accepted.
    -- The RPC runs with its privileged owner; clients cannot add the peer directly.
    insert into public.conversation_members(conversation_id,user_id,role)
    values
      (v_conversation_id,v_request.requester_id,'member'),
      (v_conversation_id,v_request.recipient_id,'member');
  end if;

  update public.private_chat_requests
  set status = 'accepted',
      conversation_id = v_conversation_id,
      responded_at = now()
  where id = p_request_id;

  insert into public.notifications(
    user_id,actor_id,kind,title,body,target_type,target_id
  )
  values(
    v_request.requester_id,v_user_id,'system','درخواست گفت‌وگو پذیرفته شد',
    'درخواست گفت‌وگوی خصوصی شما پذیرفته شد؛ اکنون می‌توانید گفتگو را آغاز کنید.',
    'conversation',v_conversation_id
  );

  return jsonb_build_object(
    'status','accepted',
    'conversation_id',v_conversation_id
  );
end;
$function$;

create or replace function private.decline_private_chat_request(p_request_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_user_id uuid := auth.uid();
  v_request public.private_chat_requests%rowtype;
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;

  select * into v_request
  from public.private_chat_requests r
  where r.id = p_request_id;
  if not found or v_request.recipient_id <> v_user_id then
    raise exception 'Private chat request unavailable';
  end if;

  perform private.lock_social_pair(v_request.requester_id,v_request.recipient_id);

  select * into v_request
  from public.private_chat_requests r
  where r.id = p_request_id
  for update;

  if v_request.status = 'declined' then
    return jsonb_build_object('status','declined','request_id',v_request.id);
  end if;
  if v_request.status <> 'pending' then
    raise exception 'Private chat request is no longer pending';
  end if;

  update public.private_chat_requests
  set status = 'declined', responded_at = now()
  where id = p_request_id;

  insert into public.notifications(
    user_id,actor_id,kind,title,body,target_type,target_id
  )
  values(
    v_request.requester_id,v_user_id,'system','درخواست گفت‌وگو رد شد',
    'درخواست گفت‌وگوی خصوصی شما پذیرفته نشد.',
    'profile',v_user_id
  );

  return jsonb_build_object('status','declined','request_id',p_request_id);
end;
$function$;

revoke all on function private.send_private_chat_request(uuid,uuid,text,boolean) from public, anon, authenticated;
revoke all on function private.accept_private_chat_request(uuid) from public, anon, authenticated;
revoke all on function private.decline_private_chat_request(uuid) from public, anon, authenticated;
revoke all on function private.get_or_create_direct_conversation(uuid) from public, anon, authenticated;
revoke all on function public.get_or_create_direct_conversation(uuid) from public, anon, authenticated;

create or replace function public.send_private_chat_request(
  p_peer_id uuid,
  p_idempotency_key uuid,
  p_intro_message text default null,
  p_allow_charge boolean default false
)
returns jsonb
language sql
security definer
set search_path to ''
as $function$
  select private.send_private_chat_request(
    p_peer_id,p_idempotency_key,p_intro_message,p_allow_charge
  );
$function$;

create or replace function public.accept_private_chat_request(p_request_id uuid)
returns jsonb
language sql
security definer
set search_path to ''
as $function$
  select private.accept_private_chat_request(p_request_id);
$function$;

create or replace function public.decline_private_chat_request(p_request_id uuid)
returns jsonb
language sql
security definer
set search_path to ''
as $function$
  select private.decline_private_chat_request(p_request_id);
$function$;

revoke all on function public.send_private_chat_request(uuid,uuid,text,boolean) from public, anon;
revoke all on function public.accept_private_chat_request(uuid) from public, anon;
revoke all on function public.decline_private_chat_request(uuid) from public, anon;
grant execute on function public.send_private_chat_request(uuid,uuid,text,boolean) to authenticated;
grant execute on function public.accept_private_chat_request(uuid) to authenticated;
grant execute on function public.decline_private_chat_request(uuid) to authenticated;

commit;
