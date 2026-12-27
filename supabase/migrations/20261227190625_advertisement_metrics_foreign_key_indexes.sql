-- Cover the user and owner foreign keys used by campaign event/metric rows.
create index if not exists advertisement_campaign_event_dedup_user_idx
  on private.advertisement_campaign_event_dedup(user_id);
create index if not exists advertisement_campaign_daily_metrics_owner_idx
  on public.advertisement_campaign_daily_metrics(owner_id);
