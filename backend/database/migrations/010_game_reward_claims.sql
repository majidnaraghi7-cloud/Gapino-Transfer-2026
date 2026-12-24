-- Reserve account-scoped, idempotent game reward claims.
-- Reward issuance remains disabled until gameplay evidence is independently verifiable.
ALTER TABLE coin_transactions
 DROP CONSTRAINT IF EXISTS coin_transactions_transaction_type_check;
ALTER TABLE coin_transactions
 ADD CONSTRAINT coin_transactions_transaction_type_check
 CHECK(transaction_type IN ('purchase','bonus','spend','refund','admin_adjustment','game_reward'));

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
CREATE INDEX IF NOT EXISTS game_reward_claims_user_created_idx
 ON game_reward_claims(user_id,created_at DESC);
