begin;

-- Gold pricing: prices are stored in IRR and shown to users in toman.
update public.gold_plans
set price_minor_units = case plan_key
      when 'gold_monthly' then 1790000
      when 'gold_yearly' then 12000000
      else price_minor_units
    end,
    currency_code = 'IRR',
    features = features || jsonb_build_object(
      'giftable', true,
      'renewal_mode', 'manual',
      'discounts_supported', true
    ),
    updated_at = now()
where plan_key in ('gold_monthly','gold_yearly');

-- Lifetime founder entitlement is represented explicitly, not as a far-future expiry.
alter table public.gold_subscriptions
  add column if not exists is_lifetime boolean not null default false,
  add column if not exists gifted_by_user_id uuid references public.profiles(id) on delete set null,
  add column if not exists grant_source text not null default 'purchase';

alter table public.gold_subscriptions
  drop constraint if exists gold_subscriptions_active_period_required_chk,
  drop constraint if exists subscription_dates_valid;

alter table public.gold_subscriptions
  add constraint gold_subscriptions_grant_source_chk
    check (grant_source in ('purchase','gift','founder_grant','admin_grant')),
  add constraint gold_subscriptions_period_policy_chk
    check (
      status <> 'active'
      or (
        starts_at is not null
        and (
          (is_lifetime = true and ends_at is null and grant_source in ('founder_grant','admin_grant'))
          or
          (is_lifetime = false and ends_at is not null and ends_at > starts_at)
        )
      )
    );

create or replace function public.has_active_gold_subscription()
returns boolean
language sql
stable
security invoker
set search_path = ''
as $function$
  select exists (
    select 1
    from public.gold_subscriptions gs
    where gs.user_id = (select auth.uid())
      and gs.status = 'active'
      and gs.starts_at <= now()
      and (gs.is_lifetime = true or gs.ends_at > now())
  );
$function$;

-- Expand the existing catalog rather than creating a parallel store.
alter table public.store_items
  drop constraint if exists store_items_category_check,
  add constraint store_items_category_check
    check (category in ('frame','badge','title','theme','cosmetic','sticker','game_item'));

alter table public.user_items
  drop constraint if exists user_items_source_check,
  add constraint user_items_source_check
    check (source in ('purchase','reward','admin','gift'));

alter table public.gold_transactions
  drop constraint if exists gold_transactions_transaction_type_check,
  add constraint gold_transactions_transaction_type_check
    check (transaction_type in ('reward','purchase','refund','admin_adjustment','gift_sent','gift_received'));

