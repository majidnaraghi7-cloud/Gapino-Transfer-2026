
create index if not exists gold_plan_price_history_changed_by_idx
  on private.gold_plan_price_history (changed_by);

create index if not exists discount_campaigns_created_by_idx
  on public.discount_campaigns (created_by);

create index if not exists discount_codes_campaign_id_idx
  on public.discount_codes (campaign_id);

create index if not exists discount_redemptions_recipient_id_idx
  on public.discount_redemptions (recipient_id);

create index if not exists gold_subscriptions_gifted_by_user_id_idx
  on public.gold_subscriptions (gifted_by_user_id);

create index if not exists store_gifts_order_id_idx
  on public.store_gifts (order_id);

create index if not exists store_gifts_store_item_id_idx
  on public.store_gifts (store_item_id);

create index if not exists store_orders_coin_package_id_idx
  on public.store_orders (coin_package_id);

create index if not exists store_orders_plan_key_idx
  on public.store_orders (plan_key);

create index if not exists store_orders_recipient_id_idx
  on public.store_orders (recipient_id);

create index if not exists store_orders_store_item_id_idx
  on public.store_orders (store_item_id);
