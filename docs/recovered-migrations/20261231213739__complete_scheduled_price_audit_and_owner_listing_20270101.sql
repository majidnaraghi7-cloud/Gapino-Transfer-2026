create or replace function private.log_product_price_change()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare
  v_old_price bigint;
  v_new_price bigint;
  v_product_type text;
  v_product_key text;
  v_actor uuid;
  v_reason text;
begin
  if tg_table_name = 'coin_packages' then
    v_product_type := 'coin_package';
    v_old_price := case when tg_op = 'INSERT' then null else old.price_irr end;
    v_new_price := new.price_irr;
    v_product_key := new.package_key;
  elsif tg_table_name = 'advertisement_packages' then
    v_product_type := 'advertisement_package';
    v_old_price := case when tg_op = 'INSERT' then null else old.price_irr end;
    v_new_price := new.price_irr;
    v_product_key := new.package_key;
  else
    raise exception 'Unsupported price audit table';
  end if;
  v_actor := coalesce(auth.uid(), nullif(current_setting('app.price_change_actor', true), '')::uuid);
  v_reason := coalesce(nullif(current_setting('app.price_change_reason', true), ''),
    case when tg_op='INSERT' then 'Package created with initial price' else 'Admin package price change' end);
  if v_new_price is not null and (tg_op='INSERT' or v_old_price is distinct from v_new_price) then
    insert into private.product_price_history(product_type,product_id,product_key,old_price_irr,new_price_irr,currency_code,changed_by,change_reason)
    values(v_product_type,new.id,v_product_key,v_old_price,v_new_price,'IRR',v_actor,left(v_reason,250));
  end if;
  return new;
end;
$function$;

create or replace function public.admin_list_scheduled_product_price_changes()
returns table(id uuid,product_type text,product_key text,new_price_irr bigint,effective_at timestamptz,status text,change_reason text,created_at timestamptz,applied_at timestamptz,error_message text)
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
begin
  if auth.uid() is null or not private.is_gapino_owner() then
    raise exception 'Gapino owner authorization required' using errcode='42501';
  end if;
  return query select s.id,s.product_type,s.product_key,s.new_price_irr,s.effective_at,s.status,s.change_reason,s.created_at,s.applied_at,s.error_message
    from private.product_price_schedules s order by s.effective_at desc,s.created_at desc;
end;
$function$;
revoke all on function public.admin_list_scheduled_product_price_changes() from public, anon;
grant execute on function public.admin_list_scheduled_product_price_changes() to authenticated;

create or replace function private.apply_due_product_price_changes()
returns integer
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare r record; v_count integer:=0; v_old bigint;
begin
  for r in select * from private.product_price_schedules where status='pending' and effective_at<=clock_timestamp() order by effective_at,id for update skip locked loop
    begin
      perform set_config('app.price_change_actor',coalesce(r.created_by::text,''),true);
      perform set_config('app.price_change_reason',r.change_reason,true);
      if r.product_type='gold_plan' then
        select price_minor_units into v_old from public.gold_plans where plan_key=r.product_key for update;
        if not found then raise exception 'Gold plan no longer exists'; end if;
        update public.gold_plans set price_minor_units=r.new_price_irr,updated_at=clock_timestamp() where plan_key=r.product_key;
        insert into private.gold_plan_price_history(plan_key,old_price_minor_units,new_price_minor_units,currency_code,changed_by,change_reason,effective_at)
          select r.product_key,v_old,r.new_price_irr,currency_code,r.created_by,r.change_reason,clock_timestamp() from public.gold_plans where plan_key=r.product_key;
      elsif r.product_type='coin_package' then
        update public.coin_packages set price_irr=r.new_price_irr,updated_at=clock_timestamp() where package_key=r.product_key;
        if not found then raise exception 'Coin package no longer exists'; end if;
      elsif r.product_type='advertisement_package' then
        update public.advertisement_packages set price_irr=r.new_price_irr,updated_at=clock_timestamp() where package_key=r.product_key;
        if not found then raise exception 'Advertisement package no longer exists'; end if;
      end if;
      update private.product_price_schedules set status='applied',applied_at=clock_timestamp(),error_message=null where id=r.id;
      v_count:=v_count+1;
    exception when others then
      update private.product_price_schedules set status='failed',error_message=left(sqlerrm,500) where id=r.id;
    end;
  end loop;
  return v_count;
end;
$function$;
revoke all on function private.apply_due_product_price_changes() from public, anon, authenticated;
grant execute on function private.apply_due_product_price_changes() to service_role;
