begin;

create or replace function private.transfer_wallet_coins(
  p_recipient_id uuid,
  p_amount bigint,
  p_request_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_sender uuid := auth.uid();
  v_sender_balance bigint;
  v_recipient_balance bigint;
  v_sender_after bigint;
  v_recipient_after bigint;
  v_existing_balance bigint;
  v_gift_id uuid;
begin
  if v_sender is null then
    raise exception 'Authentication required';
  end if;
  if p_recipient_id is null or p_recipient_id = v_sender then
    raise exception 'Invalid recipient';
  end if;
  if p_amount is null or p_amount <= 0 then
    raise exception 'Amount must be positive';
  end if;
  if p_request_id is null then
    raise exception 'Request ID is required';
  end if;
  if not exists (select 1 from public.profiles p where p.id = p_recipient_id) then
    raise exception 'Recipient does not exist';
  end if;
  if private.is_blocked_pair(v_sender, p_recipient_id) then
    raise exception 'Gift transfer is unavailable';
  end if;

  -- Create both wallets, then lock them in a deterministic order to avoid deadlocks.
  perform private.ensure_wallet(v_sender);
  perform private.ensure_wallet(p_recipient_id);
  perform 1
    from public.wallet_accounts wa
    where wa.user_id in (v_sender, p_recipient_id)
    order by wa.user_id
    for update;

  -- Re-check idempotency after locking the sender wallet.
  if exists (
    select 1 from public.gold_transactions gt
    where gt.user_id = v_sender and gt.idempotency_key = p_request_id
  ) then
    select gt.balance_after into v_existing_balance
    from public.gold_transactions gt
    where gt.user_id = v_sender and gt.idempotency_key = p_request_id;
    return jsonb_build_object('status','already_processed','balance',v_existing_balance);
  end if;

  select wa.balance into v_sender_balance
  from public.wallet_accounts wa where wa.user_id = v_sender;
  select wa.balance into v_recipient_balance
  from public.wallet_accounts wa where wa.user_id = p_recipient_id;

  if v_sender_balance < p_amount then
    raise exception 'Insufficient coin balance';
  end if;

  v_sender_after := v_sender_balance - p_amount;
  v_recipient_after := v_recipient_balance + p_amount;

  update public.wallet_accounts
    set balance = v_sender_after, updated_at = now()
    where user_id = v_sender;
  update public.wallet_accounts
    set balance = v_recipient_after, updated_at = now()
    where user_id = p_recipient_id;

  insert into public.gold_transactions
    (user_id,amount,balance_after,transaction_type,description,reference_id,idempotency_key)
  values
    (v_sender,-p_amount,v_sender_after,'gift_sent','هدیه سکه به کاربر دیگر',p_recipient_id,p_request_id),
    (p_recipient_id,p_amount,v_recipient_after,'gift_received','دریافت هدیه سکه',v_sender,p_request_id);

  insert into public.store_gifts
    (sender_id,recipient_id,gift_type,coin_amount,status,idempotency_key,fulfilled_at)
  values
    (v_sender,p_recipient_id,'coins',p_amount,'accepted',p_request_id,now())
  returning id into v_gift_id;

  return jsonb_build_object(
    'status','success',
    'gift_id',v_gift_id,
    'amount',p_amount,
    'sender_balance',v_sender_after
  );
end;
$function$;

revoke all on function private.transfer_wallet_coins(uuid,bigint,uuid) from public, anon;
grant execute on function private.transfer_wallet_coins(uuid,bigint,uuid) to authenticated;

create or replace function public.transfer_wallet_coins(
  p_recipient_id uuid,
  p_amount bigint,
  p_request_id uuid
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.transfer_wallet_coins(p_recipient_id,p_amount,p_request_id);
$function$;

revoke all on function public.transfer_wallet_coins(uuid,bigint,uuid) from public, anon;
grant execute on function public.transfer_wallet_coins(uuid,bigint,uuid) to authenticated;

create or replace function private.admin_upsert_store_item(
  p_item_id uuid,
  p_sku text,
  p_title text,
  p_description text,
  p_category text,
  p_price_gold bigint,
  p_is_active boolean,
  p_metadata jsonb
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_id uuid;
begin
  if auth.uid() is null or not private.is_gapino_moderator() then
    raise exception 'Manager access required';
  end if;
  if p_sku is null or char_length(btrim(p_sku)) not between 1 and 80
     or p_title is null or char_length(btrim(p_title)) not between 1 and 80
     or p_description is null or char_length(p_description) > 500
     or p_category not in ('frame','badge','title','theme','cosmetic','sticker','game_item')
     or p_price_gold is null or p_price_gold < 0
     or p_is_active is null
     or p_metadata is null or jsonb_typeof(p_metadata) <> 'object' then
    raise exception 'Invalid store item data';
  end if;

  if p_item_id is null then
    insert into public.store_items(sku,title,description,category,price_gold,is_active,metadata)
    values(btrim(p_sku),btrim(p_title),p_description,p_category,p_price_gold,p_is_active,p_metadata)
    returning id into v_id;
  else
    update public.store_items
      set sku=btrim(p_sku), title=btrim(p_title), description=p_description,
          category=p_category, price_gold=p_price_gold, is_active=p_is_active,
          metadata=p_metadata, updated_at=now()
      where id=p_item_id
      returning id into v_id;
    if v_id is null then raise exception 'Store item not found'; end if;
  end if;
  return v_id;
end;
$function$;

revoke all on function private.admin_upsert_store_item(uuid,text,text,text,text,bigint,boolean,jsonb) from public, anon;
grant execute on function private.admin_upsert_store_item(uuid,text,text,text,text,bigint,boolean,jsonb) to authenticated;

create or replace function public.admin_upsert_store_item(
  p_item_id uuid,
  p_sku text,
  p_title text,
  p_description text,
  p_category text,
  p_price_gold bigint,
  p_is_active boolean,
  p_metadata jsonb
)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.admin_upsert_store_item(p_item_id,p_sku,p_title,p_description,p_category,p_price_gold,p_is_active,p_metadata);
$function$;

revoke all on function public.admin_upsert_store_item(uuid,text,text,text,text,bigint,boolean,jsonb) from public, anon;
grant execute on function public.admin_upsert_store_item(uuid,text,text,text,text,bigint,boolean,jsonb) to authenticated;

create or replace function private.admin_upsert_discount_campaign(
  p_campaign_id uuid,
  p_campaign_key text,
  p_title text,
  p_discount_type text,
  p_discount_value bigint,
  p_applies_to text[],
  p_starts_at timestamptz,
  p_ends_at timestamptz,
  p_max_redemptions bigint,
  p_is_active boolean
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_id uuid;
begin
  if auth.uid() is null or not private.is_gapino_moderator() then
    raise exception 'Manager access required';
  end if;
  if p_campaign_key is null or char_length(btrim(p_campaign_key)) not between 1 and 80
     or p_title is null or char_length(btrim(p_title)) not between 1 and 100
     or p_discount_type not in ('percentage','fixed_irr')
     or p_discount_value is null or p_discount_value <= 0
     or (p_discount_type='percentage' and p_discount_value > 100)
     or p_applies_to is null or cardinality(p_applies_to)=0
     or not (p_applies_to <@ array['gold_monthly','gold_yearly','coin_package','store_item']::text[])
     or p_starts_at is null or p_ends_at is null or p_ends_at <= p_starts_at
     or (p_max_redemptions is not null and p_max_redemptions <= 0)
     or p_is_active is null then
    raise exception 'Invalid discount campaign data';
  end if;

  if p_campaign_id is null then
    insert into public.discount_campaigns
      (campaign_key,title,discount_type,discount_value,applies_to,audience,starts_at,ends_at,max_redemptions,is_active,created_by)
    values
      (btrim(p_campaign_key),btrim(p_title),p_discount_type,p_discount_value,p_applies_to,'all_users',p_starts_at,p_ends_at,p_max_redemptions,p_is_active,auth.uid())
    returning id into v_id;
  else
    update public.discount_campaigns
      set campaign_key=btrim(p_campaign_key),title=btrim(p_title),discount_type=p_discount_type,
          discount_value=p_discount_value,applies_to=p_applies_to,starts_at=p_starts_at,
          ends_at=p_ends_at,max_redemptions=p_max_redemptions,is_active=p_is_active,updated_at=now()
      where id=p_campaign_id
      returning id into v_id;
    if v_id is null then raise exception 'Discount campaign not found'; end if;
  end if;
  return v_id;
end;
$function$;

revoke all on function private.admin_upsert_discount_campaign(uuid,text,text,text,bigint,text[],timestamptz,timestamptz,bigint,boolean) from public, anon;
grant execute on function private.admin_upsert_discount_campaign(uuid,text,text,text,bigint,text[],timestamptz,timestamptz,bigint,boolean) to authenticated;

create or replace function public.admin_upsert_discount_campaign(
  p_campaign_id uuid,
  p_campaign_key text,
  p_title text,
  p_discount_type text,
  p_discount_value bigint,
  p_applies_to text[],
  p_starts_at timestamptz,
  p_ends_at timestamptz,
  p_max_redemptions bigint,
  p_is_active boolean
)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.admin_upsert_discount_campaign(p_campaign_id,p_campaign_key,p_title,p_discount_type,p_discount_value,p_applies_to,p_starts_at,p_ends_at,p_max_redemptions,p_is_active);
$function$;

revoke all on function public.admin_upsert_discount_campaign(uuid,text,text,text,bigint,text[],timestamptz,timestamptz,bigint,boolean) from public, anon;
grant execute on function public.admin_upsert_discount_campaign(uuid,text,text,text,bigint,text[],timestamptz,timestamptz,bigint,boolean) to authenticated;

create or replace function private.admin_upsert_discount_code(
  p_code_id uuid,
  p_campaign_id uuid,
  p_code text,
  p_max_redemptions bigint,
  p_per_user_limit integer,
  p_is_active boolean
)
returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_id uuid;
  v_code text := upper(btrim(p_code));
begin
  if auth.uid() is null or not private.is_gapino_moderator() then
    raise exception 'Manager access required';
  end if;
  if p_campaign_id is null or v_code is null or char_length(v_code) not between 4 and 40
     or v_code !~ '^[A-Z0-9_-]+$'
     or (p_max_redemptions is not null and p_max_redemptions <= 0)
     or p_per_user_limit is null or p_per_user_limit <= 0
     or p_is_active is null
     or not exists(select 1 from public.discount_campaigns c where c.id=p_campaign_id) then
    raise exception 'Invalid discount code data';
  end if;

  if p_code_id is null then
    insert into public.discount_codes(campaign_id,code,max_redemptions,per_user_limit,is_active)
    values(p_campaign_id,v_code,p_max_redemptions,p_per_user_limit,p_is_active)
    returning id into v_id;
  else
    update public.discount_codes
      set campaign_id=p_campaign_id,code=v_code,max_redemptions=p_max_redemptions,
          per_user_limit=p_per_user_limit,is_active=p_is_active
      where id=p_code_id
      returning id into v_id;
    if v_id is null then raise exception 'Discount code not found'; end if;
  end if;
  return v_id;
end;
$function$;

revoke all on function private.admin_upsert_discount_code(uuid,uuid,text,bigint,integer,boolean) from public, anon;
grant execute on function private.admin_upsert_discount_code(uuid,uuid,text,bigint,integer,boolean) to authenticated;

create or replace function public.admin_upsert_discount_code(
  p_code_id uuid,
  p_campaign_id uuid,
  p_code text,
  p_max_redemptions bigint,
  p_per_user_limit integer,
  p_is_active boolean
)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.admin_upsert_discount_code(p_code_id,p_campaign_id,p_code,p_max_redemptions,p_per_user_limit,p_is_active);
$function$;

revoke all on function public.admin_upsert_discount_code(uuid,uuid,text,bigint,integer,boolean) from public, anon;
grant execute on function public.admin_upsert_discount_code(uuid,uuid,text,bigint,integer,boolean) to authenticated;

commit;