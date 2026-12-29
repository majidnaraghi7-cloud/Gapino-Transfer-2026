-- Consolidate permissive SELECT policies without changing access conditions.
drop policy if exists advertisement_campaigns_moderator_select on public.advertisement_campaigns;
drop policy if exists advertisement_campaigns_select_active on public.advertisement_campaigns;
drop policy if exists advertisement_campaigns_select_owner on public.advertisement_campaigns;
create policy advertisement_campaigns_select_scoped
  on public.advertisement_campaigns for select to authenticated
  using (
    owner_id = (select auth.uid())
    or private.is_gapino_moderator()
    or (status='active' and starts_at <= now() and ends_at > now())
  );

drop policy if exists advertisement_packages_owner_select on public.advertisement_packages;
drop policy if exists advertisement_packages_select_active on public.advertisement_packages;
create policy advertisement_packages_select_scoped
  on public.advertisement_packages for select to authenticated
  using (is_active or private.is_gapino_owner());

drop policy if exists business_ads_moderator_select_queue on public.business_advertisements;
drop policy if exists business_ads_select_visible_or_owner on public.business_advertisements;
create policy business_ads_select_scoped
  on public.business_advertisements for select to authenticated
  using (
    owner_id = (select auth.uid())
    or private.is_gapino_moderator()
    or (
      status='approved'
      and (starts_at is null or starts_at <= now())
      and (ends_at is null or ends_at > now())
    )
  );
