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
    owner_guards = bool(owner_files) and has(owner_sql, "before update", "before insert", "before delete")
    add("founder-owner-lifecycle", "identity", "REVIEW" if owner_guards else "BLOCKED", "P0",
        "Owner-related SQL exists, but complete owner-row and Auth-binding lifecycle protection is not proven.",
        [p.relative_to(root).as_posix() for p in owner_files] or ["No owner SQL found"],
        "Reconcile owner INSERT/UPDATE/DELETE paths, Auth binding, privileged RPCs and recovery against complete authoritative migrations.")

    secure_dep = bool(re.search(r"^\\s*flutter_secure_storage\\s*:", manifest, re.M))
    secure_adapter = has(bootstrap, "authOptions", "localStorage")
    lockfile = (root / "pubspec.lock").is_file()
    add("secure-session-and-lockfile", "authentication",
        "PASS" if secure_dep and secure_adapter and lockfile else "BLOCKED", "P0",
        "Secure session persistence and reproducible dependency resolution are not all evidenced.",
        [f"Secure-storage dependency: {secure_dep}", f"Custom Supabase storage adapter marker: {secure_adapter}",
         f"pubspec.lock present: {lockfile}"],
        "Implement a version-verified platform-backed adapter with rollback-safe session migration; resolve and commit the lockfile only after authorized dependency resolution.")
    add("phone-otp-provider", "authentication", "REVIEW" if "verifyOTP" in auth and "signInWithOtp" in auth else "BLOCKED", "P1",
        "OTP source methods are not proof that a real provider, rate limits and recovery are configured.",
        ["OTP methods present in source" if "verifyOTP" in auth else "OTP methods not found"],
        "Verify SMS provider, abuse limits, single-use verification, recovery and session revocation with isolated accounts.")

    add("authoritative-supabase-migrations", "database-security", "PASS" if migrations else "BLOCKED", "P0",
        "A complete ordered Supabase migration baseline is required before schema-dependent changes.",
        [f"Supabase SQL files: {len(sql_files)}", f"supabase/migrations SQL files: {len(migrations)}"],
        "Reconcile the complete live migration history; never treat the legacy PHP schema as the Supabase schema.")
    client_reporter = bool(re.search(r"""['"]reporter_id['"]\\s*:\\s*ownerId""", account))
    add("server-derived-report-identity", "moderation-privacy", "BLOCKED" if client_reporter else "REVIEW", "P0",
        "Report submission must not trust a client-supplied reporter UUID.",
        ["Client payload includes reporter_id from ownerId" if client_reporter else "Pattern not detected; server policy still needs review"],
        "Derive reporter identity from auth.uid() in trusted SQL/RPC and verify spoofed IDs are rejected.")
    add("live-rls-grants-functions", "database-security", "BLOCKED", "P0",
        "Static source review cannot prove live RLS, grants, view security or function execution privileges.",
        ["No live Supabase query is performed by this scanner"],
        "Reconcile every exposed table, view, RPC and Storage policy with authoritative migrations; use isolated verification after explicit authorization.")

    outbox = has(messaging + main_dart, "outbox", "pendingmessage", "retryqueue", "retry_queue")
    add("durable-offline-message-outbox", "messaging", "PASS" if outbox else "BLOCKED", "P1",
        "Durable offline delivery and reconnect retry are not evidenced.",
        [f"Outbox/retry markers found: {outbox}"],
        "Implement a durable account-scoped outbox, stable client message IDs, bounded backoff and server-enforced same-payload replay.")
    add("atomic-direct-conversation", "messaging", "REVIEW", "P1",
        "Conversation and membership creation require a single trusted transaction.",
        ["Client multi-request flow requires source/schema review"],
        "Use an authenticated RPC to validate both participants and blocks, then create the conversation and memberships atomically.")

    fresh_ids = bool(re.search(r"""p_request_id['"]?\\s*:\\s*_requestId\\(\\)""", wallet))
    add("wallet-operation-idempotency", "wallet-commerce", "BLOCKED" if fresh_ids else "REVIEW", "P0",
        "A fresh UUID per method call cannot identify a retry of the same user intent.",
        [f"Fresh request ID created inside RPC call: {fresh_ids}"],
        "Persist pending operation IDs client-side; bind IDs to actor, operation and canonical payload server-side with atomic ledger updates.")
    add("trusted-payment-receipts", "wallet-commerce", "BLOCKED", "P0",
        "Client source does not establish trusted real-money receipt verification.",
        ["No payment provider/webhook verification is proven by this repository audit"],
        "Keep checkout disabled until a trusted backend verifies signed receipts/webhooks and records atomic ledger entries.")

    cleanup_files = [p for p in sql_files if "media_cleanup" in p.name.lower()]
    add("media-reference-cleanup", "media-profile", "REVIEW" if cleanup_files else "BLOCKED", "P1",
        "Orphan cleanup design must be reconciled with all references and Storage policies before activation.",
        [p.relative_to(root).as_posix() for p in cleanup_files] or ["No cleanup SQL proposal found"],
        "Verify all bucket mappings, visibility helpers, object age and durable tombstones; retain dry-run and per-bucket deletion gates.")
    add("profile-privacy-and-blocks", "media-profile", "REVIEW", "P1",
        "Client visibility controls do not prove complete profile privacy or block enforcement.",
        ["Visibility fields present" if has(account, "visibility", "discoverable_by_username") else "Visibility fields not found"],
        "Audit profile SELECT policies, username search, block-aware visibility and indirect data exposure.")

    android = (root / "android/app/build.gradle").is_file() or (root / "android/app/build.gradle.kts").is_file()
    add("android-reproducible-build-inputs", "release-reliability", "PASS" if android and lockfile else "BLOCKED", "P1",
        "Android platform configuration and lockfile are required for a reproducible release build.",
        [f"Android Gradle app file present: {android}", f"pubspec.lock present: {lockfile}"],
        "Verify Android platform files, pin dependency resolution and configure signing outside source control.")
    write_workflow = bool(re.search(r"contents:\\s*write|git\\s+push", workflow_text, re.I))
    add("workflow-read-only-posture", "release-reliability", "BLOCKED" if write_workflow else "REVIEW", "P1",
        "Workflow permissions and write behavior require human review.",
        [f"Potential write permission or git push marker: {write_workflow}"],
        "Keep audit workflows manual and read-only; deployment and publish jobs must remain separate.")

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
