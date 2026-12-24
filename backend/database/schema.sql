CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE TABLE IF NOT EXISTS users (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), phone VARCHAR(20) UNIQUE NOT NULL,
 display_name VARCHAR(80), avatar_url TEXT, bio VARCHAR(300), is_admin BOOLEAN NOT NULL DEFAULT FALSE,
 is_blocked BOOLEAN NOT NULL DEFAULT FALSE, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS otp_codes (
 id BIGSERIAL PRIMARY KEY, phone VARCHAR(20) NOT NULL, code_hash TEXT NOT NULL,
 expires_at TIMESTAMPTZ NOT NULL, attempts SMALLINT NOT NULL DEFAULT 0, consumed_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS otp_phone_created_idx ON otp_codes(phone, created_at DESC);
CREATE TABLE IF NOT EXISTS rooms (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), title VARCHAR(100) NOT NULL,
 description VARCHAR(500), created_by UUID REFERENCES users(id), is_public BOOLEAN NOT NULL DEFAULT TRUE,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS conversations (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS conversation_members (
 conversation_id UUID REFERENCES conversations(id) ON DELETE CASCADE,
 user_id UUID REFERENCES users(id) ON DELETE CASCADE,
 joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), PRIMARY KEY(conversation_id,user_id)
);
CREATE TABLE IF NOT EXISTS messages (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), sender_id UUID NOT NULL REFERENCES users(id),
 conversation_id UUID REFERENCES conversations(id) ON DELETE CASCADE,
 room_id UUID REFERENCES rooms(id) ON DELETE CASCADE,
 body TEXT, attachment_url TEXT, client_message_id VARCHAR(100), created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 CHECK ((conversation_id IS NOT NULL) <> (room_id IS NOT NULL)),
 CHECK (COALESCE(length(body),0) > 0 OR attachment_url IS NOT NULL)
);
ALTER TABLE messages ADD COLUMN IF NOT EXISTS client_message_id VARCHAR(100);
CREATE UNIQUE INDEX IF NOT EXISTS messages_sender_client_id_idx ON messages(sender_id, client_message_id) WHERE client_message_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS messages_conversation_idx ON messages(conversation_id, created_at DESC);
CREATE INDEX IF NOT EXISTS messages_room_idx ON messages(room_id, created_at DESC);
ALTER TABLE messages ADD COLUMN IF NOT EXISTS reply_to UUID REFERENCES messages(id) ON DELETE SET NULL;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS edited_at TIMESTAMPTZ;
ALTER TABLE messages ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;
CREATE INDEX IF NOT EXISTS messages_reply_to_idx ON messages(reply_to) WHERE reply_to IS NOT NULL;
CREATE TABLE IF NOT EXISTS subscriptions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), user_id UUID NOT NULL REFERENCES users(id),
 plan VARCHAR(30) NOT NULL DEFAULT 'free', status VARCHAR(20) NOT NULL DEFAULT 'inactive',
 starts_at TIMESTAMPTZ, ends_at TIMESTAMPTZ, provider_reference TEXT, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS payment_orders (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), user_id UUID NOT NULL REFERENCES users(id),
 amount BIGINT NOT NULL CHECK(amount > 0), currency VARCHAR(8) NOT NULL DEFAULT 'IRR',
 status VARCHAR(20) NOT NULL DEFAULT 'pending', provider VARCHAR(30), provider_reference TEXT,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), paid_at TIMESTAMPTZ
);
CREATE TABLE IF NOT EXISTS reports (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(), reporter_id UUID NOT NULL REFERENCES users(id),
 target_user_id UUID REFERENCES users(id), message_id UUID REFERENCES messages(id),
 reason VARCHAR(500) NOT NULL, status VARCHAR(20) NOT NULL DEFAULT 'open', created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS user_blocks (
 blocker_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 blocked_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 PRIMARY KEY(blocker_id, blocked_id),
 CHECK(blocker_id <> blocked_id)
);
CREATE INDEX IF NOT EXISTS user_blocks_blocked_idx ON user_blocks(blocked_id, blocker_id);
CREATE INDEX IF NOT EXISTS reports_status_created_idx ON reports(status, created_at DESC);
CREATE INDEX IF NOT EXISTS reports_reporter_created_idx ON reports(reporter_id, created_at DESC);

-- Default public rooms are inserted only once on a fresh database.
INSERT INTO rooms(title, description) VALUES
 ('اتاق گپ روزانه', 'گفتگوی آزاد و آشنایی با اعضای گپینو'),
 ('کسب‌وکار و درآمد', 'ایده‌ها و تجربه‌های کسب درآمد'),
 ('علم و یادگیری', 'پرسش و گفتگو درباره دانش و یادگیری'),
 ('سرگرمی و معما', 'معماها، بازی‌ها و سرگرمی‌های فکری')
ON CONFLICT DO NOTHING;

-- Revenue modules: paid ads, service marketplace, and configurable plans.
CREATE TABLE IF NOT EXISTS revenue_settings (
 setting_key VARCHAR(80) PRIMARY KEY,
 setting_value JSONB NOT NULL,
 updated_by UUID REFERENCES users(id),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
INSERT INTO revenue_settings(setting_key, setting_value) VALUES
 ('ad_prices', '{"12":0,"24":0,"36":0}'::jsonb),
 ('gold_plans', '[{"code":"gold_monthly","title":"Gold ماهانه","days":30,"price":0},{"code":"gold_yearly","title":"Gold سالانه","days":365,"price":0}]'::jsonb)
ON CONFLICT(setting_key) DO NOTHING;

CREATE TABLE IF NOT EXISTS advertisements (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 owner_id UUID NOT NULL REFERENCES users(id),
 title VARCHAR(120) NOT NULL,
 description VARCHAR(1200) NOT NULL,
 image_url TEXT NOT NULL,
 duration_hours SMALLINT NOT NULL CHECK(duration_hours IN (12,24,36)),
 price BIGINT NOT NULL CHECK(price >= 0),
 status VARCHAR(24) NOT NULL DEFAULT 'pending_payment'
   CHECK(status IN ('pending_payment','pending_review','active','rejected','expired','paused')),
 starts_at TIMESTAMPTZ,
 expires_at TIMESTAMPTZ,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS advertisements_active_idx ON advertisements(status, expires_at DESC);
-- Stable per-owner request keys prevent duplicate ad creation after network timeouts.
ALTER TABLE advertisements ADD COLUMN IF NOT EXISTS idempotency_key VARCHAR(120);
CREATE UNIQUE INDEX IF NOT EXISTS advertisements_owner_idempotency_idx
 ON advertisements(owner_id,idempotency_key) WHERE idempotency_key IS NOT NULL;

CREATE TABLE IF NOT EXISTS service_listings (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 owner_id UUID NOT NULL REFERENCES users(id),
 title VARCHAR(120) NOT NULL,
 category VARCHAR(60) NOT NULL,
 description VARCHAR(1600) NOT NULL,
 contact TEXT NOT NULL,
 price_label VARCHAR(80),
 idempotency_key VARCHAR(120),
 status VARCHAR(24) NOT NULL DEFAULT 'pending_review'
   CHECK(status IN ('pending_review','active','rejected','paused')),
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS service_listings_public_idx ON service_listings(status, created_at DESC);
CREATE UNIQUE INDEX IF NOT EXISTS service_listings_owner_idempotency_idx
 ON service_listings(owner_id,idempotency_key) WHERE idempotency_key IS NOT NULL;

CREATE TABLE IF NOT EXISTS revenue_orders (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id UUID NOT NULL REFERENCES users(id),
 item_type VARCHAR(30) NOT NULL CHECK(item_type IN ('advertisement','gold','game_pack','service_feature')),
 item_id UUID,
 amount BIGINT NOT NULL CHECK(amount >= 0),
 currency VARCHAR(8) NOT NULL DEFAULT 'IRR',
 status VARCHAR(20) NOT NULL DEFAULT 'pending',
 provider VARCHAR(40),
 provider_reference TEXT,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 paid_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS revenue_orders_user_idx ON revenue_orders(user_id, created_at DESC);


-- Server-authoritative Gapino coin wallet. Balances are split by source.
CREATE TABLE IF NOT EXISTS coin_wallets (
 user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 purchased_balance BIGINT NOT NULL DEFAULT 0 CHECK(purchased_balance >= 0),
 bonus_balance BIGINT NOT NULL DEFAULT 0 CHECK(bonus_balance >= 0),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS coin_transactions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 transaction_type VARCHAR(24) NOT NULL CHECK(transaction_type IN ('purchase','bonus','spend','refund','admin_adjustment','game_reward')),
 purchased_delta BIGINT NOT NULL DEFAULT 0,
 bonus_delta BIGINT NOT NULL DEFAULT 0,
 reference_key VARCHAR(120) UNIQUE,
 description VARCHAR(240) NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 CHECK(purchased_delta <> 0 OR bonus_delta <> 0)
);
CREATE INDEX IF NOT EXISTS coin_transactions_user_created_idx ON coin_transactions(user_id, created_at DESC);
CREATE TABLE IF NOT EXISTS game_reward_claims (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 game VARCHAR(24) NOT NULL CHECK(game IN ('speed_race','mystery_case')),
 result_id UUID NOT NULL,
 idempotency_key UUID NOT NULL,
 payload_hash CHAR(64) NOT NULL,
 reward_amount BIGINT NOT NULL CHECK(reward_amount > 0),
 wallet_transaction_id UUID UNIQUE REFERENCES coin_transactions(id),
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 UNIQUE(user_id,game,result_id),
 UNIQUE(user_id,idempotency_key)
);
CREATE INDEX IF NOT EXISTS game_reward_claims_user_created_idx ON game_reward_claims(user_id,created_at DESC);
INSERT INTO revenue_settings(setting_key,setting_value) VALUES
 ('coin_packages','[{"code":"coins_500","title":"۵۰۰ سکه","coins":500,"bonus":0,"price":0},{"code":"coins_1500","title":"۱۵۰۰ سکه","coins":1500,"bonus":100,"price":0},{"code":"coins_4000","title":"۴۰۰۰ سکه","coins":4000,"bonus":400,"price":0},{"code":"coins_10000","title":"۱۰۰۰۰ سکه","coins":10000,"bonus":1500,"price":0}]'::jsonb)
ON CONFLICT(setting_key) DO NOTHING;

-- Private groups share the room message stream but require explicit membership.
CREATE TABLE IF NOT EXISTS room_members (
 room_id UUID NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 role VARCHAR(16) NOT NULL DEFAULT 'member' CHECK(role IN ('owner','admin','member')),
 joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 PRIMARY KEY(room_id,user_id)
);
CREATE INDEX IF NOT EXISTS room_members_user_idx ON room_members(user_id, joined_at DESC);

-- Explicit consent workflow for private group invitations.
CREATE TABLE IF NOT EXISTS group_invitations (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 room_id UUID NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
 inviter_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 invitee_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 status VARCHAR(16) NOT NULL DEFAULT 'pending'
   CHECK(status IN ('pending','accepted','declined','cancelled')),
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 responded_at TIMESTAMPTZ,
 CHECK(inviter_id <> invitee_id)
);
CREATE UNIQUE INDEX IF NOT EXISTS group_invitations_pending_unique
 ON group_invitations(room_id, invitee_id) WHERE status='pending';
CREATE INDEX IF NOT EXISTS group_invitations_inbox_idx
 ON group_invitations(invitee_id, created_at DESC) WHERE status='pending';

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

-- Per-user read receipts for private conversations and rooms.
CREATE TABLE IF NOT EXISTS message_reads (
 message_id UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 read_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 PRIMARY KEY(message_id,user_id)
);
CREATE INDEX IF NOT EXISTS message_reads_user_idx ON message_reads(user_id, read_at DESC);
