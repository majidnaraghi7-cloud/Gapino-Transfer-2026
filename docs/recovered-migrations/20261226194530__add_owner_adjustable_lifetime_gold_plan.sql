
begin;

alter table public.gold_plans
  add column if not exists is_lifetime boolean not null default false;

alter table public.gold_plans
  alter column duration_days drop not null;

alter table public.gold_plans
  drop constraint if exists gold_plans_duration_days_check,
  drop constraint if exists gold_plans_plan_key_check;

alter table public.gold_plans
  add constraint gold_plans_duration_days_check
    check (
      (is_lifetime is true and duration_days is null)
      or
      (is_lifetime is false and duration_days in (30, 365))
    ),
  add constraint gold_plans_plan_key_check
    check (plan_key = any (array['gold_monthly'::text, 'gold_yearly'::text, 'gold_lifetime'::text]));

insert into public.gold_plans
  (plan_key, duration_days, price_minor_units, currency_code, is_active, is_lifetime, features)
values
  ('gold_lifetime', null, 79860000, 'IRR', true, true,
   jsonb_build_object('lifetime', true, 'price_policy', 'owner_adjustable_for_future_orders'))
on conflict (plan_key) do update
set duration_days = null,
    price_minor_units = excluded.price_minor_units,
    currency_code = excluded.currency_code,
    is_active = true,
    is_lifetime = true,
    features = public.gold_plans.features || excluded.features,
    updated_at = now();

create table if not exists private.gold_plan_price_history (
  id uuid primary key default gen_random_uuid(),
  plan_key text not null,
  old_price_minor_units bigint,
  new_price_minor_units bigint not null check (new_price_minor_units > 0),
  currency_code text not null check (currency_code ~ '^[A-Z]{3}$'),
  changed_by uuid references auth.users(id) on delete set null,
  change_reason text not null,
  effective_at timestamptz not null default clock_timestamp(),
  constraint gold_plan_price_history_plan_key_check
    check (plan_key in ('gold_monthly','gold_yearly','gold_lifetime'))
);

revoke all on table private.gold_plan_price_history from public, anon, authenticated, service_role;

insert into private.gold_plan_price_history
  (plan_key, old_price_minor_units, new_price_minor_units, currency_code, changed_by, change_reason, effective_at)
select p.plan_key, null, p.price_minor_units, p.currency_code, null,
       'Initial catalog price snapshot before owner-adjustable pricing',
       coalesce(p.updated_at, p.created_at, now())
from public.gold_plans p
where p.plan_key in ('gold_monthly','gold_yearly','gold_lifetime')
  and p.price_minor_units is not null
  and not exists (
    select 1 from private.gold_plan_price_history h
    where h.plan_key = p.plan_key
  );

