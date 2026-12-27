-- Gapino marketplace / advertising foundation.
-- Additive draft migration: review before applying to the live Supabase project.
-- Paid ad checkout is intentionally not enabled by this migration.

begin;

create table if not exists public.business_advertisements (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 100),
  description text not null default '' check (char_length(description) <= 5000),
  category text not null,
  destination_url text,
  media_path text,
  status text not null default 'draft'
    check (status in ('draft','pending_review','approved','rejected','paused','expired')),
  moderation_note text,
  reviewed_by uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint business_advertisements_schedule_check
    check (ends_at is null or starts_at is null or ends_at > starts_at)
);

create index if not exists business_advertisements_owner_created_idx
  on public.business_advertisements(owner_id, created_at desc);
create index if not exists business_advertisements_public_status_idx
  on public.business_advertisements(status, starts_at, ends_at)
  where status = 'approved';

create table if not exists public.advertisement_packages (
  id uuid primary key default gen_random_uuid(),
  package_key text not null unique,
  title text not null,
  description text not null default '',
  duration_days integer not null check (duration_days between 1 and 365),
  price_irr bigint not null check (price_irr > 0),
  placement text not null check (placement in ('feed','discovery','profile','business_directory')),
  is_active boolean not null default false,
  display_priority integer not null default 100,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.advertisement_campaigns (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  package_id uuid not null references public.advertisement_packages(id) on delete restrict,
  owner_id uuid not null references auth.users(id) on delete cascade,
  payment_order_id uuid unique references public.store_orders(id) on delete set null,
  status text not null default 'draft'
    check (status in ('draft','awaiting_payment','scheduled','active','paused','completed','cancelled','refunded')),
  price_snapshot_irr bigint not null check (price_snapshot_irr > 0),
  duration_days_snapshot integer not null check (duration_days_snapshot between 1 and 365),
  placement_snapshot text not null,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint advertisement_campaigns_schedule_check
    check (ends_at is null or starts_at is null or ends_at > starts_at)
);

create index if not exists advertisement_campaigns_owner_created_idx
  on public.advertisement_campaigns(owner_id, created_at desc);
create index if not exists advertisement_campaigns_delivery_idx
  on public.advertisement_campaigns(status, starts_at, ends_at)
  where status in ('scheduled','active');

alter table public.business_advertisements enable row level security;
alter table public.advertisement_packages enable row level security;
alter table public.advertisement_campaigns enable row level security;

drop policy if exists business_ads_select_visible_or_owner on public.business_advertisements;
create policy business_ads_select_visible_or_owner
  on public.business_advertisements for select to authenticated
  using (
    owner_id = (select auth.uid())
    or (
      status = 'approved'
      and (starts_at is null or starts_at <= now())
      and (ends_at is null or ends_at > now())
    )
  );

drop policy if exists business_ads_insert_owner_draft on public.business_advertisements;
create policy business_ads_insert_owner_draft
  on public.business_advertisements for insert to authenticated
  with check (
    owner_id = (select auth.uid()) and status = 'draft'
    and reviewed_by is null and reviewed_at is null and moderation_note is null
  );

drop policy if exists business_ads_update_owner_draft on public.business_advertisements;
create policy business_ads_update_owner_draft
  on public.business_advertisements for update to authenticated
  using (owner_id = (select auth.uid()) and status in ('draft','rejected'))
  with check (
    owner_id = (select auth.uid()) and status in ('draft','pending_review')
    and reviewed_by is null and reviewed_at is null and moderation_note is null
  );

drop policy if exists advertisement_packages_select_active on public.advertisement_packages;
create policy advertisement_packages_select_active
  on public.advertisement_packages for select to authenticated
  using (is_active);

drop policy if exists advertisement_campaigns_select_owner on public.advertisement_campaigns;
create policy advertisement_campaigns_select_owner
  on public.advertisement_campaigns for select to authenticated
  using (owner_id = (select auth.uid()));

drop policy if exists advertisement_campaigns_insert_owner_draft on public.advertisement_campaigns;
create policy advertisement_campaigns_insert_owner_draft
  on public.advertisement_campaigns for insert to authenticated
  with check (
    owner_id = (select auth.uid())
    and status = 'draft'
    and payment_order_id is null
    and exists (
      select 1 from public.business_advertisements a
      where a.id = advertisement_id and a.owner_id = (select auth.uid())
    )
    and exists (
      select 1 from public.advertisement_packages p
      where p.id = package_id and p.is_active
        and p.price_irr = price_snapshot_irr
        and p.duration_days = duration_days_snapshot
        and p.placement = placement_snapshot
    )
  );

drop policy if exists advertisement_campaigns_update_owner_draft on public.advertisement_campaigns;
create policy advertisement_campaigns_update_owner_draft
  on public.advertisement_campaigns for update to authenticated
  using (owner_id = (select auth.uid()) and status = 'draft')
  with check (
    owner_id = (select auth.uid()) and status = 'draft' and payment_order_id is null
    and exists (
      select 1 from public.business_advertisements a
      where a.id = advertisement_id and a.owner_id = (select auth.uid())
    )
    and exists (
      select 1 from public.advertisement_packages p
      where p.id = package_id and p.is_active
        and p.price_irr = price_snapshot_irr
        and p.duration_days = duration_days_snapshot
        and p.placement = placement_snapshot
    )
  );

grant select, insert, update on public.business_advertisements to authenticated;
grant select on public.advertisement_packages to authenticated;
grant select, insert, update on public.advertisement_campaigns to authenticated;
grant all on public.business_advertisements to service_role;
grant all on public.advertisement_packages to service_role;
grant all on public.advertisement_campaigns to service_role;

commit;
