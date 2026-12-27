-- Advertiser checkout, payment fulfillment, package management and moderation RPC.
begin;
alter table public.business_advertisements
  add column if not exists image_url text,
  add column if not exists contact_details text;
alter table public.business_advertisements
  add constraint business_advertisements_image_url_https_chk
    check (image_url is null or (image_url ~* '^https://' and image_url !~ '[[:space:]]')),
  add constraint business_advertisements_contact_details_length_chk
    check (contact_details is null or char_length(contact_details) <= 200);
alter table public.store_orders
  add column if not exists advertisement_campaign_id uuid references public.advertisement_campaigns(id) on delete restrict;
alter table public.store_orders
  drop constraint if exists store_orders_order_type_check,
  add constraint store_orders_order_type_check check (order_type = any (array['gold_subscription','coin_package','store_item','advertisement_campaign'])),
  drop constraint if exists store_orders_product_shape_chk,
  add constraint store_orders_product_shape_chk check (
    (order_type='gold_subscription' and plan_key is not null and coin_package_id is null and store_item_id is null and advertisement_campaign_id is null)
    or (order_type='coin_package' and plan_key is null and coin_package_id is not null and store_item_id is null and advertisement_campaign_id is null)
    or (order_type='store_item' and plan_key is null and coin_package_id is null and store_item_id is not null and advertisement_campaign_id is null)
    or (order_type='advertisement_campaign' and plan_key is null and coin_package_id is null and store_item_id is null and advertisement_campaign_id is not null)
  );
