create table if not exists private.product_price_schedules (
  id uuid primary key default gen_random_uuid(),
  product_type text not null check (product_type in ('gold_plan','coin_package','advertisement_package')),
  product_key text not null,
  new_price_irr bigint not null check (new_price_irr > 0),
  effective_at timestamptz not null,
  status text not null default 'pending' check (status in ('pending','applied','cancelled','failed')),
  change_reason text not null default 'Scheduled owner price change',
  created_by uuid,
  created_at timestamptz not null default clock_timestamp(),
  applied_at timestamptz,
  error_message text
);
create unique index if not exists product_price_schedules_one_pending_idx
  on private.product_price_schedules(product_type, product_key) where status='pending';
create index if not exists product_price_schedules_due_idx
  on private.product_price_schedules(effective_at) where status='pending';
alter table private.product_price_schedules enable row level security;
revoke all on table private.product_price_schedules from public, anon, authenticated;

create or replace function public.admin_schedule_product_price_change(
  p_product_type text,
  p_product_key text,
  p_new_price_irr bigint,
  p_effective_at timestamptz,
  p_change_reason text default 'Scheduled owner price change'
) returns uuid
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare v_id uuid;
begin
  if auth.uid() is null or not private.is_gapino_owner() then
    raise exception 'Gapino owner authorization required' using errcode='42501';
  end if;
  if p_product_type not in ('gold_plan','coin_package','advertisement_package')
     or nullif(btrim(p_product_key),'') is null
     or p_new_price_irr is null or p_new_price_irr <= 0
     or p_effective_at is null or p_effective_at <= clock_timestamp() then
    raise exception 'Invalid scheduled price change';
  end if;
  if p_product_type='gold_plan' and not exists(select 1 from public.gold_plans where plan_key=p_product_key) then
    raise exception 'Gold plan not found';
  elsif p_product_type='coin_package' and not exists(select 1 from public.coin_packages where package_key=p_product_key) then
    raise exception 'Coin package not found';
  elsif p_product_type='advertisement_package' and not exists(select 1 from public.advertisement_packages where package_key=p_product_key) then
    raise exception 'Advertisement package not found';
  end if;
  insert into private.product_price_schedules(product_type,product_key,new_price_irr,effective_at,change_reason,created_by)
  values(p_product_type,btrim(p_product_key),p_new_price_irr,p_effective_at,
    left(coalesce(nullif(btrim(p_change_reason),''),'Scheduled owner price change'),250),auth.uid())
  returning id into v_id;
  return v_id;
end;
$function$;
revoke all on function public.admin_schedule_product_price_change(text,text,bigint,timestamptz,text) from public, anon;
grant execute on function public.admin_schedule_product_price_change(text,text,bigint,timestamptz,text) to authenticated;

create or replace function public.admin_cancel_scheduled_product_price_change(p_schedule_id uuid)
returns boolean
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare v_count integer;
begin
  if auth.uid() is null or not private.is_gapino_owner() then
    raise exception 'Gapino owner authorization required' using errcode='42501';
  end if;
  update private.product_price_schedules set status='cancelled'
  where id=p_schedule_id and status='pending' and effective_at>clock_timestamp();
  get diagnostics v_count = row_count;
  return v_count=1;
end;
$function$;
revoke all on function public.admin_cancel_scheduled_product_price_change(uuid) from public, anon;
grant execute on function public.admin_cancel_scheduled_product_price_change(uuid) to authenticated;

create or replace function private.apply_due_product_price_changes()
returns integer
language plpgsql
security definer
set search_path = pg_catalog, pg_temp
as $function$
declare r record; v_count integer:=0; v_old bigint;
begin
  for r in select * from private.product_price_schedules
    where status='pending' and effective_at<=clock_timestamp()
    order by effective_at,id for update skip locked
  loop
    begin
      if r.product_type='gold_plan' then
        select price_minor_units into v_old from public.gold_plans where plan_key=r.product_key for update;
        if not found then raise exception 'Gold plan no longer exists'; end if;
        update public.gold_plans set price_minor_units=r.new_price_irr,updated_at=clock_timestamp()
          where plan_key=r.product_key;
        insert into private.gold_plan_price_history(plan_key,old_price_minor_units,new_price_minor_units,currency_code,changed_by,change_reason,effective_at)
          select r.product_key,v_old,r.new_price_irr,currency_code,r.created_by,r.change_reason,clock_timestamp()
          from public.gold_plans where plan_key=r.product_key;
      elsif r.product_type='coin_package' then
        update public.coin_packages set price_irr=r.new_price_irr,updated_at=clock_timestamp()
          where package_key=r.product_key;
        if not found then raise exception 'Coin package no longer exists'; end if;
      elsif r.product_type='advertisement_package' then
        update public.advertisement_packages set price_irr=r.new_price_irr,updated_at=clock_timestamp()
          where package_key=r.product_key;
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
