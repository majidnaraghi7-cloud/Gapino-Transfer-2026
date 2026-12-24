-- Prevent duplicate service listings when a client retries after a network timeout.
ALTER TABLE service_listings
 ADD COLUMN IF NOT EXISTS idempotency_key VARCHAR(120);

CREATE UNIQUE INDEX IF NOT EXISTS service_listings_owner_idempotency_idx
 ON service_listings(owner_id,idempotency_key)
 WHERE idempotency_key IS NOT NULL;
