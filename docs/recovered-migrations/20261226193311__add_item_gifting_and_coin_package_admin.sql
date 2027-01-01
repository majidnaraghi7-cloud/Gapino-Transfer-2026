begin;

create or replace function private.transfer_store_item(
  p_recipient_id uuid,
  p_item_id uuid,
  p_request_id uuid
)
returns jsonb
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_sender uuid := auth.uid();
  v_gift_id uuid;
  v_item_title text;
begin
  if v_sender is null then raise exception 'Authentication required'; end if;
  if p_recipient_id is null or p_recipient_id = v_sender then raise exception 'Invalid recipient'; end if;
  if p_item_id is null or p_request_id is null then raise exception 'Item and request ID are required'; end if;
  if not exists(select 1 from public.profiles p where p.id=p_recipient_id) then
    raise exception 'Recipient does not exist';
  end if;
  if private.is_blocked_pair(v_sender,p_recipient_id) then
    raise exception 'Gift transfer is unavailable';
  end if;

  if exists(select 1 from public.store_gifts g where g.sender_id=v_sender and g.idempotency_key=p_request_id) then
    return jsonb_build_object('status','already_processed');
  end if;

  select si.title into v_item_title
  from public.store_items si
  where si.id=p_item_id
    and coalesce(si.metadata->>'giftable','true') <> 'false'
  for share;
  if v_item_title is null then raise exception 'Item is unavailable for gifting'; end if;

  if exists(select 1 from public.user_items ui where ui.user_id=p_recipient_id and ui.item_id=p_item_id) then
    raise exception 'Recipient already owns this item';
  end if;

  delete from public.user_items
  where user_id=v_sender and item_id=p_item_id;
  if not found then raise exception 'You do not own this item'; end if;

  insert into public.user_items(user_id,item_id,source)
  values(p_recipient_id,p_item_id,'gift');

  insert into public.store_gifts
    (sender_id,recipient_id,gift_type,store_item_id,status,idempotency_key,fulfilled_at)
  values
    (v_sender,p_recipient_id,'store_item',p_item_id,'accepted',p_request_id,now())
  returning id into v_gift_id;

  return jsonb_build_object('status','success','gift_id',v_gift_id,'item_id',p_item_id,'item_title',v_item_title);
end;
$function$;

revoke all on function private.transfer_store_item(uuid,uuid,uuid) from public, anon;
grant execute on function private.transfer_store_item(uuid,uuid,uuid) to authenticated;

create or replace function public.transfer_store_item(
  p_recipient_id uuid,
  p_item_id uuid,
  p_request_id uuid
)
returns jsonb
language sql
security invoker
set search_path = ''
as $function$
  select private.transfer_store_item(p_recipient_id,p_item_id,p_request_id);
$function$;

revoke all on function public.transfer_store_item(uuid,uuid,uuid) from public, anon;
grant execute on function public.transfer_store_item(uuid,uuid,uuid) to authenticated;

create or replace function private.admin_upsert_coin_package(
  p_package_id uuid,
  p_package_key text,
  p_coin_amount bigint,
  p_price_irr bigint,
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
  if p_package_key is null or char_length(btrim(p_package_key)) not between 1 and 80
     or p_coin_amount is null or p_coin_amount <= 0
     or (p_price_irr is not null and p_price_irr <= 0)
     or p_is_active is null or (p_is_active and p_price_irr is null)
     or p_metadata is null or jsonb_typeof(p_metadata) <> 'object' then
    raise exception 'Invalid coin package data';
  end if;

  if p_package_id is null then
    insert into public.coin_packages(package_key,coin_amount,price_irr,currency_code,is_active,metadata)
    values(btrim(p_package_key),p_coin_amount,p_price_irr,'IRR',p_is_active,p_metadata)
    returning id into v_id;
  else
    update public.coin_packages
      set package_key=btrim(p_package_key),coin_amount=p_coin_amount,price_irr=p_price_irr,
          currency_code='IRR',is_active=p_is_active,metadata=p_metadata,updated_at=now()
      where id=p_package_id
      returning id into v_id;
    if v_id is null then raise exception 'Coin package not found'; end if;
  end if;
  return v_id;
end;
$function$;

revoke all on function private.admin_upsert_coin_package(uuid,text,bigint,bigint,boolean,jsonb) from public, anon;
grant execute on function private.admin_upsert_coin_package(uuid,text,bigint,bigint,boolean,jsonb) to authenticated;

create or replace function public.admin_upsert_coin_package(
  p_package_id uuid,
  p_package_key text,
  p_coin_amount bigint,
  p_price_irr bigint,
  p_is_active boolean,
  p_metadata jsonb
)
returns uuid
language sql
security invoker
set search_path = ''
as $function$
  select private.admin_upsert_coin_package(p_package_id,p_package_key,p_coin_amount,p_price_irr,p_is_active,p_metadata);
$function$;

revoke all on function public.admin_upsert_coin_package(uuid,text,bigint,bigint,boolean,jsonb) from public, anon;
grant execute on function public.admin_upsert_coin_package(uuid,text,bigint,bigint,boolean,jsonb) to authenticated;

commit;