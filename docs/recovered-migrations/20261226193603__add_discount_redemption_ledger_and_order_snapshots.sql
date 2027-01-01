
alter table public.store_orders
  add column if not exists subtotal_irr bigint,
  add column if not exists discount_irr bigint not null default 0,
  add column if not exists discount_campaign_id uuid,
  add column if not exists discount_code_id uuid,
  add column if not exists product_snapshot jsonb not null default '{}'::jsonb;

alter table public.store_orders
  add constraint store_orders_subtotal_irr_positive_chk
    check (subtotal_irr is null or subtotal_irr > 0),
  add constraint store_orders_discount_irr_nonnegative_chk
    check (discount_irr >= 0),
  add constraint store_orders_discount_not_above_subtotal_chk
    check (subtotal_irr is null or discount_irr <= subtotal_irr),
  add constraint store_orders_product_snapshot_object_chk
    check (jsonb_typeof(product_snapshot) = 'object');

alter table public.store_orders
  add constraint store_orders_discount_campaign_id_fkey
    foreign key (discount_campaign_id) references public.discount_campaigns(id) on delete restrict,
  add constraint store_orders_discount_code_id_fkey
    foreign key (discount_code_id) references public.discount_codes(id) on delete restrict;

create index if not exists store_orders_discount_campaign_idx
  on public.store_orders(discount_campaign_id, created_at desc)
  where discount_campaign_id is not null;
create index if not exists store_orders_discount_code_idx
  on public.store_orders(discount_code_id, created_at desc)
  where discount_code_id is not null;

create table if not exists public.discount_redemptions (
  id uuid primary key default gen_random_uuid(),
  campaign_id uuid not null references public.discount_campaigns(id) on delete restrict,
  discount_code_id uuid references public.discount_codes(id) on delete restrict,
  order_id uuid not null unique references public.store_orders(id) on delete restrict,
  purchaser_id uuid not null references public.profiles(id) on delete restrict,
  recipient_id uuid references public.profiles(id) on delete restrict,
  subtotal_irr bigint not null check (subtotal_irr > 0),
  discount_irr bigint not null check (discount_irr >= 0 and discount_irr <= subtotal_irr),
  final_amount_irr bigint not null check (final_amount_irr > 0),
  status text not null default 'reserved'
    check (status in ('reserved','consumed','released')),
  reserved_until timestamptz not null,
  consumed_at timestamptz,
  released_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint discount_redemptions_amounts_match_chk
    check (final_amount_irr = subtotal_irr - discount_irr),
  constraint discount_redemptions_status_timestamps_chk
    check (
      (status = 'reserved' and consumed_at is null and released_at is null)
      or (status = 'consumed' and consumed_at is not null and released_at is null)
      or (status = 'released' and released_at is not null and consumed_at is null)
    )
);

create index if not exists discount_redemptions_campaign_status_idx
  on public.discount_redemptions(campaign_id, status, reserved_until);
create index if not exists discount_redemptions_code_status_idx
  on public.discount_redemptions(discount_code_id, status, reserved_until)
  where discount_code_id is not null;
create index if not exists discount_redemptions_user_campaign_idx
  on public.discount_redemptions(purchaser_id, campaign_id, status);
create index if not exists discount_redemptions_user_code_idx
  on public.discount_redemptions(purchaser_id, discount_code_id, status)
  where discount_code_id is not null;

alter table public.discount_redemptions enable row level security;
revoke all on table public.discount_redemptions from public, anon, authenticated;
grant all on table public.discount_redemptions to service_role;
