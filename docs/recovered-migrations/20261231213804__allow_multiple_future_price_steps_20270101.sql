drop index if exists private.product_price_schedules_one_pending_idx;
create unique index if not exists product_price_schedules_product_effective_unique_idx
  on private.product_price_schedules(product_type, product_key, effective_at)
  where status in ('pending','applied');