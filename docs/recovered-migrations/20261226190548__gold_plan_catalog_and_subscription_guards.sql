create table if not exists public.gold_plans (
  plan_key text primary key
    check (plan_key in ('gold_monthly', 'gold_yearly')),
  duration_days smallint not null
    check (duration_days in (30, 365)),
  price_minor_units bigint null
    check (price_minor_units is null or price_minor_units >= 0),
  currency_code text null
    check (currency_code is null or currency_code ~ '^[A-Z]{3}$'),
  is_active boolean not null default true,
  features jsonb not null default '{}'::jsonb
    check (jsonb_typeof(features) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.gold_plans enable row level security;
revoke all on table public.gold_plans from public, anon, authenticated;
grant select on table public.gold_plans to authenticated;

drop policy if exists gold_plans_select_active on public.gold_plans;
create policy gold_plans_select_active
on public.gold_plans
for select
to authenticated
using (is_active = true);

insert into public.gold_plans (plan_key, duration_days, is_active)
values
  ('gold_monthly', 30, true),
  ('gold_yearly', 365, true)
on conflict (plan_key) do nothing;

create unique index if not exists gold_subscriptions_one_active_per_user_uidx
on public.gold_subscriptions (user_id)
where status = 'active';

create unique index if not exists gold_subscriptions_payment_reference_uidx
on public.gold_subscriptions (payment_reference)
where payment_reference is not null;

alter table public.gold_subscriptions
  add constraint gold_subscriptions_valid_period_chk
  check (
    starts_at is null
    or ends_at is null
    or ends_at > starts_at
  );

alter table public.gold_subscriptions
  add constraint gold_subscriptions_active_period_required_chk
  check (
    status <> 'active'
    or (starts_at is not null and ends_at is not null and ends_at > starts_at)
  );