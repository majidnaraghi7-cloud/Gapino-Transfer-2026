# Supabase migration history

Active project: `jibcjtvvzkixdcxzpzkm`

The following migrations are recorded in the remote Supabase migration history:

| Remote version | Applied migration name | Purpose |
|---|---|---|
| `20261226140245` | `20261226160000_social_block_enforcement` | Personal block enforcement, story/follow visibility, private media policies and Realtime publication |
| `20261226140407` | `20261226143000_social_api_primitives` | Message idempotency, direct/group conversation RPCs, moderator role checks and moderation audit |
| `20261226140703` | `20261226150000_group_membership_and_story_updates` | Group conversation membership repair, story owner updates and follow cleanup on block |
| `20261226141157` | `20261226153000_linter_and_rpc_hardening` | Private SECURITY DEFINER helpers, invoker RPC wrappers and report policy consolidation |
| `20261226141318` | `20261226160000_private_username_discovery` | Opt-in username discovery returning minimal profile fields |
| `20261226141332` | `20261226163000_follow_request_api` | Minimal incoming follow-request listing |
| `20261226141930` | `20261226170000_social_notifications` | Follow-request and new-follower notification events |

## Important reproducibility warning

The remote migrations were applied through the connected Supabase project. Their SQL bodies have **not yet been mirrored as executable files in this repository**. The pre-existing base schema also predates remote migration tracking and is not captured as a complete Supabase baseline here.

Do not treat this directory as a replayable migration set yet. Before creating a fresh environment or promoting production, export/reconstruct the exact base schema and exact SQL bodies, compare them with the live project, then commit the reviewed migration files in version order. Never replay these changes against a populated environment without checking the remote migration history first.

The live project was inspected after the changes; current advisor checks returned no warnings. That inspection does not replace schema-diff review or end-to-end tests.
