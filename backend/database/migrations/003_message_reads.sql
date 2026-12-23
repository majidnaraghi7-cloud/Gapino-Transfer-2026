-- Migration 003: persistent message read receipts
-- Safe to apply repeatedly on existing PostgreSQL installations.
CREATE TABLE IF NOT EXISTS message_reads (
 message_id UUID NOT NULL REFERENCES messages(id) ON DELETE CASCADE,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 read_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
 PRIMARY KEY(message_id,user_id)
);
CREATE INDEX IF NOT EXISTS message_reads_user_idx ON message_reads(user_id, read_at DESC);
