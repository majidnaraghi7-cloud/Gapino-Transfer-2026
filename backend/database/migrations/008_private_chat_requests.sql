-- Private chat requests, daily free quota and auditable coin charging.
CREATE TABLE IF NOT EXISTS chat_requests (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 recipient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 status VARCHAR(16) NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','accepted','declined','cancelled')),
 conversation_id UUID REFERENCES conversations(id) ON DELETE SET NULL,
 coins_charged BIGINT NOT NULL DEFAULT 0 CHECK(coins_charged>=0),
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 responded_at TIMESTAMPTZ,
 CHECK(sender_id<>recipient_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS chat_requests_pending_pair_unique
 ON chat_requests(sender_id,recipient_id) WHERE status='pending';
CREATE INDEX IF NOT EXISTS chat_requests_inbox_idx
 ON chat_requests(recipient_id,created_at DESC);
CREATE INDEX IF NOT EXISTS chat_requests_sender_idx
 ON chat_requests(sender_id,created_at DESC);
INSERT INTO revenue_settings(setting_key,setting_value)
 VALUES('chat_request_coin_cost','0'::jsonb)
 ON CONFLICT(setting_key) DO NOTHING;
