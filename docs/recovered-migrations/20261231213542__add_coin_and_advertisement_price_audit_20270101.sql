create table if not exists private.product_price_history (
  id uuid primary key default gen_random_uuid(),
  product_type text not null check (product_type in ('coin_package','advertisement_package')),
  product_id uuid not null,
  product_key text not null,
  old_price_irr bigint,
  new_price_irr bigint not null check (new_price_irr > 0),
  currency_code text not null default 'IRR' check (currency_code = 'IRR'),
  changed_by uuid,
  change_reason text not null default 'Admin package price change',
  effective_at timestamptz not null default clock_timestamp()
);

create index if not exists product_price_history_lookup_idx
  on private.product_price_history (product_type, product_key, effective_at desc);

alter table private.product_price_history enable row level security;
revoke all on table private.product_price_history from public, anon, authenticated;

grant select, insert on private.product_price_history to postgres;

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

  if v_new_price is not null and (tg_op = 'INSERT' or v_old_price is distinct from v_new_price) then
    insert into private.product_price_history
      (product_type, product_id, product_key, old_price_irr, new_price_irr, currency_code, changed_by, change_reason)
    values
      (v_product_type, new.id, v_product_key, v_old_price, v_new_price, 'IRR', auth.uid(),
       case when tg_op = 'INSERT' then 'Package created with initial price' else 'Admin package price change' end);
  end if;
  return new;
end;
$function$;

revoke all on function private.log_product_price_change() from public, anon, authenticated;

drop trigger if exists coin_packages_price_audit on public.coin_packages;
create trigger coin_packages_price_audit
after insert or update of price_irr on public.coin_packages
for each row execute function private.log_product_price_change();

drop trigger if exists advertisement_packages_price_audit on public.advertisement_packages;
create trigger advertisement_packages_price_audit
after insert or update of price_irr on public.advertisement_packages
for each row execute function private.log_product_price_change();