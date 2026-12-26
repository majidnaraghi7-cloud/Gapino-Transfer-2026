# Supabase migration history

Active project: `jibcjtvvzkixdcxzpzkm`  
Last read-only inventory: 2026-12-27  
Remote migration records observed: **26**

The following records were returned by the connected Supabase project's migration history. Versions and names are preserved exactly as reported by the remote project.

| Remote version | Applied migration name |
|---|---|
| `20261226140245` | `20261226160000_social_block_enforcement` |
| `20261226140407` | `20261226143000_social_api_primitives` |
| `20261226140703` | `20261226150000_group_membership_and_story_updates` |
| `20261226141157` | `20261226153000_linter_and_rpc_hardening` |
| `20261226141318` | `20261226160000_private_username_discovery` |
| `20261226141332` | `20261226163000_follow_request_api` |
| `20261226141930` | `20261226170000_social_notifications` |
| `20261226142730` | `20261226173000_media_upload_validation` |
| `20261226142746` | `20261226174000_media_extension_policy_fix` |
| `20261226154758` | `prevent_group_owner_id_privilege_escalation` |
| `20261226154947` | `revoke_excess_client_table_privileges` |
| `20261226155025` | `secure_postgres_public_default_privileges` |
| `20261226155131` | `revoke_client_execute_on_private_trigger_functions` |
| `20261226181042` | `add_gapino_owner_authorization` |
| `20261226190548` | `gold_plan_catalog_and_subscription_guards` |
| `20261226190603` | `gold_subscription_entitlement_helper` |
| `20261226190622` | `harden_owner_binding_and_gold_permissions` |
| `20261226193030` | `finalize_gold_founder_store_commerce_foundation` |
| `20261226193248` | `secure_coin_gifts_and_store_admin_rpcs` |
| `20261226193311` | `add_item_gifting_and_coin_package_admin` |
| `20261226193332` | `add_owner_store_management_dashboard_rpc` |
| `20261226193603` | `add_discount_redemption_ledger_and_order_snapshots` |
| `20261226193749` | `add_secure_checkout_order_creation_rpc` |
| `20261226194530` | `add_owner_adjustable_lifetime_gold_plan` |
| `20261226194827` | `secure_owner_gold_price_function_wrapper` |
| `20261226200558` | `add_missing_foreign_key_indexes` |

## Reproducibility status — not yet release-ready

This table is an inventory of remote migration metadata only. It is **not** a replayable migration set. The exact executable SQL bodies for all 26 remote records have not yet been verified and mirrored as repository migration files. The pre-existing base schema also needs an exact baseline.

Before rebuilding an environment or promoting production:

1. Obtain the exact SQL bodies from trusted repository history, deployment artifacts, or a controlled schema export.
2. Verify each body against the live schema and remote migration record; do not reconstruct SQL from names or summaries.
3. Create an ordered, reviewed baseline and migration set in a dedicated change.
4. Compare the reconstructed schema with live objects, policies, functions, grants, triggers, and extensions.
5. Prepare backup, restore, rollback, and clean-environment replay procedures.
6. Never replay these migrations against a populated environment without checking its migration history first.

No live migration was run or changed as part of this inventory. Do not expose service-role credentials or personal data in this repository.