-- Configurable coin packages. Prices remain unset until the owner/admin defines them.
create table if not exists public.coin_packages (
  id uuid primary key default gen_random_uuid(),
  package_key text not null unique,
  coin_amount bigint not null check (coin_amount > 0),
  price_irr bigint check (price_irr is null or price_irr > 0),
  currency_code text not null default 'IRR' check (currency_code = 'IRR'),
  is_active boolean not null default false,
  metadata jsonb not null default '{}'::jsonb check (jsonb_typeof(metadata) = 'object'),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

-- Global discount campaigns and redeemable codes. No campaign is activated by this migration.
create table if not exists public.discount_campaigns (
  id uuid primary key default gen_random_uuid(),
  campaign_key text not null unique,
  title text not null check (char_length(title) between 1 and 100),
  discount_type text not null check (discount_type in ('percentage','fixed_irr')),
  discount_value bigint not null check (discount_value > 0),
  applies_to text[] not null default array['gold_monthly','gold_yearly','coin_package','store_item']::text[],
  audience text not null default 'all_users' check (audience = 'all_users'),
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  max_redemptions bigint check (max_redemptions is null or max_redemptions > 0),
  is_active boolean not null default false,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint discount_campaigns_period_chk check (ends_at > starts_at),
  constraint discount_campaigns_percent_chk check (discount_type <> 'percentage' or discount_value <= 100)
);

create table if not exists public.discount_codes (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.discount_campaigns(id) on delete cascade,
  code text not null unique check (code = upper(code) and char_length(code) between 4 and 40),
  max_redemptions bigint check (max_redemptions is null or max_redemptions > 0),
  per_user_limit integer not null default 1 check (per_user_limit > 0),
  is_active boolean not null default false,
  created_at timestamptz not null default now()
);

-- Purchase records are created server-side; a payment is not considered paid until a trusted
-- payment callback verifies the provider reference.
create table if not exists public.store_orders (
  id uuid primary key default gen_random_uuid(),
  purchaser_id uuid not null references public.profiles(id) on delete restrict,
  recipient_id uuid references public.profiles(id) on delete restrict,
  order_type text not null check (order_type in ('gold_subscription','coin_package','store_item')),
  plan_key text references public.gold_plans(plan_key) on delete restrict,
  coin_package_id uuid references public.coin_packages(id) on delete restrict,
  store_item_id uuid references public.store_items(id) on delete restrict,
  amount_irr bigint not null check (amount_irr > 0),
  currency_code text not null default 'IRR' check (currency_code = 'IRR'),
  status text not null default 'pending' check (status in ('pending','paid','failed','refunded','cancelled')),
  payment_provider text,
  provider_reference text,
  idempotency_key uuid not null,
  created_at timestamptz not null default now(),
  paid_at timestamptz,
  constraint store_orders_product_shape_chk check (
    (order_type = 'gold_subscription' and plan_key is not null and coin_package_id is null and store_item_id is null)
    or (order_type = 'coin_package' and plan_key is null and coin_package_id is not null and store_item_id is null)
    or (order_type = 'store_item' and plan_key is null and coin_package_id is null and store_item_id is not null)
  ),
  constraint store_orders_paid_timestamp_chk check ((status <> 'paid') or paid_at is not null)
);

create unique index if not exists store_orders_purchaser_idempotency_uidx
  on public.store_orders(purchaser_id,idempotency_key);
create unique index if not exists store_orders_provider_reference_uidx
  on public.store_orders(provider_reference) where provider_reference is not null;

-- Gift intents/history. Fulfilment is server-side and must update the ledger/inventory atomically.
create table if not exists public.store_gifts (
  id uuid primary key default gen_random_uuid(),
  sender_id uuid not null references public.profiles(id) on delete restrict,
  recipient_id uuid not null references public.profiles(id) on delete restrict,
  gift_type text not null check (gift_type in ('coins','store_item','gold_subscription')),
  coin_amount bigint,
  store_item_id uuid references public.store_items(id) on delete restrict,
  order_id uuid references public.store_orders(id) on delete restrict,
  status text not null default 'pending' check (status in ('pending','accepted','cancelled','expired')),
  idempotency_key uuid not null,
  created_at timestamptz not null default now(),
  fulfilled_at timestamptz,
  constraint store_gifts_not_self_chk check (sender_id <> recipient_id),
  constraint store_gifts_payload_chk check (
    (gift_type = 'coins' and coin_amount > 0 and store_item_id is null and order_id is null)
    or (gift_type = 'store_item' and coin_amount is null and store_item_id is not null and order_id is null)
    or (gift_type = 'gold_subscription' and coin_amount is null and store_item_id is null and order_id is not null)
  ),
  constraint store_gifts_fulfilment_chk check ((status <> 'accepted') or fulfilled_at is not null)
);
create unique index if not exists store_gifts_sender_idempotency_uidx
  on public.store_gifts(sender_id,idempotency_key);
create index if not exists store_gifts_recipient_created_idx
  on public.store_gifts(recipient_id,created_at desc);

-- Exposed catalog reads are limited to active coin packages. Sensitive order, code and campaign
-- management remains server-side until an authenticated manager API is implemented.
alter table public.coin_packages enable row level security;
alter table public.discount_campaigns enable row level security;
alter table public.discount_codes enable row level security;
alter table public.store_orders enable row level security;
alter table public.store_gifts enable row level security;

revoke all on public.coin_packages, public.discount_campaigns, public.discount_codes,
  public.store_orders, public.store_gifts from public, anon, authenticated, service_role;
grant select on public.coin_packages to authenticated;
grant select on public.store_orders, public.store_gifts to authenticated;

create policy coin_packages_select_active
  on public.coin_packages for select to authenticated using (is_active = true);

create policy store_orders_select_participant
  on public.store_orders for select to authenticated
  using (purchaser_id = (select auth.uid()) or recipient_id = (select auth.uid()));

create policy store_gifts_select_participant
  on public.store_gifts for select to authenticated
  using (sender_id = (select auth.uid()) or recipient_id = (select auth.uid()));

-- All writes are intentionally reserved for trusted server-side code.
grant all on public.coin_packages, public.discount_campaigns, public.discount_codes,
  public.store_orders, public.store_gifts to service_role;

-- Grant the founder lifetime Gold on the already verified Auth account.
do $block$
begin
  if not exists (
    select 1 from public.profiles
    where id = '7bee58ac-5c82-4a06-baad-b7d9e6e65587'::uuid
  ) then
    raise exception 'Verified founder profile is missing; no subscription was granted';
  end if;

  if exists (
    select 1 from public.gold_subscriptions
    where user_id = '7bee58ac-5c82-4a06-baad-b7d9e6e65587'::uuid
      and status = 'active'
  ) then
    raise exception 'Founder already has an active subscription; review before replacing it';
  end if;

  insert into public.gold_subscriptions
    (user_id,plan_key,status,starts_at,ends_at,is_lifetime,grant_source)
  values
    ('7bee58ac-5c82-4a06-baad-b7d9e6e65587'::uuid,'gold_yearly','active',now(),null,true,'founder_grant');
end;
$block$;

commit;