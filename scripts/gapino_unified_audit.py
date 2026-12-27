#!/usr/bin/env python3
"""Read-only static audit of Gapino's seven release workstreams."""
from __future__ import annotations
import argparse
import json
import re
from dataclasses import asdict, dataclass
from datetime import datetime, timezone
from pathlib import Path

@dataclass
class Finding:
    key: str
    track: str
    status: str
    severity: str
    summary: str
    evidence: list[str]
    next_action: str

def read(root: Path, name: str) -> str:
    try:
        return (root / name).read_text(encoding="utf-8")
    except (OSError, UnicodeError):
        return ""

def files(root: Path, directory: str, suffixes: tuple[str, ...]) -> list[Path]:
    base = root / directory
    return sorted(p for p in base.rglob("*") if p.is_file() and p.suffix.lower() in suffixes) if base.exists() else []

def has(text: str, *terms: str) -> bool:
    low = text.lower()
    return any(term.lower() in low for term in terms)

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", default=".")
    parser.add_argument("--output", default="artifacts/gapino-unified-audit")
    args = parser.parse_args()
    root = Path(args.root).resolve()
    output = (root / args.output).resolve()

    manifest = read(root, "pubspec.yaml")
    bootstrap = read(root, "lib/services/supabase_bootstrap.dart")
    auth = read(root, "lib/services/supabase_auth_service.dart")
    account = read(root, "lib/services/supabase_account_service.dart")
    wallet = read(root, "lib/services/supabase_wallet_service.dart")
    messaging = read(root, "lib/services/supabase_messaging_service.dart")
    main_dart = read(root, "lib/main.dart")
    sql_files = files(root, "supabase", (".sql",))
    migrations = files(root, "supabase/migrations", (".sql",))
    workflow_text = "\n".join(read(root, p.relative_to(root).as_posix())
                              for p in files(root, ".github/workflows", (".yml", ".yaml")))

    results: list[Finding] = []
    def add(key: str, track: str, status: str, severity: str, summary: str,
            evidence: list[str], action: str) -> None:
        results.append(Finding(key, track, status, severity, summary, evidence, action))

    owner_files = [p for p in sql_files if "owner" in p.name.lower()]
    owner_sql = "\n".join(read(root, p.relative_to(root).as_posix()) for p in owner_files)
    owner_guard_markers = {
        "insert_guard": bool(re.search(r"before\s+insert", owner_sql, re.I)),
        "update_guard": bool(re.search(r"before\s+update", owner_sql, re.I)),
        "delete_guard": bool(re.search(r"before\s+delete", owner_sql, re.I)),
        "truncate_privilege_review": bool(re.search(r"revoke[^;]*truncate|truncate[^;]*revoke", owner_sql, re.I | re.S)),
        "auth_uid_binding": "auth.uid()" in owner_sql.lower(),
        "owner_check_helper": "is_gapino_owner" in owner_sql.lower(),
        "audit_path": bool(re.search(r"owner.*audit|audit.*owner", owner_sql, re.I | re.S)),
    }
    owner_guards = bool(owner_files) and all(owner_guard_markers.values())
    add("founder-owner-lifecycle", "identity", "REVIEW" if owner_guards else "BLOCKED", "P0",
        "A partial immutable-field trigger is not complete owner lifecycle protection; INSERT/UPDATE/DELETE, TRUNCATE privileges, Auth binding, owner checks and audit evidence are all required.",
        ([p.relative_to(root).as_posix() for p in owner_files] or ["No owner SQL found"]) +
         [f"{name}: {present}" for name, present in owner_guard_markers.items()],
        "Reconcile canonical row constraints, every mutation path, auth.uid()-derived binding, privileged routines, operator recovery and audit against complete authoritative migrations. Static markers are not proof of deployed security.")

    secure_dep = bool(re.search(r"^\s*flutter_secure_storage\s*:", manifest, re.M))
    secure_adapter = ("FlutterAuthClientOptions" in bootstrap and "localStorage" in bootstrap)
    lockfile = (root / "pubspec.lock").is_file()
    dart_sources = "\n".join(read(root, p.relative_to(root).as_posix())
                              for p in files(root, "lib", (".dart",)))
    migration_markers = {
        "legacy_read": "readLegacySession" in dart_sources,
        "secure_write": "writeSecureSession" in dart_sources,
        "readback_verify": "verifySecureSession" in dart_sources,
        "legacy_remove_after_verify": "removeLegacySessionAfterVerification" in dart_sources,
        "resume_state": "sessionMigrationPhase" in dart_sources,
    }
    migration_complete = all(migration_markers.values())
    android_platform = (root / "android").is_dir()
    secure_ready = (secure_dep and secure_adapter and lockfile and
                    migration_complete and android_platform)
    add("secure-session-and-lockfile", "authentication",
        "REVIEW" if secure_ready else "BLOCKED", "P0",
        "Secure session persistence requires a pinned dependency, custom adapter, interruption-safe legacy migration and Android platform evidence.",
        [f"Secure-storage dependency: {secure_dep}",
         f"Custom Supabase storage adapter: {secure_adapter}",
         f"pubspec.lock present: {lockfile}",
         f"Migration markers: {migration_markers}",
         f"Android platform directory present: {android_platform}"],
        "Recover exact dependency/platform baseline; implement and review a version-specific read-verify-activate-delete migration before authorizing migration tests. Static markers are not proof of safe session restoration.")
    add("phone-otp-provider", "authentication", "REVIEW" if "verifyOTP" in auth and "signInWithOtp" in auth else "BLOCKED", "P1",
        "OTP source methods are not proof that a real provider, rate limits and recovery are configured.",
        ["OTP methods present in source" if "verifyOTP" in auth else "OTP methods not found"],
        "Verify SMS provider, abuse limits, single-use verification, recovery and session revocation with isolated accounts.")

    add("authoritative-supabase-migrations", "database-security", "REVIEW" if migrations else "BLOCKED", "P0",
        "Migration files exist, but static presence cannot prove they are complete, ordered, or reconciled with the live project.",
        [f"Supabase SQL files: {len(sql_files)}", f"supabase/migrations SQL files: {len(migrations)}",
         "Static audit never promotes migration presence to PASS"],
        "Reconcile the complete live migration history; never treat the legacy PHP schema as the Supabase schema.")
    client_reporter = bool(re.search(r"""['"]reporter_id['"]\s*:\s*ownerId""", account))
    add("server-derived-report-identity", "moderation-privacy", "BLOCKED" if client_reporter else "REVIEW", "P0",
        "Report submission must not trust a client-supplied reporter UUID.",
        ["Client payload includes reporter_id from ownerId" if client_reporter else "Pattern not detected; server policy still needs review"],
        "Derive reporter identity from auth.uid() in trusted SQL/RPC and verify spoofed IDs are rejected.")
    moderation_sql = "\n".join(read(root, p.relative_to(root).as_posix()) for p in sql_files
                              if "supabase" in p.parts)
    moderation_roles = bool(re.search(r"moderator|moderation_role|staff_role|admin_role", moderation_sql, re.I))
    moderation_rpc = bool(re.search(r"create\s+(or\s+replace\s+)?function[^;]*(moderation|report)", moderation_sql, re.I | re.S))
    moderation_audit = bool(re.search(r"(moderation|report).*audit|audit.*(moderation|report)", moderation_sql, re.I | re.S))
    client_role_claims = bool(re.search(r"""['"](?:is_admin|is_moderator|role)['"]\s*:""", account + main_dart, re.I))
    add("moderation-roles-and-case-audit", "moderation-privacy",
        "REVIEW" if moderation_roles and moderation_rpc and moderation_audit and not client_role_claims else "BLOCKED",
        "P0",
        "Staff capabilities, trusted case transitions and append-only audit evidence must be server-managed; client role flags are not authorization.",
        [f"Role schema markers: {moderation_roles}",
         f"Moderation/report RPC markers: {moderation_rpc}",
         f"Case audit markers: {moderation_audit}",
         f"Client role-claim patterns: {client_role_claims}"],
        "Reconcile the real role model, RLS/grants, report schema, case workflow and audit trail against the complete deployed migration history. Static markers can only trigger REVIEW, never prove live enforcement.")
    notification_method = re.search(
        r"Future<List<Map<String, dynamic>>>\s+notifications\s*\([^)]*\)(.*?)(?=Future<|\n\s*})",
        account, re.S)
    notification_body = notification_method.group(1) if notification_method else ""
    notification_ui = main_dart[main_dart.find("class NotificationsPage"):main_dart.find("class SettingsPage")]
    notification_owner_filter = bool(re.search(r"""\.eq\s*\(\s*['"]user_id['"]\s*,\s*ownerId\s*\)""", notification_body))
    notification_select_allowlist = bool(re.search(r"\.select\s*\(", notification_body))
    notification_page_auth_listener = bool(re.search(r"onAuthStateChange|authStateChanges|AuthChangeEvent", notification_ui))
    notification_settings_global = "gapino_notifications" in main_dart and "SharedPreferences" in main_dart
    add("notification-account-read-boundary", "notifications-privacy",
        "REVIEW" if notification_owner_filter and notification_select_allowlist and notification_page_auth_listener else "BLOCKED",
        "P0",
        "Notification reads need recipient filtering and account-bound UI invalidation; a service post-await check alone does not clear an already loaded page after a later account switch.",
        [f"Recipient filter in service query: {notification_owner_filter}",
         f"Explicit selected columns: {notification_select_allowlist}",
         f"Notifications page Auth listener: {notification_page_auth_listener}"],
        "Keep the server query recipient-scoped and invalidate/clear notification UI state immediately on sign-out or Auth UUID change. Reconcile deployed RLS and grants before claiming isolation.")
    add("notification-preferences-and-push-lifecycle", "notifications-privacy",
        "BLOCKED" if notification_settings_global else "REVIEW", "P1",
        "Device-wide local notification switches are not an account-scoped server preference or proof of push opt-out; push-token ownership and revocation require server evidence.",
        [f"Device-wide SharedPreferences notification toggle markers: {notification_settings_global}",
         "Repository source does not establish a complete push-token bind/revoke lifecycle."],
        "Separate local presentation settings from server-side category consent; define per-account preference storage and bind/revoke each device token on logout, account switch and opt-out.")

    add("live-rls-grants-functions", "database-security", "BLOCKED", "P0",
        "Static source review cannot prove live RLS, grants, view security or function execution privileges.",
        ["No live Supabase query is performed by this scanner"],
        "Reconcile every exposed table, view, RPC and Storage policy with authoritative migrations; use isolated verification after explicit authorization.")

    outbox_markers = has(messaging + main_dart, "outbox", "pendingmessage", "retryqueue", "retry_queue")
    encrypted_store_markers = has(manifest + messaging + main_dart,
                                  "sqlcipher", "encryptedsharedpreferences",
                                  "isar", "drift", "sqflite_sqlcipher")
    outbox_persistence_markers = has(messaging + main_dart,
                                     "insertpendingmessage", "loadpendingmessages",
                                     "retry_pending_messages", "flushoutbox")
    outbox_evidenced = outbox_markers and encrypted_store_markers and outbox_persistence_markers
    add("durable-offline-message-outbox", "messaging",
        "REVIEW" if outbox_evidenced else "BLOCKED", "P1",
        "Offline outbox requires concrete encrypted persistence and queue operations; comments or a retry label alone are insufficient.",
        [f"Outbox markers: {outbox_markers}",
         f"Encrypted persistence markers: {encrypted_store_markers}",
         f"Queue persistence/worker markers: {outbox_persistence_markers}"],
        "Implement an encrypted account-scoped outbox, stable client message IDs, bounded backoff and server-enforced same-payload replay; verify process-death and account-switch behavior.")
    direct_start = messaging.find("Future<String> createDirectConversation")
    direct_end = messaging.find("Future<List<Map<String, dynamic>>> loadMessages", direct_start)
    direct_body = messaging[direct_start:direct_end] if direct_start >= 0 and direct_end > direct_start else ""
    direct_rpc = bool(re.search(r"\.rpc\s*\(", direct_body))
    add("atomic-direct-conversation", "messaging",
        "REVIEW" if direct_rpc else "BLOCKED", "P1",
        "Conversation and membership creation require one trusted server transaction.",
        [f"Authenticated RPC call in direct-conversation method: {direct_rpc}"],
        "Use an authenticated RPC to validate both participants and blocks, then create the conversation and memberships atomically; reconcile signature and grants with authoritative migrations.")

    image_method_start = messaging.find("Future<Map<String, dynamic>> sendImageMessage")
    image_method_end = messaging.find("Future<Map<String, dynamic>> sendTextMessage", image_method_start)
    image_method_body = messaging[image_method_start:image_method_end] if image_method_start >= 0 and image_method_end > image_method_start else ""
    image_page_start = main_dart.find("Future<void> _sendImage()")
    image_page_end = main_dart.find("Future<void> _send()", image_page_start)
    image_page_body = main_dart[image_page_start:image_page_end] if image_page_start >= 0 and image_page_end > image_page_start else ""
    upload_index = image_page_body.find("uploadChatImage")
    pre_upload_body = image_page_body[:upload_index] if upload_index >= 0 else ""
    image_key_before_upload = bool(re.search(r"clientMessageId|operationId|operation_id", pre_upload_body, re.I))
    image_key_caller_retained = bool(re.search(r"clientMessageId|operationId|operation_id", image_method_body, re.I)) and image_key_before_upload
    image_key_service_generated = "createClientMessageId" in image_method_body or "Random.secure" in image_method_body
    add("image-message-stable-operation-identity", "messaging",
        "REVIEW" if image_key_caller_retained and not image_key_service_generated else "BLOCKED", "P1",
        "Image upload and message insertion must share one caller-retained operation identity created before upload; generating a new key only inside the insert service cannot reconcile ambiguous uploads.",
        [f"Caller creates/passes operation identity before upload: {image_key_before_upload}",
         f"Caller-retained identity reaches image service: {image_key_caller_retained}",
         f"Image service generates its own key: {image_key_service_generated}"],
        "Persist one owner-scoped operation UUID before upload, derive a deterministic object path from it, pass the same key through upload and message commit, and reconcile ambiguous outcomes before cleanup.")

    text_method_start = messaging.find("Future<Map<String, dynamic>> sendTextMessage")
    text_method_body = messaging[text_method_start:] if text_method_start >= 0 else ""
    text_preflight = ".maybeSingle()" in text_method_body and "client_message_id" in text_method_body
    migration_text = "\\n".join(read(root, p.relative_to(root).as_posix()) for p in migrations)
    text_unique_evidence = bool(re.search(r"unique\\s*\\([^)]*client_message_id|client_message_id[^;]*unique", migration_text, re.I | re.S))
    add("message-server-idempotency-constraint", "messaging",
        "REVIEW" if text_unique_evidence else "BLOCKED", "P0",
        "A client preflight lookup is race-prone; reliable replay requires an authoritative unique constraint and atomic server-side payload-bound behavior.",
        [f"Client best-effort preflight lookup: {text_preflight}",
         f"Unique client_message_id migration marker: {text_unique_evidence}",
         f"Authoritative migration files present: {bool(migrations)}"],
        "Reconcile the complete deployed migration history, then implement actor+conversation+key+payload-hash uniqueness and atomic insert-or-return-existing behavior; test concurrent duplicate and changed-payload requests only after authorization.")

    wallet_migration_text = "\n".join(read(root, p.relative_to(root).as_posix()) for p in migrations)
    wallet_pending_durable = has("\n".join(read(root, p.relative_to(root).as_posix())
                                             for p in files(root, "lib", (".dart",))),
                                  "EncryptedWalletOutbox", "WalletPendingOperationStore",
                                  "walletPendingOperationStore", "persistWalletRequest")
    wallet_server_idempotency = bool(re.search(
        r"(unique\s*\([^)]*request_id|request_id[^;]*unique|unique[^;]*request_id)",
        wallet_migration_text, re.I | re.S))
    wallet_client_key = ("_resolveRequestId(requestId)" in wallet and
                         "requestId: requestId" in main_dart and
                         "_pendingPurchaseRequestIds" in main_dart)
    add("wallet-operation-idempotency", "wallet-commerce",
        "REVIEW" if wallet_client_key and wallet_pending_durable and wallet_server_idempotency else "BLOCKED", "P0",
        "Retry safety requires a durable owner-scoped client intent and authoritative server uniqueness/payload binding; an in-memory UI key is insufficient.",
        [f"Caller-supplied request ID forwarded by service/UI: {wallet_client_key}",
         f"Durable wallet pending-operation store marker: {wallet_pending_durable}",
         f"Authoritative migration request-ID uniqueness marker: {wallet_server_idempotency}"],
        "Persist owner-scoped immutable operation intents until resolution; add server actor/operation/request/payload idempotency and atomic ledger replay only after reconciling the authoritative migration history.")

    payment_sources = (files(root, "supabase/functions", (".ts",)) +
                       files(root, "backend", (".php", ".ts", ".js")))
    payment_source_text = "\n".join(read(root, p.relative_to(root).as_posix()) for p in payment_sources)
    payment_source_paths = [p.relative_to(root).as_posix() for p in payment_sources
                            if any(word in p.as_posix().lower() for word in ("payment", "receipt", "billing", "purchase", "webhook"))]
    payment_schema_markers = {
        "payment_orders": bool(re.search(r"create\s+table[^;]*payment_orders", wallet_migration_text, re.I | re.S)),
        "provider_transaction_unique": bool(re.search(r"provider_transaction_id[^;]*unique|unique[^;]*provider_transaction_id", wallet_migration_text, re.I | re.S)),
        "refund_events": bool(re.search(r"create\s+table[^;]*(refund|chargeback)", wallet_migration_text, re.I | re.S)),
    }
    payment_source_lower = payment_source_text.lower()
    provider_api_verification = any(term in payment_source_lower for term in
                                    ("verifypurchase", "verify_purchase", "purchasetoken", "verifyreceipt"))
    signed_event_verification = (("webhook" in payment_source_lower and
                                  ("signature" in payment_source_lower or "signedpayload" in payment_source_lower)) or
                                 "signedpayload" in payment_source_lower)
    provider_verification = provider_api_verification and signed_event_verification
    payment_backend_ready = bool(payment_source_paths) and provider_verification and all(payment_schema_markers.values())
    add("trusted-payment-receipts", "wallet-commerce",
        "REVIEW" if payment_backend_ready else "BLOCKED", "P0",
        "Real-money credit requires provider-side receipt verification, unique provider transaction binding and auditable refund events; catalog prices and client callbacks are not proof of payment.",
        [f"Payment/receipt/billing server function paths: {payment_source_paths or ['none found']}",
         f"Provider verification/signature markers: {provider_verification}",
         f"Payment schema markers: {payment_schema_markers}",
         f"Coin package catalog reader exists: {'activeCoinPackages' in wallet}",
         f"Subscription is read-only in current client service: {'myGoldSubscription' in wallet and 'grantSubscription' not in wallet}"],
        "Keep real-money checkout and automatic grants disabled until trusted provider verification, unique transaction constraints, atomic wallet credit, subscription lifecycle, refunds and reconciliation are implemented and reviewed.")

    ledger_reconciliation_markers = {
        "append_only_or_compensating_entries": has(wallet_migration_text, "append only", "compensating transaction", "wallet_ledger"),
        "refund_reversal_rpc": has(wallet_migration_text, "refund_payment", "reverse_payment", "chargeback"),
        "reconciliation_job": has(payment_source_text, "reconcilePayments", "reconcile_payments", "payment_reconciliation"),
    }
    add("wallet-ledger-refunds-and-reconciliation", "wallet-commerce",
        "REVIEW" if all(ledger_reconciliation_markers.values()) else "BLOCKED", "P0",
        "Financial integrity requires append-only ledger corrections, verified refunds/chargebacks and repeatable provider-to-ledger reconciliation.",
        [f"Financial controls: {ledger_reconciliation_markers}"],
        "Define immutable compensating entries, verified refund events, bounded reconciliation jobs, mismatch alerts and dual-approved manual adjustments. No balance or history correction may be performed directly from the client.")

    payment_dart_text = "\n".join(read(root, p.relative_to(root).as_posix())
                                    for p in files(root, "lib", (".dart",)))
    payment_catalog_ui = "activeCoinPackages()" in main_dart
    payment_order_creation = has(payment_dart_text, "createPaymentOrder", "create_payment_order")
    payment_checkout_handoff = has(payment_dart_text, "launchBillingFlow", "launchPurchase", "startCheckout", "openCheckout")
    payment_receipt_handoff = has(payment_dart_text, "purchaseToken", "purchase_token", "serverVerification", "verifyPurchase")
    payment_status_recovery = has(payment_dart_text, "paymentOrderStatus", "getPaymentOrder", "payment_order_status")
    payment_restore_flow = has(payment_dart_text, "restorePurchases", "restore_purchases", "queryPastPurchases")
    payment_durable_order = has(payment_dart_text, "PaymentPendingOperationStore", "persistPaymentOrder", "paymentOrderOutbox")
    payment_client_ready = all((payment_catalog_ui, payment_order_creation, payment_checkout_handoff,
                                payment_receipt_handoff, payment_status_recovery,
                                payment_restore_flow, payment_durable_order))
    add("payment-client-checkout-and-restore", "wallet-commerce",
        "REVIEW" if payment_client_ready else "BLOCKED", "P0",
        "A package catalog and subscription status reader are not a purchase flow; checkout, trusted verification handoff, recovery and restore must be evidenced before real-money UX is enabled.",
        [f"Coin package catalog integrated in UI: {payment_catalog_ui}",
         f"Authenticated payment order creation marker: {payment_order_creation}",
         f"Approved checkout handoff marker: {payment_checkout_handoff}",
         f"Receipt/token server handoff marker: {payment_receipt_handoff}",
         f"Server order status recovery marker: {payment_status_recovery}",
         f"Restore/recovery marker: {payment_restore_flow}",
         f"Durable payment order persistence marker: {payment_durable_order}"],
        "Select and document the permitted provider per distribution channel first; then implement server-created orders, provider checkout, trusted verification, durable recovery and supported restore without granting value from client callbacks.")

    dart_sources = files(root, "lib", (".dart",))
    dart_source_text = "\n".join(read(root, p.relative_to(root).as_posix()) for p in dart_sources)
    inventory_service_paths = [p.relative_to(root).as_posix() for p in dart_sources
                               if "inventory" in p.name.lower() or "entitlement" in p.name.lower()]
    inventory_read_api = has(dart_source_text, "listMyInventory", "myInventory", "loadMyEntitlements")
    inventory_ui_integration = has(main_dart, "InventoryPage", "MyInventoryPage", "currentInventory")
    inventory_schema = bool(re.search(
        r"create\s+table[^;]*(user_inventory|inventory_items|user_entitlements|store_entitlements)",
        wallet_migration_text, re.I | re.S))
    purchase_result_checked = bool(re.search(
        r"(final|var)\s+\w+\s*=\s*await\s+SupabaseWalletService\.instance\.purchaseStoreItem",
        main_dart))
    add("store-ownership-and-inventory", "wallet-commerce",
        "REVIEW" if inventory_service_paths and inventory_read_api and inventory_ui_integration and inventory_schema else "BLOCKED",
        "P0",
        "Catalog visibility and a successful RPC response do not prove durable user ownership; inventory reads and grants need account-scoped server authorization and authoritative schema.",
        [f"Inventory/entitlement service paths: {inventory_service_paths or ['none found']}",
         f"Owner inventory read API markers: {inventory_read_api}",
         f"Inventory UI integration markers: {inventory_ui_integration}",
         f"Inventory/entitlement migration marker: {inventory_schema}",
         f"Purchase response captured for validation: {purchase_result_checked}"],
        "Implement an owner-scoped inventory read and atomic server-side purchase+grant transaction only after reconciling deployed migrations, SKU semantics, RLS, unique grant constraints and RPC response contract. Make the UI distinguish owned, pending, failed, consumed, expired and revoked states.")

    all_dart_text = "\n".join(read(root, p.relative_to(root).as_posix())
                              for p in files(root, "lib", (".dart",)))
    reward_claim_ui = "claimReward(" in all_dart_text and "claimReward(" in main_dart
    reward_rpc_sql = bool(re.search(
        r"create\s+or\s+replace\s+function\s+[^;]*claim_reward",
        wallet_migration_text, re.I | re.S))
    reward_claim_schema = bool(re.search(
        r"create\s+table[^;]*(reward_claims|user_reward_claims)",
        wallet_migration_text, re.I | re.S))
    reward_claim_unique = bool(re.search(
        r"unique[^;]*(user_id|claimant_id)[^;]*(reward_key|campaign_id)|(reward_key|campaign_id)[^;]*unique",
        wallet_migration_text, re.I | re.S))
    reward_request_persisted = has(all_dart_text, "EncryptedWalletOutbox",
                                   "WalletPendingOperationStore", "persistWalletRequest")
    add("reward-claim-security", "wallet-commerce",
        "REVIEW" if reward_claim_ui and reward_rpc_sql and reward_claim_schema and reward_claim_unique and reward_request_persisted else "BLOCKED",
        "P0",
        "Reward issuance must be server-eligible, unique per campaign/account and idempotent; a client method alone cannot prove a claim or credit is safe.",
        [f"Reward claim UI/caller integration: {reward_claim_ui}",
         f"Authoritative claim_reward SQL function: {reward_rpc_sql}",
         f"Reward claim schema marker: {reward_claim_schema}",
         f"Per-account/campaign uniqueness marker: {reward_claim_unique}",
         f"Durable pending request storage: {reward_request_persisted}"],
        "Implement server-derived eligibility, atomic claim+ledger grant, per-campaign uniqueness, durable retry keys, rate limits and audit only after migration reconciliation.")

    transfer_ui = "transferCoins(" in all_dart_text and "transferCoins(" in main_dart
    transfer_rpc_sql = bool(re.search(
        r"create\s+or\s+replace\s+function\s+[^;]*transfer_wallet_coins",
        wallet_migration_text, re.I | re.S))
    transfer_schema = bool(re.search(
        r"create\s+table[^;]*(wallet_transfers|coin_transfers)",
        wallet_migration_text, re.I | re.S))
    transfer_atomicity = (has(wallet_migration_text, "transfer_wallet_coins") and
                          has(wallet_migration_text, "for update", "advisory_xact_lock") and
                          has(wallet_migration_text, "gold_transactions", "wallet_ledger"))
    transfer_request_unique = bool(re.search(
        r"(unique\s*\([^)]*request_id|request_id[^;]*unique|unique[^;]*request_id)",
        wallet_migration_text, re.I | re.S))
    transfer_request_persisted = reward_request_persisted
    add("gold-transfer-security", "wallet-commerce",
        "REVIEW" if transfer_ui and transfer_rpc_sql and transfer_schema and transfer_atomicity and transfer_request_unique and transfer_request_persisted else "BLOCKED",
        "P0",
        "Gold transfer requires an authenticated sender, atomic debit+credit, replay protection, recipient policy and immutable paired ledger entries.",
        [f"Transfer UI/caller integration: {transfer_ui}",
         f"Authoritative transfer RPC: {transfer_rpc_sql}",
         f"Transfer record schema: {transfer_schema}",
         f"Atomicity/locking/ledger markers: {transfer_atomicity}",
         f"Unique request key marker: {transfer_request_unique}",
         f"Durable pending request storage: {transfer_request_persisted}"],
        "Implement authenticated recipient validation, atomic paired ledger entries, request-key payload binding, server-side velocity limits, privacy-safe errors and reconciliation before enabling transfers.")

    cleanup_files = [p for p in sql_files if "media_cleanup" in p.name.lower()]
    add("media-reference-cleanup", "media-profile", "REVIEW" if cleanup_files else "BLOCKED", "P1",
        "Orphan cleanup design must be reconciled with all references and Storage policies before activation.",
        [p.relative_to(root).as_posix() for p in cleanup_files] or ["No cleanup SQL proposal found"],
        "Verify all bucket mappings, visibility helpers, object age and durable tombstones; retain dry-run and per-bucket deletion gates.")
    my_profile_start = account.find("Future<Map<String, dynamic>> myProfile")
    my_profile_end = account.find("Future<void> updateMyProfile", my_profile_start)
    my_profile_body = account[my_profile_start:my_profile_end] if my_profile_start >= 0 and my_profile_end > my_profile_start else ""
    update_start = account.find("Future<void> updateMyProfile")
    update_end = account.find("Future<String> updateAvatar", update_start)
    update_body = account[update_start:update_end] if update_start >= 0 and update_end > update_start else ""
    username_start = messaging.find("Future<Map<String, dynamic>> findPublicProfileByUsername")
    username_end = messaging.find("Future<String> createDirectConversation", username_start)
    username_body = messaging[username_start:username_end] if username_start >= 0 and username_end > username_start else ""
    direct_start_privacy = messaging.find("Future<String> createDirectConversation")
    direct_end_privacy = messaging.find("Future<List<Map<String, dynamic>>> loadMessages", direct_start_privacy)
    direct_body_privacy = messaging[direct_start_privacy:direct_end_privacy] if direct_start_privacy >= 0 and direct_end_privacy > direct_start_privacy else ""
    profile_owner_read = bool(re.search(r"""\.eq\s*\(\s*['"]id['"]\s*,\s*ownerId\s*\)""", my_profile_body))
    profile_owner_update = bool(re.search(r"""\.eq\s*\(\s*['"]id['"]\s*,\s*ownerId\s*\)""", update_body))
    username_visibility_filter = all(x in username_body for x in ["visibility", "public", "discoverable_by_username", "true"])
    block_both_directions = "blocker_id.eq.$creatorId" in direct_body_privacy and "blocked_id.eq.$creatorId" in direct_body_privacy
    direct_server_transaction = bool(re.search(r"\.rpc\s*\(", direct_body_privacy))
    profile_gate = profile_owner_read and profile_owner_update and username_visibility_filter and block_both_directions and direct_server_transaction
    add("profile-privacy-and-blocks", "media-profile",
        "REVIEW" if profile_gate else "BLOCKED", "P0",
        "Client profile filters and a two-direction block lookup are useful, but privacy and block rules must be enforced atomically by the server for every access path.",
        [f"Own-profile read scoped to owner UUID: {profile_owner_read}",
         f"Profile update scoped to owner UUID: {profile_owner_update}",
         f"Username lookup requires public and discoverable flags: {username_visibility_filter}",
         f"Block lookup checks both directions: {block_both_directions}",
         f"Direct conversation uses transactional server RPC: {direct_server_transaction}"],
        "Reconcile deployed profile and block RLS, public-field projections, Storage/Realtime policies and all messaging grants. Replace the client check-then-create sequence with an authenticated transaction that rechecks both participants and block state.")

    group_service_exists = (root / "lib/services/supabase_group_service.dart").is_file()
    channel_service_exists = (root / "lib/services/supabase_channel_service.dart").is_file()
    group_client_markers = has(messaging + account + main_dart,
                               "group_members", "create_group", "join_group", "approve_group_member")
    channel_client_markers = has(messaging + account + main_dart,
                                 "channel_members", "channel_posts", "publish_channel_post")
    group_channel_sql = "\n".join(read(root, p.relative_to(root).as_posix())
                                    for p in sql_files
                                    if any(word in p.name.lower() for word in ("group", "channel", "membership")))
    group_rls_markers = has(group_channel_sql, "enable row level security", "create policy", "auth.uid()")
    group_rpc_markers = bool(re.search(r"create\s+(or\s+replace\s+)?function[^;]*(group|channel|membership|invitation)", group_channel_sql, re.I | re.S))
    group_channel_evidenced = (group_service_exists and channel_service_exists and
                               group_client_markers and channel_client_markers and
                               group_rls_markers and group_rpc_markers)
    add("group-channel-membership-and-publishing", "social-access-control",
        "REVIEW" if group_channel_evidenced else "BLOCKED", "P0",
        "Group/channel membership, roles and publishing require integrated client services and server-enforced RLS/RPC transactions; UI-only assumptions are insufficient.",
        [f"Dedicated group service present: {group_service_exists}",
         f"Dedicated channel service present: {channel_service_exists}",
         f"Group client integration markers: {group_client_markers}",
         f"Channel client integration markers: {channel_client_markers}",
         f"Group/channel SQL RLS markers: {group_rls_markers}",
         f"Group/channel transactional RPC markers: {group_rpc_markers}"],
        "Reconcile deployed schema and legacy routes before implementing; then add authenticated transactional membership and publishing RPCs, strict RLS/Storage/Realtime boundaries, and account-scoped client services. Static markers cannot prove deployed enforcement.")

    feed_service_exists = (root / "lib/services/supabase_feed_service.dart").is_file()
    story_service_exists = (root / "lib/services/supabase_story_service.dart").is_file()
    social_source = main_dart + account + messaging
    post_client_calls = has(social_source, "from('posts')", 'from("posts")')
    story_client_calls = has(social_source, "from('stories')", 'from("stories")')
    comment_client_calls = has(social_source, "from('comments')", 'from("comments")')
    reaction_client_calls = has(social_source, "from('reactions')", 'from("reactions")')
    feed_sql = "\n".join(read(root, p.relative_to(root).as_posix())
                           for p in sql_files if "supabase" in p.parts)
    post_media_audience = ("public.channel_posts cp" in feed_sql and
                           "public.posts p" in feed_sql and
                           "private.can_view_post_media" in feed_sql)
    story_media_audience = ("public.stories s" in feed_sql and
                            "private.can_view_story_media" in feed_sql)
    comments_reactions_sql = bool(re.search(r"public\.(comments|post_comments|reactions|post_likes)", feed_sql, re.I))
    feed_security_evidenced = (feed_service_exists and story_service_exists and
                               post_client_calls and story_client_calls and
                               comment_client_calls and reaction_client_calls and
                               post_media_audience and story_media_audience and
                               comments_reactions_sql)
    add("feed-media-comments-reactions-security", "social-content-security",
        "REVIEW" if feed_security_evidenced else "BLOCKED", "P0",
        "Feed content, story audiences, comments, reactions and private media must share server-enforced parent visibility and account boundaries.",
        [f"Dedicated feed service present: {feed_service_exists}",
         f"Dedicated story service present: {story_service_exists}",
         f"Post/story/comment/reaction client call markers: {post_client_calls}/{story_client_calls}/{comment_client_calls}/{reaction_client_calls}",
         f"Post media visibility covers posts and channel posts: {post_media_audience}",
         f"Story media visibility helper marker: {story_media_audience}",
         f"Comment/reaction SQL schema/policy markers: {comments_reactions_sql}"],
        "Reconcile complete deployed migrations and legacy endpoints. Implement parent-scoped RLS, idempotent reactions, comment inheritance, expiry-aware story access, and Storage/Realtime checks. A branch proposal is not evidence that live policies are active.")

    discovery_service_exists = (root / "lib/services/supabase_discovery_service.dart").is_file()
    follow_service_exists = (root / "lib/services/supabase_follow_service.dart").is_file()
    discovery_source = main_dart + account + messaging
    public_search_filter = ("visibility" in messaging and
                            "discoverable_by_username" in messaging)
    search_client_markers = has(discovery_source, "search_profiles", "searchProfiles", "discover_profiles")
    follow_client_markers = has(discovery_source, "follow_requests", "follower_id", "followed_id", "follow_user")
    relationship_sql = "\n".join(read(root, p.relative_to(root).as_posix())
                                   for p in sql_files
                                   if "supabase" in p.parts)
    follow_rls = bool(re.search(r"alter\s+table[^;]*(follow|follower)|create\s+policy[^;]*(follow|follower)", relationship_sql, re.I | re.S))
    follow_rpc = bool(re.search(r"create\s+(or\s+replace\s+)?function[^;]*(follow|request_follow|approve_follow)", relationship_sql, re.I | re.S))
    discovery_privacy_gate = (discovery_service_exists and follow_service_exists and
                              public_search_filter and search_client_markers and
                              follow_client_markers and follow_rls and follow_rpc)
    add("discovery-search-follow-recommendations", "profile-privacy",
        "REVIEW" if discovery_privacy_gate else "BLOCKED", "P0",
        "Search, follow relationships and recommendations must not bypass private-profile, block, suspension or account-boundary rules.",
        [f"Dedicated discovery service present: {discovery_service_exists}",
         f"Dedicated follow service present: {follow_service_exists}",
         f"Username lookup public/discoverable filter marker: {public_search_filter}",
         f"Search client integration markers: {search_client_markers}",
         f"Follow client integration markers: {follow_client_markers}",
         f"Follow RLS markers: {follow_rls}",
         f"Follow transactional RPC markers: {follow_rpc}"],
        "Reconcile deployed and legacy schemas before implementation. Add bounded public-projection search, transactional follow requests/approval, privacy-aware relationship lists, block serialization and recommendation exclusions. Static markers cannot prove live enforcement.")

    android = (root / "android/app/build.gradle").is_file() or (root / "android/app/build.gradle.kts").is_file()
    add("android-reproducible-build-inputs", "release-reliability", "PASS" if android and lockfile else "BLOCKED", "P1",
        "Android platform configuration and lockfile are required for a reproducible release build.",
        [f"Android Gradle app file present: {android}", f"pubspec.lock present: {lockfile}"],
        "Verify Android platform files, pin dependency resolution and configure signing outside source control.")
    write_workflow = bool(re.search(r"contents:\s*write|git\s+push", workflow_text, re.I))
    add("workflow-read-only-posture", "release-reliability", "BLOCKED" if write_workflow else "REVIEW", "P1",
        "Workflow permissions and write behavior require human review.",
        [f"Potential write permission or git push marker: {write_workflow}"],
        "Keep audit workflows manual and read-only; deployment and publish jobs must remain separate.")


    docs_text = "\n".join(read(root, p.relative_to(root).as_posix())
                            for p in files(root, "docs", (".md",)))
    privacy_terms = ("account deletion", "data export", "delete account", "حذف حساب", "دریافت داده")
    add("privacy-export-and-account-deletion", "privacy-governance",
        "REVIEW" if has(docs_text, *privacy_terms) else "BLOCKED", "P1",
        "A documented privacy/deletion mention is not proof of an implemented end-to-end user-rights workflow.",
        ["Privacy-related documentation marker found" if has(docs_text, *privacy_terms)
         else "No privacy/export/deletion documentation marker found"],
        "Trace export, deletion, retention, backup expiry and third-party propagation from UI through trusted server operations.")

    lifecycle_source = auth + account + bootstrap + main_dart
    delete_service = has(lifecycle_source, "requestAccountDeletion", "deleteAccount", "request_account_deletion")
    export_service = has(lifecycle_source, "requestDataExport", "exportAccountData", "request_data_export")
    global_revoke_service = has(lifecycle_source, "revokeAllSessions", "signOutOfAllDevices", "revoke_all_sessions")
    deletion_sql = bool(re.search(r"create\s+(or\s+replace\s+)?function[^;]*(delete_account|request_account_deletion|process_account_deletion)", "\n".join(read(root, p.relative_to(root).as_posix()) for p in sql_files), re.I | re.S))
    lifecycle_doc = "PR10_ACCOUNT_LIFECYCLE_DELETION_AND_DATA_RIGHTS.md" in docs_text
    add("account-lifecycle-deletion-export-revocation", "privacy-governance",
        "REVIEW" if (delete_service and export_service and global_revoke_service and deletion_sql and lifecycle_doc) else "BLOCKED", "P0",
        "Account deletion, data export and global session revocation require server-authoritative, auditable, resumable workflows; ordinary local sign-out is not global revocation.",
        [f"Account deletion client/service marker: {delete_service}",
         f"Data export client/service marker: {export_service}",
         f"Global session revocation marker: {global_revoke_service}",
         f"Server deletion RPC marker: {deletion_sql}",
         f"Lifecycle contract documented: {lifecycle_doc}"],
        "Reconcile deployed Auth semantics, complete migrations, legacy endpoints, Storage ownership, wallet/legal retention, backups and third-party processors before implementation. Do not infer deletion completion from client-side sign-out.")

    anti_abuse_doc = "PR10_ANTI_ABUSE_ACCOUNT_INTEGRITY_AND_APPEALS.md" in docs_text
    report_rpc_client = has(account, ".rpc('submit_report'", '.rpc("submit_report"')
    direct_report_insert = ".from('reports').insert" in account or '.from("reports").insert' in account
    report_rpc_sql = bool(re.search(
        r"create\s+(or\s+replace\s+)?function[^;]*submit_report",
        "\n".join(read(root, p.relative_to(root).as_posix()) for p in sql_files),
        re.I | re.S))
    abuse_event_schema = bool(re.search(
        r"create\s+table[^;]*(security_events|abuse_events|risk_events|auth_rate_limits)",
        "\n".join(read(root, p.relative_to(root).as_posix()) for p in sql_files),
        re.I | re.S))
    server_rate_controls = has(
        "\n".join(read(root, p.relative_to(root).as_posix()) for p in sql_files),
        "rate_limit", "rate limit", "cooldown", "otp_attempt")
    appeal_workflow = has(docs_text, "appeal", "اعتراض")
    add("anti-abuse-account-integrity-and-appeals", "security-trust",
        "REVIEW" if (anti_abuse_doc and report_rpc_client and not direct_report_insert and report_rpc_sql and abuse_event_schema and server_rate_controls and appeal_workflow) else "BLOCKED",
        "P0",
        "OTP abuse, account farming, spam and report brigading need server-enforced limits, privacy-minimized signals, auditable decisions and an appeal path.",
        [f"Anti-abuse contract documented: {anti_abuse_doc}",
         f"Report client uses authenticated RPC: {report_rpc_client}",
         f"Direct client reports insert remains: {direct_report_insert}",
         f"Server report RPC marker: {report_rpc_sql}",
         f"Security/abuse event schema marker: {abuse_event_schema}",
         f"Server rate-limit/OTP control marker: {server_rate_controls}",
         f"Appeal workflow documented: {appeal_workflow}"],
        "Reconcile deployed Auth/provider limits, report RPC and RLS, abuse-event schema, legacy endpoints and appeal operations before implementing or enabling automated restrictions.")

    moderation_terms = ("moderation queue", "moderation workflow", "moderation state", "گزارش تخلف")
    add("moderation-operations", "moderation-privacy",
        "REVIEW" if has(docs_text, *moderation_terms) else "BLOCKED", "P1",
        "Report submission alone does not establish triage, evidence handling, appeals or moderator audit controls.",
        ["Moderation documentation marker found" if has(docs_text, *moderation_terms)
         else "No moderation workflow marker found"],
        "Define report lifecycle, reviewer roles, escalation, appeal, evidence retention and immutable moderator audit events.")

    observability_terms = ("structured logging", "incident response", "monitoring", "observability", "پایش رخداد")
    add("observability-and-incident-response", "release-reliability",
        "REVIEW" if has(docs_text, *observability_terms) else "BLOCKED", "P1",
        "Documentation markers do not prove telemetry is deployed, useful, redacted or alerting.",
        ["Operational documentation marker found" if has(docs_text, *observability_terms)
         else "No observability/incident documentation marker found"],
        "Specify privacy-safe structured events, alert thresholds, on-call ownership, incident severity and response drills.")

    backup_terms = ("restore drill", "backup and recovery", "point-in-time recovery", "بازیابی پشتیبان")
    add("backup-restore-evidence", "release-reliability",
        "REVIEW" if has(docs_text, *backup_terms) else "BLOCKED", "P0",
        "Backup configuration without a successful isolated restore drill is insufficient.",
        ["Backup/recovery documentation marker found" if has(docs_text, *backup_terms)
         else "No backup/restore marker found"],
        "Document RPO/RTO, backup scope, encryption, retention and perform an isolated restore drill only with explicit authorization.")

    accessibility_terms = ("reduced motion", "text scale", "screen reader", "accessibility", "دسترس‌پذیری")
    add("accessibility-and-reduced-motion", "client-quality",
        "REVIEW" if has(main_dart + docs_text, *accessibility_terms) else "BLOCKED", "P2",
        "Accessibility markers require device-level verification and cannot prove usability by themselves.",
        ["Accessibility marker found" if has(main_dart + docs_text, *accessibility_terms)
         else "No accessibility marker found"],
        "Verify semantics, scalable text, contrast, focus order, touch targets, RTL and reduced-motion behavior across device sizes.")

    signing_terms = ("key.properties", "storefile", "signingconfig.release", "upload key")
    signing_text = workflow_text + read(root, "android/app/build.gradle") + read(root, "android/app/build.gradle.kts")
    add("android-release-signing-posture", "release-reliability",
        "REVIEW" if has(signing_text, *signing_terms) else "BLOCKED", "P1",
        "Signing configuration must be reproducible without committing private signing material.",
        ["Signing configuration marker found; secret handling still needs review"
         if has(signing_text, *signing_terms) else "No Android release-signing marker found"],
        "Use protected CI secrets or a documented local signing procedure; verify no keystore, passwords or service credentials are tracked.")

    add("dependency-reproducibility", "release-reliability",
        "REVIEW" if lockfile else "BLOCKED", "P1",
        "A lockfile is necessary for application dependency reproducibility but does not prove supply-chain safety.",
        [f"pubspec.lock present: {lockfile}"],
        "After explicit authorization, resolve dependencies, commit the lockfile, inspect advisories and define controlled update cadence.")

    wallet_methods = {
        "purchase": len(re.findall(r"Future<Map<String, dynamic>>\s+purchaseStoreItem\s*\(", wallet)),
        "reward": len(re.findall(r"Future<Map<String, dynamic>>\s+claimReward\s*\(", wallet)),
        "transfer": len(re.findall(r"Future<Map<String, dynamic>>\s+transferCoins\s*\(", wallet)),
    }
    wallet_rpc_calls = {
        "purchase": "'purchase_store_item'" in wallet and "'p_request_id': _resolveRequestId(requestId)" in wallet,
        "reward": "'claim_reward'" in wallet and wallet.count("'p_request_id': _resolveRequestId(requestId)") == 3,
        "transfer": "'transfer_wallet_coins'" in wallet and wallet.count("'p_request_id': _resolveRequestId(requestId)") == 3,
    }
    purchase_ui_key = ("_pendingPurchaseRequestIds" in main_dart
                       and "createRequestId" in main_dart
                       and "purchaseStoreItem(id, requestId: requestId)" in main_dart)
    wallet_shape_ok = all(count == 1 for count in wallet_methods.values())
    wallet_args_ok = all(wallet_rpc_calls.values())
    add("wallet-client-idempotency-handoff", "wallet",
        "REVIEW" if wallet_shape_ok and wallet_args_ok and purchase_ui_key else "BLOCKED",
        "P0",
        "Client retry-key handoff is present only when each wallet mutation resolves and forwards a caller-retained key; server replay semantics remain a separate release gate.",
        [f"Wallet method counts: {wallet_methods}",
         f"RPC request-key forwarding markers: {wallet_rpc_calls}",
         f"Gold Store retained purchase key: {purchase_ui_key}"],
        "Wire retained keys into reward and transfer UI intents; then verify server-side actor/operation/payload uniqueness and atomic replay against authoritative migrations. Static markers are not runtime proof.")

    blocked = sum(x.status == "BLOCKED" for x in results)
    review = sum(x.status == "REVIEW" for x in results)
    passed = sum(x.status == "PASS" for x in results)
    report = {
        "tool": "Gapino Unified Repair Audit", "schema_version": 1,
        "generated_at_utc": datetime.now(timezone.utc).isoformat(),
        "repository": root.name, "mode": "read-only-static-source-inspection",
        "summary": {"total": len(results), "blocked": blocked, "review": review, "pass": passed},
        "findings": [asdict(x) for x in results],
        "limitations": ["No network or Supabase connection.", "No SQL execution or migration.",
                        "No Flutter/Dart analysis, tests, app execution, CI dispatch or build.",
                        "Static markers do not prove runtime correctness or live policy state."]
    }
    output.mkdir(parents=True, exist_ok=True)
    (output / "report.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    lines = ["# Gapino Unified Repair Audit", "", f"Generated UTC: {report['generated_at_utc']}",
             f"Repository: {root.name}", "Mode: read-only static source inspection",
             f"Summary: {len(results)} checks / {blocked} blocked / {review} review / {passed} pass", "", "## Findings", ""]
    for x in results:
        lines += [f"### {x.severity} — {x.key} [{x.status}]", "", x.summary, "",
                  "Evidence:", *[f"- {e}" for e in x.evidence], "", f"Next action: {x.next_action}", ""]
    lines += ["## Limitations", "", *[f"- {x}" for x in report["limitations"]], ""]
    (output / "report.md").write_text("\n".join(lines), encoding="utf-8")
    print(f"Reports written to {output}")
    print(f"Checks: {len(results)} | Blocked: {blocked} | Review: {review} | Pass: {passed}")
    return 0 if blocked == 0 else 2

if __name__ == "__main__":
    raise SystemExit(main())
