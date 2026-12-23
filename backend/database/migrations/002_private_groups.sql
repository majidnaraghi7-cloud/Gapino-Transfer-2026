-- Migration 002: private group membership
-- Safe to run on existing PostgreSQL installations; all statements are idempotent.
CREATE TABLE IF NOT EXISTS room_members (
 room_id UUID NOT NULL REFERENCES rooms(id) ON DELETE CASCADE,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 role VARCHAR(16) NOT NULL DEFAULT 'member' CHECK(role IN ('owner','admin','member')),
 joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 PRIMARY KEY(room_id,user_id)
);
CREATE INDEX IF NOT EXISTS room_members_user_idx ON room_members(user_id, joined_at DESC);
