begin;

create or replace function private.admin_store_dashboard()
returns jsonb
language plpgsql
stable
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_result jsonb;
begin
  if auth.uid() is null or not private.is_gapino_moderator() then
    raise exception 'Manager access required';
  end if;

  select jsonb_build_object(
    'generated_at', now(),
    'summary', jsonb_build_object(
      'pending_orders', (select count(*) from public.store_orders where status='pending'),
      'paid_orders', (select count(*) from public.store_orders where status='paid'),
      'total_gifts', (select count(*) from public.store_gifts),
      'active_coin_packages', (select count(*) from public.coin_packages where is_active),
      'active_store_items', (select count(*) from public.store_items where is_active),
      'active_discount_campaigns', (select count(*) from public.discount_campaigns where is_active)
    ),
    'recent_orders', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
      from (
        select id,purchaser_id,recipient_id,order_type,plan_key,coin_package_id,store_item_id,
               amount_irr,currency_code,status,payment_provider,provider_reference,created_at,paid_at
        from public.store_orders order by created_at desc limit 50
      ) x
    ), '[]'::jsonb),
    'recent_gifts', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
      from (
        select id,sender_id,recipient_id,gift_type,coin_amount,store_item_id,order_id,status,created_at,fulfilled_at
        from public.store_gifts order by created_at desc limit 50
      ) x
    ), '[]'::jsonb),
    'recent_wallet_transactions', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
      from (
        select id,user_id,amount,balance_after,transaction_type,description,reference_id,created_at
        from public.gold_transactions order by created_at desc limit 50
      ) x
    ), '[]'::jsonb),
    'coin_packages', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
      from (
        select id,package_key,coin_amount,price_irr,currency_code,is_active,metadata,created_at,updated_at
        from public.coin_packages order by created_at desc
      ) x
    ), '[]'::jsonb),
    'store_items', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
      from (
        select id,sku,title,description,category,price_gold,is_active,metadata,created_at,updated_at
        from public.store_items order by created_at desc
      ) x
    ), '[]'::jsonb),
    'discount_campaigns', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
      from (
        select id,campaign_key,title,discount_type,discount_value,applies_to,audience,starts_at,ends_at,
               max_redemptions,is_active,created_by,created_at,updated_at
        from public.discount_campaigns order by created_at desc
      ) x
    ), '[]'::jsonb),
    'discount_codes', coalesce((
      select jsonb_agg(to_jsonb(x) order by x.created_at desc)
      from (
        select id,campaign_id,code,max_redemptions,per_user_limit,is_active,created_at
        from public.discount_codes order by created_at desc
      ) x
    ), '[]'::jsonb)
  ) into v_result;

  return v_result;
end;
$function$;

revoke all on function private.admin_store_dashboard() from public, anon;
grant execute on function private.admin_store_dashboard() to authenticated;

create or replace function public.admin_store_dashboard()
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $function$
  select private.admin_store_dashboard();
$function$;

revoke all on function public.admin_store_dashboard() from public, anon;
grant execute on function public.admin_store_dashboard() to authenticated;

commit;