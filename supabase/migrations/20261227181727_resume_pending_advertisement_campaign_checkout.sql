-- Resume a campaign's pending order after app reinstall or lost local state.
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
  where c.id=p_advertisement_campaign_id and c.owner_id=p_purchaser_id
  for update;
  if not found then raise exception 'Advertisement campaign is unavailable for checkout'; end if;

  -- A campaign already linked to a pending order must resume that order,
  -- even if the app was reinstalled and its local idempotency key was lost.
  if v_campaign.status='awaiting_payment' and v_campaign.payment_order_id is not null then
    select * into v_existing from public.store_orders o
    where o.id=v_campaign.payment_order_id and o.purchaser_id=p_purchaser_id
      and o.order_type='advertisement_campaign'
      and o.advertisement_campaign_id=v_campaign.id and o.status='pending'
    for update;
    if found then
      return jsonb_build_object('order_id',v_existing.id,'status',v_existing.status,
        'amount_irr',v_existing.amount_irr,'subtotal_irr',v_existing.subtotal_irr,
        'discount_irr',v_existing.discount_irr,'currency_code','IRR','reused',true);
    end if;
    raise exception 'Advertisement campaign payment is no longer pending';
  end if;

  if v_campaign.status <> 'draft' or v_campaign.payment_order_id is not null then
    raise exception 'Advertisement campaign is unavailable for checkout';
  end if;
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
