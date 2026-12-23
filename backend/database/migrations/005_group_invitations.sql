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