create unique index if not exists store_orders_advertisement_campaign_unique on public.store_orders(advertisement_campaign_id) where advertisement_campaign_id is not null;
drop policy if exists advertisement_packages_owner_select on public.advertisement_packages;
create policy advertisement_packages_owner_select on public.advertisement_packages for select to authenticated using (private.is_gapino_owner());
drop policy if exists advertisement_campaigns_moderator_select on public.advertisement_campaigns;
create policy advertisement_campaigns_moderator_select on public.advertisement_campaigns for select to authenticated using (private.is_gapino_moderator());
CREATE OR REPLACE FUNCTION public.create_checkout_order(p_purchaser_id uuid, p_recipient_id uuid, p_order_type text, p_plan_key text, p_coin_package_id uuid, p_discount_code text, p_idempotency_key uuid, p_advertisement_campaign_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'pg_catalog', 'pg_temp'
AS $function$
declare
  v_existing public.store_orders%rowtype;
  v_campaign public.advertisement_campaigns%rowtype;
  v_ad public.business_advertisements%rowtype;
  v_package public.advertisement_packages%rowtype;
  v_order public.store_orders%rowtype;
  v_snapshot jsonb;
  v_recipient uuid;
begin
  if coalesce(auth.role(),'') <> 'service_role' then raise exception 'Service role required' using errcode='42501'; end if;
  if p_order_type in ('gold_subscription','coin_package') then
    if p_advertisement_campaign_id is not null then raise exception 'Advertisement campaign is not valid for this order type'; end if;
    return public.create_checkout_order(p_purchaser_id,p_recipient_id,p_order_type,p_plan_key,p_coin_package_id,p_discount_code,p_idempotency_key);
  end if;
  if p_order_type <> 'advertisement_campaign' or p_purchaser_id is null or p_idempotency_key is null
     or p_advertisement_campaign_id is null or p_plan_key is not null or p_coin_package_id is not null
     or nullif(btrim(coalesce(p_discount_code,'')),'') is not null
     or (p_recipient_id is not null and p_recipient_id <> p_purchaser_id) then
    raise exception 'Invalid advertisement checkout request';
  end if;
  v_recipient := p_purchaser_id;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_purchaser_id::text||':'||p_idempotency_key::text,0));
  select * into v_existing from public.store_orders where purchaser_id=p_purchaser_id and idempotency_key=p_idempotency_key for update;
  if found then
    if v_existing.order_type is distinct from 'advertisement_campaign'
       or v_existing.advertisement_campaign_id is distinct from p_advertisement_campaign_id
       or v_existing.recipient_id is distinct from v_recipient then
      raise exception 'Idempotency key was already used with a different checkout request' using errcode='22023';
    end if;
    return jsonb_build_object('order_id',v_existing.id,'status',v_existing.status,'amount_irr',v_existing.amount_irr,'subtotal_irr',v_existing.subtotal_irr,'discount_irr',v_existing.discount_irr,'reused',true);
  end if;
  if not exists(select 1 from public.profiles where id=p_purchaser_id) then raise exception 'Purchaser profile not found'; end if;
  select * into v_campaign from public.advertisement_campaigns c
  where c.id=p_advertisement_campaign_id and c.owner_id=p_purchaser_id and c.status='draft' and c.payment_order_id is null for update;
  if not found then raise exception 'Advertisement campaign is unavailable for checkout'; end if;
  select * into v_ad from public.business_advertisements a
  where a.id=v_campaign.advertisement_id and a.owner_id=p_purchaser_id and a.status='approved' for update;
  if not found then raise exception 'Advertisement must be approved before payment'; end if;
  select * into v_package from public.advertisement_packages p where p.id=v_campaign.package_id and p.is_active for share;
  if not found or v_campaign.price_snapshot_irr <> v_package.price_irr
     or v_campaign.duration_days_snapshot <> v_package.duration_days
     or v_campaign.placement_snapshot <> v_package.placement then
    raise exception 'Advertisement package is unavailable or its price snapshot changed';
  end if;
  if v_package.price_irr < 10000 then raise exception 'Advertisement package is below the current payment minimum'; end if;
  v_snapshot:=jsonb_build_object('type','advertisement_campaign','campaign_id',v_campaign.id,
    'advertisement_id',v_campaign.advertisement_id,'package_id',v_package.id,
    'package_key',v_package.package_key,'title',v_package.title,
    'duration_days',v_package.duration_days,'placement',v_package.placement);
  insert into public.store_orders(purchaser_id,recipient_id,order_type,advertisement_campaign_id,
    amount_irr,currency_code,status,idempotency_key,subtotal_irr,discount_irr,product_snapshot)
  values(p_purchaser_id,v_recipient,'advertisement_campaign',v_campaign.id,
    v_package.price_irr,'IRR','pending',p_idempotency_key,v_package.price_irr,0,v_snapshot)
  returning * into v_order;
  update public.advertisement_campaigns set payment_order_id=v_order.id,status='awaiting_payment',updated_at=now()
  where id=v_campaign.id and status='draft' and payment_order_id is null;
  if not found then raise exception 'Advertisement campaign changed during checkout'; end if;
  return jsonb_build_object('order_id',v_order.id,'status',v_order.status,'amount_irr',v_order.amount_irr,
    'subtotal_irr',v_order.subtotal_irr,'discount_irr',0,'currency_code','IRR','reused',false);
end;
$function$
;

