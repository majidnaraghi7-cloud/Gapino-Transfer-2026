# Live migration source map

Snapshot: 2027-01-01. This table maps live migration ledger records to SQL files found in the checked Git branches. It is a source-location index only; it does not authorize replay or deployment.

| Live version | Ledger name | Branch | Source path | Source commit SHA |
|---|---|---|---|---|
| `20261227122419` | `direct_message_privacy_block_guard_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227122419_direct_message_privacy_block_guard.sql` `a9b87b52bd734617dd415212dd06ab94b0c5f379` |
| `20261227122430` | `enable_rls_gold_plan_price_history_20261227` | `chore/gapino-recovery-registry-2027-01-01` | `docs/recovered-migrations/20261227122430__202612270001_enable_rls_gold_plan_price_history__ledger_exact.sql` `a1a6f39b3cf32da5409ced155cb09877e4145679` |
| `20261227122735` | `moderation_report_review_rpc_audit_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227122735_moderation_report_review_rpc_audit.sql` `21bb60f3e0681fa66e8b4d38314cac0f29402d0c` |
| `20261227123053` | `move_moderation_definer_logic_to_private_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227123053_move_moderation_definer_logic_to_private.sql` `3f15baaee471faa5425d2f88218f470e43f6dede` |
| `20261227123142` | `media_cleanup_claims_and_reference_guards_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227123142_media_cleanup_claims_and_reference_guards.sql` `0e4668ec916920139a94a0dd81dbcd3e4f07fc48` |
| `20261227123159` | `owner_authorized_media_cleanup_gate_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227123159_owner_authorized_media_cleanup_gate.sql` `34fc0f9b78ecd81ac391c013514edb640ff7a512` |
| `20261227123357` | `account_deletion_request_queue_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227123357_account_deletion_request_queue.sql` `3e0019073d2f066632a3a35c4975466cfd17f32b` |
| `20261227123600` | `verified_payment_receipts_refunds_and_subscription_fulfillment_20261227` | `chore/gapino-recovery-registry-2027-01-01` | `docs/recovered-migrations/20261227123600__verified_payment_receipts_refunds_and_subscription_fulfillment_20261227__ledger_exact.sql` `f5e97274d2d6cd5cb56356345162a69f22542a0e` |
| `20261227123809` | `moderator_refund_request_queue_view_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227123809_moderator_refund_request_queue_view.sql` `5783194227c7fae9a054d70ac504b052ecb8807c` |
| `20261227123944` | `harden_media_claims_and_refund_recipient_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227123944_harden_media_claims_and_refund_recipient.sql` `f058dabda6b0a0e885f58ae8607c2e8b2df9686a` |
| `20261227124004` | `secure_support_ticket_and_reply_workflow_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227124004_secure_support_ticket_and_reply_workflow.sql` `1bfb71282d2f87a098405cde1798f6a4785e52c8` |
| `20261227124621` | `storage_upload_claim_lock_and_chat_upsert_20261227` | `unified-repair/2026-12` | `backend/database/migrations/20261227124621_storage_upload_claim_lock_and_chat_upsert.sql` `99301e8af3c9ed2892fe03dfbf998cb754fdba29` |
| `20261227144553` | `allow_self_accept_social_invitations_20261227` | `unified-repair/2026-12` | `supabase/migrations/20261227144553_allow_self_accept_social_invitations_20261227.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227144908` | `add_missing_private_fk_indexes_20261227` | `unified-repair/2026-12` | `supabase/migrations/20261227144908_add_missing_private_fk_indexes_20261227.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227144921` | `consolidate_social_invitation_rls_policies_20261227` | `unified-repair/2026-12` | `supabase/migrations/20261227144921_consolidate_social_invitation_rls_policies_20261227.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227145140` | `notify_group_channel_invites_20261227` | `unified-repair/2026-12` | `supabase/migrations/20261227145140_notify_group_channel_invites_20261227.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227150640` | `enable_authenticated_global_presence_20261227` | `unified-repair/2026-12` | `supabase/migrations/20261227160000_enable_authenticated_global_presence.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227180336` | `secure_checkout_order_idempotency_serialization` | `unified-repair/2026-12` | `supabase/migrations/20261227180336_secure_checkout_order_idempotency_serialization.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227180439` | `gapino_marketplace_advertising_foundation` | `unified-repair/2026-12` | `supabase/migrations/20261227180439_gapino_marketplace_advertising_foundation.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227180947` | `advertisement_checkout_fulfillment_and_admin` | `unified-repair/2026-12` | `supabase/migrations/20261227180947_advertisement_checkout_fulfillment_and_admin.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227181026` | `expose_owner_status_for_ad_management_ui` | `unified-repair/2026-12` | `supabase/migrations/20261227181026_expose_owner_status_for_ad_management_ui.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227181727` | `resume_pending_advertisement_campaign_checkout` | `unified-repair/2026-12` | `supabase/migrations/20261227181727_resume_pending_advertisement_campaign_checkout.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227181800` | `expose_current_paid_advertisement_campaigns` | `unified-repair/2026-12` | `supabase/migrations/20261227181800_expose_current_paid_advertisement_campaigns.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227182019` | `restrict_ad_campaign_checkout_rpc_to_service_role` | `unified-repair/2026-12` | `supabase/migrations/20261227182019_restrict_ad_campaign_checkout_rpc_to_service_role.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227182445` | `index_advertising_moderation_and_delivery_queries` | `unified-repair/2026-12` | `supabase/migrations/20261227182445_index_advertising_moderation_and_delivery_queries.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227182637` | `limit_paid_advertising_to_live_feed_placement` | `unified-repair/2026-12` | `supabase/migrations/20261227182637_limit_paid_advertising_to_live_feed_placement.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227182919` | `consolidate_advertising_select_policies` | `unified-repair/2026-12` | `supabase/migrations/20261227182919_consolidate_advertising_select_policies.sql` `790dd6bfcc3e71c7ea5f73324e00c7082e0d81bf` |
| `20261227190020` | `advertising_hour_packages_campaign_controls_analytics` | `unified-repair/2026-12` | `supabase/migrations/20261227190020_advertising_hour_packages_campaign_controls_analytics.sql` `277a5cb7620aff8b7bc422dc8b61df0be3782b3a` |
| `20261227190625` | `advertisement_metrics_foreign_key_indexes` | `unified-repair/2026-12` | `supabase/migrations/20261227190625_advertisement_metrics_foreign_key_indexes.sql` `dbe3ef3135017f26c68a211f37af4b4f01568068` |
| `20261227190918` | `advertisement_campaign_stop_schedule_guard` | `unified-repair/2026-12` | `supabase/migrations/20261227190918_advertisement_campaign_stop_schedule_guard.sql` `fd1833ed79be7dcf11e2947e1c527d5f019ac73f` |
| `20261227210441` | `add_fcm_push_outbox_worker_20261228` | `unified-repair/2026-12` | `supabase/migrations/20261228020000_add_fcm_push_outbox_worker.sql` `9079fae82a435fddb67ef799723024c1823bccbc` |

Mapped source files: 31 of 69 live records. The remaining 38 records are preserved as SQL snapshots under this directory, sourced from `supabase_migrations.schema_migrations.statements[1]`. One archived snapshot overlaps an existing source-backed migration; see README.
