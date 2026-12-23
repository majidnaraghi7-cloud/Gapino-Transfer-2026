-- Gold group benefit eligibility.
-- A member is active when they have sent at least one group message in the rolling
-- 30-day window. The owner must have an active Gold subscription.
-- The 14-day grace period is persisted once eligibility is lost.
CREATE TABLE IF NOT EXISTS group_benefit_state (
  room_id UUID PRIMARY KEY REFERENCES rooms(id) ON DELETE CASCADE,
  last_qualified_at TIMESTAMPTZ,
  grace_until TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS group_benefit_state_grace_idx
  ON group_benefit_state(grace_until)
  WHERE grace_until IS NOT NULL;
