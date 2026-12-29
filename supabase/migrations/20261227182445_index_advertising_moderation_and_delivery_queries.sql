-- Cover marketplace foreign keys and hot owner/moderator/feed queries.
create index if not exists advertisement_moderation_audit_actor_idx
  on private.advertisement_moderation_audit(actor_id);
create index if not exists advertisement_campaigns_advertisement_idx
  on public.advertisement_campaigns(advertisement_id);
create index if not exists advertisement_campaigns_package_idx
  on public.advertisement_campaigns(package_id);
create index if not exists business_advertisements_reviewed_by_idx
  on public.business_advertisements(reviewed_by);
create index if not exists business_advertisements_owner_created_idx
  on public.business_advertisements(owner_id,created_at desc);
create index if not exists business_advertisements_pending_review_idx
  on public.business_advertisements(created_at)
  where status='pending_review';
create index if not exists advertisement_campaigns_owner_created_idx
  on public.advertisement_campaigns(owner_id,created_at desc);
create index if not exists advertisement_campaigns_active_placement_window_idx
  on public.advertisement_campaigns(placement_snapshot,starts_at,ends_at)
  where status='active';
