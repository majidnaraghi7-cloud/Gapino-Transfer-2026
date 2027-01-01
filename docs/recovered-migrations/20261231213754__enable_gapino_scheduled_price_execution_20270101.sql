create extension if not exists pg_cron with schema pg_catalog;
select cron.schedule(
  'gapino-apply-due-product-prices',
  '* * * * *',
  'select private.apply_due_product_price_changes();'
);