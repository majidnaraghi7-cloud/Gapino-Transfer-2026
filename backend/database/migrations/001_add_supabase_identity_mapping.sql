-- Gapino PHP API: staged Supabase identity mapping
-- Source migration only. Review and back up the deployed PHP database before applying.
-- This does not create Supabase Auth users or link any existing account.

ALTER TABLE users
    ADD COLUMN IF NOT EXISTS supabase_auth_user_id UUID;

CREATE UNIQUE INDEX IF NOT EXISTS users_supabase_auth_user_id_uidx
    ON users (supabase_auth_user_id)
    WHERE supabase_auth_user_id IS NOT NULL;

COMMENT ON COLUMN users.supabase_auth_user_id IS
    'Verified Supabase Auth user UUID. Set only by trusted server-side account-linking logic after successful identity verification; never accept from client input.';