create or replace function public.admin_set_gold_plan_price(
  p_plan_key text,
  p_new_price_minor_units bigint,
  p_change_reason text default 'Owner price update'
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_plan public.gold_plans%rowtype;
begin
  if (select auth.uid()) is null or not private.is_gapino_owner() then
    raise exception 'Gapino owner authorization required' using errcode = '42501';
  end if;

  if p_plan_key not in ('gold_monthly','gold_yearly','gold_lifetime')
     or p_new_price_minor_units is null
     or p_new_price_minor_units <= 0 then
    raise exception 'Invalid plan key or price';
  end if;

  select * into v_plan
  from public.gold_plans
  where plan_key = p_plan_key
  for update;

  if not found then
    raise exception 'Gold plan not found';
  end if;

  update public.gold_plans
  set price_minor_units = p_new_price_minor_units,
      updated_at = clock_timestamp()
  where plan_key = p_plan_key;

  insert into private.gold_plan_price_history
    (plan_key, old_price_minor_units, new_price_minor_units, currency_code, changed_by, change_reason)
  values
    (p_plan_key, v_plan.price_minor_units, p_new_price_minor_units,
     coalesce(v_plan.currency_code, 'IRR'), auth.uid(),
     left(coalesce(nullif(btrim(p_change_reason), ''), 'Owner price update'), 250));

  return jsonb_build_object(
    'plan_key', p_plan_key,
    'old_price_minor_units', v_plan.price_minor_units,
    'new_price_minor_units', p_new_price_minor_units,
    'currency_code', coalesce(v_plan.currency_code, 'IRR'),
    'existing_orders_unchanged', true
  );
end;
$function$;

revoke all on function public.admin_set_gold_plan_price(text,bigint,text) from public, anon;
grant execute on function public.admin_set_gold_plan_price(text,bigint,text) to authenticated;

create or replace function public.create_checkout_order(
  p_purchaser_id uuid,
  p_recipient_id uuid,
  p_order_type text,
  p_plan_key text,
  p_coin_package_id uuid,
  p_discount_code text,
  p_idempotency_key uuid
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_recipient uuid;
  v_existing public.store_orders%rowtype;
  v_amount bigint;
  v_subtotal bigint;
  v_discount bigint := 0;
  v_campaign public.discount_campaigns%rowtype;
  v_code public.discount_codes%rowtype;
  v_has_campaign boolean := false;
  v_has_code boolean := false;
  v_applies_key text;
  v_snapshot jsonb;
  v_order public.store_orders%rowtype;
  v_now timestamptz := clock_timestamp();
  v_plan_is_lifetime boolean := false;
begin
  if coalesce(auth.role(), '') <> 'service_role' then
    raise exception 'Service role required' using errcode = '42501';
  end if;
  if p_purchaser_id is null or p_idempotency_key is null then
    raise exception 'Purchaser and idempotency key are required';
  end if;

  select * into v_existing
  from public.store_orders
  where purchaser_id = p_purchaser_id and idempotency_key = p_idempotency_key;
  if found then
    return jsonb_build_object(
      'order_id', v_existing.id, 'status', v_existing.status,
      'amount_irr', v_existing.amount_irr, 'subtotal_irr', v_existing.subtotal_irr,
      'discount_irr', v_existing.discount_irr, 'reused', true
    );
  end if;

  v_recipient := coalesce(p_recipient_id, p_purchaser_id);
  if not exists (select 1 from public.profiles where id = p_purchaser_id)
     or not exists (select 1 from public.profiles where id = v_recipient) then
    raise exception 'Purchaser or recipient profile not found';
  end if;

  if p_order_type = 'gold_subscription' then
    if p_plan_key not in ('gold_monthly','gold_yearly','gold_lifetime') or p_coin_package_id is not null then
      raise exception 'Invalid Gold product selection';
    end if;

    if v_recipient = p_purchaser_id and exists (
      select 1 from public.gold_subscriptions s
      where s.user_id = p_purchaser_id
        and s.status = 'active'
        and s.is_lifetime is true
    ) then
      raise exception 'An active lifetime Gold subscription already exists for this purchaser';
    end if;

    if v_recipient <> p_purchaser_id and exists (
      select 1 from public.gold_subscriptions s
      where s.user_id = v_recipient
        and s.status = 'active'
        and s.is_lifetime is true
    ) then
      raise exception 'A lifetime Gold recipient cannot receive another Gold gift';
    end if;

    select price_minor_units,
      is_lifetime,
      jsonb_build_object(
        'type','gold_subscription',
        'plan_key',plan_key,
        'duration_days',duration_days,
        'is_lifetime',is_lifetime,
        'title',plan_key
      )
    into v_subtotal, v_plan_is_lifetime, v_snapshot
    from public.gold_plans
    where plan_key=p_plan_key and is_active=true and currency_code='IRR';

    if not found or v_subtotal is null or v_subtotal <= 0 then
      raise exception 'Gold plan is unavailable or not priced';
    end if;
    v_applies_key := p_plan_key;

  elsif p_order_type = 'coin_package' then
    if p_plan_key is not null or p_coin_package_id is null then
      raise exception 'Invalid coin package selection';
    end if;
    select price_irr, jsonb_build_object(
      'type','coin_package','package_id',id,'package_key',package_key,
      'coin_amount',coin_amount,'title',package_key
    )
    into v_subtotal, v_snapshot
    from public.coin_packages
    where id=p_coin_package_id and is_active=true and currency_code='IRR';
    if not found or v_subtotal is null or v_subtotal <= 0 then
      raise exception 'Coin package is unavailable or not priced';
    end if;
    v_applies_key := 'coin_package';
  else
    raise exception 'Unsupported order type';
  end if;

  if nullif(btrim(coalesce(p_discount_code,'')), '') is not null then
    select * into v_code from public.discount_codes
    where code=upper(btrim(p_discount_code)) and is_active=true
    for update;
    if not found then raise exception 'Discount code is invalid or inactive'; end if;
    v_has_code := true;
    select * into v_campaign from public.discount_campaigns
    where id=v_code.campaign_id for update;
    if not found then raise exception 'Discount campaign not found'; end if;
    v_has_campaign := true;
  else
    select * into v_campaign
    from public.discount_campaigns c
    where c.is_active=true
      and c.starts_at <= v_now and c.ends_at > v_now
      and c.audience='all_users'
      and v_applies_key = any(c.applies_to)
      and (c.max_redemptions is null or
        (select count(*) from public.discount_redemptions r
         where r.campaign_id=c.id and
           (r.status='consumed' or (r.status='reserved' and r.reserved_until>v_now))) < c.max_redemptions)
    order by
      case when c.discount_type='percentage'
        then least(v_subtotal, (v_subtotal*c.discount_value)/100)
        else least(v_subtotal,c.discount_value) end desc,
      c.created_at asc
    limit 1
    for update;
    v_has_campaign := found;
  end if;

  if v_has_campaign then
    if not v_campaign.is_active or v_campaign.starts_at > v_now
       or v_campaign.ends_at <= v_now or v_campaign.audience <> 'all_users'
       or not (v_applies_key = any(v_campaign.applies_to)) then
      raise exception 'Discount campaign is not eligible';
    end if;

    if v_campaign.max_redemptions is not null and
      (select count(*) from public.discount_redemptions r
       where r.campaign_id=v_campaign.id and
        (r.status='consumed' or (r.status='reserved' and r.reserved_until>v_now))) >= v_campaign.max_redemptions then
      raise exception 'Discount campaign redemption limit reached';
    end if;

    if v_has_code then
      if not v_code.is_active then raise exception 'Discount code is inactive'; end if;
      if v_code.max_redemptions is not null and
        (select count(*) from public.discount_redemptions r
         where r.discount_code_id=v_code.id and
          (r.status='consumed' or (r.status='reserved' and r.reserved_until>v_now))) >= v_code.max_redemptions then
        raise exception 'Discount code redemption limit reached';
      end if;
      if (select count(*) from public.discount_redemptions r
          where r.discount_code_id=v_code.id and r.purchaser_id=p_purchaser_id
            and (r.status='consumed' or (r.status='reserved' and r.reserved_until>v_now))) >= v_code.per_user_limit then
        raise exception 'User discount code limit reached';
      end if;
    end if;

    if v_campaign.discount_type='percentage' then
      v_discount := (v_subtotal * v_campaign.discount_value) / 100;
    else
      v_discount := least(v_subtotal, v_campaign.discount_value);
    end if;
  end if;

  v_amount := v_subtotal - v_discount;
  if v_amount <= 0 then raise exception 'Final order amount must be positive'; end if;

  insert into public.store_orders(
    purchaser_id,recipient_id,order_type,plan_key,coin_package_id,
    amount_irr,currency_code,status,idempotency_key,subtotal_irr,discount_irr,
    discount_campaign_id,discount_code_id,product_snapshot
  ) values (
    p_purchaser_id,v_recipient,p_order_type,p_plan_key,p_coin_package_id,
    v_amount,'IRR','pending',p_idempotency_key,v_subtotal,v_discount,
    case when v_has_campaign then v_campaign.id else null end,
    case when v_has_code then v_code.id else null end,
    v_snapshot
  ) returning * into v_order;

  if v_has_campaign and v_discount > 0 then
    insert into public.discount_redemptions(
      campaign_id,discount_code_id,order_id,purchaser_id,recipient_id,
      subtotal_irr,discount_irr,final_amount_irr,status,reserved_until
    ) values (
      v_campaign.id,case when v_has_code then v_code.id else null end,
      v_order.id,p_purchaser_id,v_recipient,v_subtotal,v_discount,v_amount,
      'reserved',v_now + interval '20 minutes'
    );
  end if;

  return jsonb_build_object(
    'order_id',v_order.id,'status',v_order.status,
    'amount_irr',v_amount,'subtotal_irr',v_subtotal,
    'discount_irr',v_discount,'currency_code','IRR',
    'reserved_until',case when v_has_campaign and v_discount>0 then v_now + interval '20 minutes' else null end,
    'reused',false
  );
end;
$function$;

revoke all on function public.create_checkout_order(uuid,uuid,text,text,uuid,text,uuid) from public, anon, authenticated;
grant execute on function public.create_checkout_order(uuid,uuid,text,text,uuid,text,uuid) to service_role;

commit;
