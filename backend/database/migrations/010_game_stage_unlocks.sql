-- Server-authoritative unlock state for paid game stages.
CREATE TABLE IF NOT EXISTS game_stage_unlocks (
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  game_code VARCHAR(40) NOT NULL,
  stage_number SMALLINT NOT NULL CHECK(stage_number >= 1),
  coins_paid BIGINT NOT NULL DEFAULT 0 CHECK(coins_paid >= 0),
  unlocked_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  PRIMARY KEY(user_id, game_code, stage_number)
);
CREATE INDEX IF NOT EXISTS game_stage_unlocks_user_idx
  ON game_stage_unlocks(user_id, game_code, stage_number);
