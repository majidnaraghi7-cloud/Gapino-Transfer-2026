-- Gapino Gold wallet foundation: separate purchased and bonus coin balances.
CREATE TABLE IF NOT EXISTS coin_wallets (
 user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 purchased_balance BIGINT NOT NULL DEFAULT 0 CHECK(purchased_balance >= 0),
 bonus_balance BIGINT NOT NULL DEFAULT 0 CHECK(bonus_balance >= 0),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE TABLE IF NOT EXISTS coin_transactions (
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 transaction_type VARCHAR(24) NOT NULL CHECK(transaction_type IN ('purchase','bonus','spend','refund','admin_adjustment')),
 purchased_delta BIGINT NOT NULL DEFAULT 0,
 bonus_delta BIGINT NOT NULL DEFAULT 0,
 reference_key VARCHAR(120) UNIQUE,
 description VARCHAR(240) NOT NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 CHECK(purchased_delta <> 0 OR bonus_delta <> 0)
);
CREATE INDEX IF NOT EXISTS coin_transactions_user_created_idx ON coin_transactions(user_id, created_at DESC);
INSERT INTO revenue_settings(setting_key,setting_value) VALUES
 ('coin_packages','[{"code":"coins_500","title":"۵۰۰ سکه","coins":500,"bonus":0,"price":0},{"code":"coins_1500","title":"۱۵۰۰ سکه","coins":1500,"bonus":100,"price":0},{"code":"coins_4000","title":"۴۰۰۰ سکه","coins":4000,"bonus":400,"price":0},{"code":"coins_10000","title":"۱۰۰۰۰ سکه","coins":10000,"bonus":1500,"price":0}]'::jsonb)
ON CONFLICT(setting_key) DO NOTHING;
