-- Narrow defense-in-depth hardening for private advertisement audit tables.
-- Authenticated and anon roles retain no direct table privileges; server-side
-- owner/security-definer workflows continue to perform the authorized writes.
ALTER TABLE private.advertisement_moderation_audit ENABLE ROW LEVEL SECURITY;
ALTER TABLE private.advertisement_campaign_event_dedup ENABLE ROW LEVEL SECURITY;