CREATE OR REPLACE FUNCTION private.record_verified_payment(p_order_id uuid, p_provider text, p_provider_reference text, p_provider_event_id text, p_amount_irr bigint, p_payload_sha256 text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
DECLARE
  v_order public.store_orders%ROWTYPE;
  v_event_id uuid;
  v_inserted integer;
  v_now timestamptz := now();
  v_recipient uuid;
  v_grant_source text;
  v_duration_days integer;
  v_is_lifetime boolean;
  v_start timestamptz;
  v_end timestamptz;
  v_coin_amount bigint;
  v_package_key text;
  v_balance bigint;
  v_ad_campaign public.advertisement_campaigns%ROWTYPE;
  v_ad public.business_advertisements%ROWTYPE;
  v_ad_duration integer;
  v_campaign_start timestamptz;
  v_campaign_end timestamptz;
BEGIN
  IF coalesce(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING errcode = '42501';
  END IF;
  IF p_order_id IS NULL OR p_amount_irr IS NULL OR p_amount_irr <= 0
     OR nullif(btrim(p_provider), '') IS NULL
     OR nullif(btrim(p_provider_reference), '') IS NULL
     OR nullif(btrim(p_provider_event_id), '') IS NULL
     OR p_payload_sha256 !~ '^[0-9a-fA-F]{64}$' THEN
    RAISE EXCEPTION 'Invalid verified payment payload';
  END IF;

  PERFORM pg_catalog.pg_advisory_xact_lock(
    pg_catalog.hashtextextended(p_order_id::text || ':payment', 0)
  );

  SELECT * INTO v_order
  FROM public.store_orders
  WHERE id = p_order_id
  FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Order not found'; END IF;

  INSERT INTO private.payment_provider_events(
    provider, provider_event_id, event_type, order_id, payload_sha256, status
  )
  VALUES (
    btrim(p_provider), btrim(p_provider_event_id), 'payment',
    p_order_id, lower(p_payload_sha256), 'processing'
  )
  ON CONFLICT (provider, provider_event_id) DO NOTHING;
  GET DIAGNOSTICS v_inserted = ROW_COUNT;

  IF v_inserted = 0 THEN
    IF EXISTS (
      SELECT 1 FROM private.payment_provider_events e
      WHERE e.provider = btrim(p_provider)
        AND e.provider_event_id = btrim(p_provider_event_id)
        AND e.order_id = p_order_id
        AND e.payload_sha256 = lower(p_payload_sha256)
        AND e.status = 'processed'
    ) THEN
      RETURN jsonb_build_object('status', 'already_processed', 'order_id', p_order_id);
    END IF;
    RAISE EXCEPTION 'Provider event ID was reused with different content';
  END IF;

  IF v_order.status = 'paid' AND EXISTS (
    SELECT 1 FROM private.payment_receipts r
    WHERE r.order_id = p_order_id
      AND r.provider = btrim(p_provider)
      AND r.provider_reference = btrim(p_provider_reference)
      AND r.amount_irr = p_amount_irr
  ) THEN
    UPDATE private.payment_provider_events
    SET status = 'processed', processed_at = v_now
    WHERE provider = btrim(p_provider)
      AND provider_event_id = btrim(p_provider_event_id);
    RETURN jsonb_build_object('status', 'already_processed', 'order_id', p_order_id);
  END IF;

  IF v_order.status <> 'pending' THEN
    RAISE EXCEPTION 'Order is not awaiting payment';
  END IF;
  IF v_order.currency_code <> 'IRR' OR v_order.amount_irr <> p_amount_irr THEN
    RAISE EXCEPTION 'Verified amount or currency does not match the order';
  END IF;

  INSERT INTO private.payment_receipts(
    order_id, provider, provider_reference, provider_event_id,
    amount_irr, currency_code, payload_sha256, verified_at
  )
  VALUES (
    p_order_id, btrim(p_provider), btrim(p_provider_reference),
    btrim(p_provider_event_id), p_amount_irr, 'IRR',
    lower(p_payload_sha256), v_now
  );

  UPDATE public.store_orders
  SET status = 'paid',
      payment_provider = btrim(p_provider),
      provider_reference = btrim(p_provider_reference),
      paid_at = v_now
  WHERE id = p_order_id;

  v_recipient := coalesce(v_order.recipient_id, v_order.purchaser_id);
  v_grant_source := CASE
    WHEN v_recipient = v_order.purchaser_id THEN 'purchase'
    ELSE 'gift'
  END;

  IF v_order.order_type = 'gold_subscription' THEN
    v_duration_days := nullif(v_order.product_snapshot ->> 'duration_days', '')::integer;
    v_is_lifetime := coalesce((v_order.product_snapshot ->> 'is_lifetime')::boolean, false);

    IF v_is_lifetime THEN
      INSERT INTO public.gold_subscriptions(
        user_id, plan_key, status, starts_at, ends_at, is_lifetime,
        payment_reference, grant_source, source_order_id
      )
      VALUES (
        v_recipient, v_order.plan_key, 'active', v_now, NULL, true,
        btrim(p_provider_reference), v_grant_source, p_order_id
      );
    ELSE
      IF v_duration_days IS NULL OR v_duration_days <= 0 THEN
        RAISE EXCEPTION 'Subscription duration snapshot is invalid';
      END IF;
      SELECT greatest(v_now, coalesce(max(s.ends_at), v_now))
      INTO v_start
      FROM public.gold_subscriptions s
      WHERE s.user_id = v_recipient
        AND s.status = 'active'
        AND s.is_lifetime = false
        AND s.ends_at > v_now;

      v_end := v_start + pg_catalog.make_interval(days => v_duration_days);
      INSERT INTO public.gold_subscriptions(
        user_id, plan_key, status, starts_at, ends_at, is_lifetime,
        payment_reference, grant_source, source_order_id
      )
      VALUES (
        v_recipient, v_order.plan_key, 'active', v_start, v_end, false,
        btrim(p_provider_reference), v_grant_source, p_order_id
      );
    END IF;

  ELSIF v_order.order_type = 'coin_package' THEN
    v_coin_amount := nullif(v_order.product_snapshot ->> 'coin_amount', '')::bigint;
    v_package_key := coalesce(v_order.product_snapshot ->> 'package_key', 'coin package');
    IF v_coin_amount IS NULL OR v_coin_amount <= 0 THEN
      RAISE EXCEPTION 'Coin package snapshot is invalid';
    END IF;

    INSERT INTO public.wallet_accounts(user_id, balance)
    VALUES (v_recipient, 0)
    ON CONFLICT (user_id) DO NOTHING;

    UPDATE public.wallet_accounts
    SET balance = balance + v_coin_amount,
        updated_at = v_now
    WHERE user_id = v_recipient
    RETURNING balance INTO v_balance;

    INSERT INTO public.gold_transactions(
      user_id, amount, balance_after, transaction_type,
      description, reference_id, idempotency_key
    )
    VALUES (
      v_recipient, v_coin_amount, v_balance, 'purchase',
      left('خرید بسته ' || v_package_key, 200),
      p_order_id, p_order_id
    );
  ELSIF v_order.order_type = 'advertisement_campaign' THEN
    IF v_order.advertisement_campaign_id IS NULL THEN RAISE EXCEPTION 'Advertisement campaign reference is missing'; END IF;
    SELECT * INTO v_ad_campaign FROM public.advertisement_campaigns c
    WHERE c.id=v_order.advertisement_campaign_id AND c.payment_order_id=p_order_id
      AND c.owner_id=v_order.purchaser_id AND c.status='awaiting_payment' FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Advertisement campaign is not awaiting this payment'; END IF;
    SELECT * INTO v_ad FROM public.business_advertisements a
    WHERE a.id=v_ad_campaign.advertisement_id AND a.owner_id=v_order.purchaser_id
      AND a.status='approved' FOR UPDATE;
    IF NOT FOUND THEN RAISE EXCEPTION 'Advertisement is not approved for delivery'; END IF;
    v_ad_duration := v_ad_campaign.duration_days_snapshot;
    IF v_ad_duration IS NULL OR v_ad_duration < 1 OR v_ad_duration > 365
       OR v_ad_campaign.price_snapshot_irr <> v_order.amount_irr THEN
      RAISE EXCEPTION 'Advertisement campaign purchase snapshot is invalid';
    END IF;
    v_campaign_start := greatest(v_now,coalesce(v_ad_campaign.starts_at,v_now));
    v_campaign_end := v_campaign_start + pg_catalog.make_interval(days=>v_ad_duration);
    UPDATE public.advertisement_campaigns
    SET status='active',starts_at=v_campaign_start,ends_at=v_campaign_end,updated_at=v_now
    WHERE id=v_ad_campaign.id;
  ELSE
    RAISE EXCEPTION 'Unsupported paid order type';
  END IF;

  UPDATE private.payment_provider_events
  SET status = 'processed', processed_at = v_now
  WHERE provider = btrim(p_provider)
    AND provider_event_id = btrim(p_provider_event_id);

  RETURN jsonb_build_object(
    'status', 'paid',
    'order_id', p_order_id,
    'amount_irr', p_amount_irr,
    'currency_code', 'IRR',
    'provider_reference', btrim(p_provider_reference)
  );
END;
$function$
;

CREATE OR REPLACE FUNCTION private.manage_advertisement_package(p_package_id uuid, p_package_key text, p_title text, p_description text, p_duration_days integer, p_price_irr bigint, p_placement text, p_is_active boolean, p_display_priority integer)
 RETURNS uuid
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare v_id uuid;
begin
  if auth.uid() is null or not private.is_gapino_owner() then raise exception 'Owner access required' using errcode='42501'; end if;
  if nullif(btrim(p_package_key),'') is null or char_length(p_package_key)>60
     or nullif(btrim(p_title),'') is null or char_length(p_title)>100
     or char_length(coalesce(p_description,''))>1000 or p_duration_days not between 1 and 365
     or p_price_irr is null or p_price_irr < 10000
     or p_placement not in ('feed','discovery','profile','business_directory') or p_display_priority is null then
    raise exception 'Invalid advertisement package details';
  end if;
  if p_package_id is null then
    insert into public.advertisement_packages(package_key,title,description,duration_days,price_irr,placement,is_active,display_priority)
    values(btrim(p_package_key),btrim(p_title),coalesce(p_description,''),p_duration_days,p_price_irr,p_placement,coalesce(p_is_active,false),p_display_priority)
    returning id into v_id;
  else
    update public.advertisement_packages set package_key=btrim(p_package_key),title=btrim(p_title),
      description=coalesce(p_description,''),duration_days=p_duration_days,price_irr=p_price_irr,
      placement=p_placement,is_active=coalesce(p_is_active,false),display_priority=p_display_priority,updated_at=now()
    where id=p_package_id returning id into v_id;
    if not found then raise exception 'Advertisement package not found'; end if;
  end if;
  return v_id;
end;
$function$
;

revoke all on function private.manage_advertisement_package(uuid,text,text,text,integer,bigint,text,boolean,integer) from public;
grant execute on function private.manage_advertisement_package(uuid,text,text,text,integer,bigint,text,boolean,integer) to authenticated;
CREATE OR REPLACE FUNCTION public.manage_advertisement_package(p_package_id uuid, p_package_key text, p_title text, p_description text, p_duration_days integer, p_price_irr bigint, p_placement text, p_is_active boolean, p_display_priority integer)
 RETURNS uuid
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select private.manage_advertisement_package(p_package_id,p_package_key,p_title,p_description,p_duration_days,p_price_irr,p_placement,p_is_active,p_display_priority);
$function$
;

revoke all on function public.manage_advertisement_package(uuid,text,text,text,integer,bigint,text,boolean,integer) from public;
grant execute on function public.manage_advertisement_package(uuid,text,text,text,integer,bigint,text,boolean,integer) to authenticated;
CREATE OR REPLACE FUNCTION public.review_business_advertisement(p_advertisement_id uuid, p_decision text, p_moderation_note text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE sql
 SET search_path TO ''
AS $function$
  select private.review_business_advertisement(p_advertisement_id,p_decision,p_moderation_note);
$function$
;

revoke all on function public.review_business_advertisement(uuid,text,text) from public;
grant execute on function public.review_business_advertisement(uuid,text,text) to authenticated;
commit;
