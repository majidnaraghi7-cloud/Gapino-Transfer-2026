-- Gapino marketplace / advertising foundation.
-- Additive draft migration: review before applying to the live Supabase project.
-- Paid ad checkout is intentionally not enabled by this migration.

begin;

create table if not exists public.business_advertisements (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references auth.users(id) on delete cascade,
  title text not null check (char_length(btrim(title)) between 3 and 100),
  description text not null default '' check (char_length(description) <= 5000),
  category text not null check (char_length(btrim(category)) between 2 and 60),
  destination_url text check (destination_url is null or (destination_url ~* '^https://' and destination_url !~ '[[:space:]]')),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
),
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

create table if not exists private.advertisement_moderation_audit (
  id uuid primary key default gen_random_uuid(),
  advertisement_id uuid not null references public.business_advertisements(id) on delete restrict,
  actor_id uuid not null references auth.users(id) on delete restrict,
  previous_status text not null,
  new_status text not null check (new_status in ('approved','rejected')),
  moderation_note text,
  created_at timestamptz not null default now()
);

create index if not exists advertisement_moderation_audit_ad_created_idx
  on private.advertisement_moderation_audit(advertisement_id, created_at desc);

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

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
create policy business_ads_moderator_select_queue
  on public.business_advertisements for select to authenticated
  using (private.is_gapino_moderator());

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


create or replace function private.review_business_advertisement(
  p_advertisement_id uuid,
  p_decision text,
  p_moderation_note text default null
)
returns jsonb
language plpgsql
security definer
set search_path to ''
as $function$
declare
  v_actor uuid := auth.uid();
  v_ad public.business_advertisements%rowtype;
  v_new_status text;
  v_note text := nullif(btrim(coalesce(p_moderation_note, '')), '');
begin
  if v_actor is null or not private.is_gapino_moderator() then
    raise exception 'Moderator access required' using errcode = '42501';
  end if;
  if p_advertisement_id is null or p_decision not in ('approve','reject')
     or char_length(coalesce(v_note, '')) > 500 then
    raise exception 'Invalid advertisement review request';
  end if;
  if p_decision = 'reject' and v_note is null then
    raise exception 'A reason is required when rejecting an advertisement';
  end if;

  select * into v_ad
  from public.business_advertisements
  where id = p_advertisement_id
  for update;

  if not found or v_ad.status <> 'pending_review' then
    raise exception 'Advertisement is not awaiting review';
  end if;

  v_new_status := case when p_decision = 'approve' then 'approved' else 'rejected' end;

  update public.business_advertisements
  set status = v_new_status,
      moderation_note = v_note,
      reviewed_by = v_actor,
      reviewed_at = now(),
      updated_at = now()
  where id = p_advertisement_id;

  insert into private.advertisement_moderation_audit(
    advertisement_id, actor_id, previous_status, new_status, moderation_note
  ) values (
    p_advertisement_id, v_actor, v_ad.status, v_new_status, v_note
  );

  return jsonb_build_object(
    'advertisement_id', p_advertisement_id,
    'status', v_new_status,
    'reviewed_at', now()
  );
end;
$function$;

revoke all on function private.review_business_advertisement(uuid,text,text) from public;
grant execute on function private.review_business_advertisement(uuid,text,text) to authenticated;
grant all on private.advertisement_moderation_audit to service_role;

create or replace function private.touch_advertisement_updated_at()
returns trigger
language plpgsql
set search_path to ''
as $function$
begin
  new.updated_at := now();
  return new;
end;
$function$;

drop trigger if exists business_advertisements_touch_updated_at on public.business_advertisements;
create trigger business_advertisements_touch_updated_at
before update on public.business_advertisements
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_packages_touch_updated_at on public.advertisement_packages;
create trigger advertisement_packages_touch_updated_at
before update on public.advertisement_packages
for each row execute function private.touch_advertisement_updated_at();

drop trigger if exists advertisement_campaigns_touch_updated_at on public.advertisement_campaigns;
create trigger advertisement_campaigns_touch_updated_at
before update on public.advertisement_campaigns
for each row execute function private.touch_advertisement_updated_at();

commit;
