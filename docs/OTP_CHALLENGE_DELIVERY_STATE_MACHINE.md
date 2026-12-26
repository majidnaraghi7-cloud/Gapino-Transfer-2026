# Gapino — OTP Challenge and Delivery State-Machine Contract

Date: 2026-12-26
Branch: design/no-ci-completion
Status: design-only contract. No schema, API, provider, Flutter, or runtime change is authorized.

## 1. Purpose and boundary

This document specifies how a phone verification challenge should move from request to delivery, verification, consumption, expiry, or failure. It complements:
- docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md
- docs/PHP_DEPLOYMENT_AND_OTP_READINESS_GATE.md
- docs/AUTH_SESSION_PHASED_IMPLEMENTATION_SPEC.md

It is based on static inspection of the current PHP route and schema. It is not evidence of production deployment or provider behavior.

## 2. Current implementation facts and gaps

The current request route:
1. validates a phone string;
2. counts recent OTP rows by phone and source IP;
3. generates a six-digit code and stores its password hash;
4. only afterwards checks provider configuration and attempts SMS delivery;
5. returns an error if provider configuration/delivery fails, without marking the already-created challenge failed or ineligible.

The current table has code hash, expiry, attempts, consumed timestamp, creation timestamp and request IP, but no explicit delivery state, provider idempotency key, challenge supersession marker, or delivery outcome timestamp.

The current verification route selects the newest unconsumed, unexpired row. It does not require proof that SMS delivery succeeded. Therefore a row created before a failed delivery can still be selected for verification. The request-rate count is a read-then-insert sequence without an explicit per-phone/IP serialization lock, so concurrent requests may race the configured limits.

These are source-level observations, not runtime findings.

## 3. Required challenge state model

Use an explicit state machine. Suggested states:

- `pending_delivery`: challenge created; provider request has not yet been confirmed.
- `sent`: provider accepted the message according to the provider's documented success contract; challenge may be verified.
- `delivery_failed`: provider definitively rejected/failed delivery; challenge can never be verified.
- `delivery_unknown`: timeout or transport failure means acceptance is unknown; challenge cannot be verified until reconciled under the provider's idempotency/status contract.
- `consumed`: valid code accepted exactly once.
- `expired`: expiry reached before successful verification.
- `superseded`: a newer challenge intentionally replaced this one.

Only `sent` may transition to `consumed`. All terminal states are non-verifiable. State changes must be conditional and concurrency-safe.

Suggested transition overview:

```text
pending_delivery -> sent -> consumed
pending_delivery -> delivery_failed
pending_delivery -> delivery_unknown -> sent | delivery_failed
pending_delivery -> expired
sent -> expired
sent -> superseded
delivery_unknown -> expired
```

Do not permit transitions from consumed, delivery_failed, expired or superseded back to sent.

## 4. Request and delivery sequence

### 4.1 Validate and reserve
- Normalize phone numbers to one documented canonical representation before rate limiting, storage or provider submission.
- Apply generic responses that do not reveal whether a phone number already belongs to an account.
- Enforce request limits atomically, not with an unprotected count-then-insert pattern.
- Generate the challenge identifier and code using cryptographically secure randomness.
- Store only a password hash of the code; never store or log the clear code.
- Create the challenge as `pending_delivery`, with a short server-controlled expiry and bounded attempts.
- Store a unique provider idempotency key/challenge reference if the provider supports it.
- Ensure only one challenge per normalized phone is eligible for verification; define whether a new request supersedes all prior pending/sent challenges.

### 4.2 Send outside the database transaction
- Commit the pending challenge before calling the provider.
- Do not hold a database transaction open during the provider network call.
- Use HTTPS, strict timeouts, no redirects, and a fixed allow-listed provider endpoint from trusted configuration.
- Never include provider tokens, clear OTPs, or full phone numbers in logs.
- Do not treat every HTTP 2xx as delivered unless the provider contract explicitly defines that response as accepted.
- Do not expose raw provider response bodies to the client.

### 4.3 Record the delivery outcome
- On documented provider acceptance, conditionally transition the same challenge from `pending_delivery` to `sent`.
- On definitive provider rejection, transition it to `delivery_failed`; it must never be accepted by verify.
- On timeout/ambiguous transport outcome, transition it to `delivery_unknown`; do not create a second code automatically until idempotent reconciliation or expiry policy says it is safe.
- If the process crashes after provider acceptance but before recording `sent`, reconcile using the provider's idempotency/status API where available. If the provider has no such capability, define a conservative expiry/re-request policy and accept that delivery status cannot be proven.
- Make all updates conditional on the expected prior state so duplicate callbacks/retries cannot resurrect a terminal challenge.

## 5. Verification contract

Request:
- challenge identifier (opaque, non-sequential where practical);
- normalized phone only if needed for lookup consistency;
- six-digit code;
- no user ID, account role, session ID or client-selected expiry.

Server behavior:
1. Locate the exact challenge and lock it in a transaction.
2. Require matching normalized phone, state = `sent`, unexpired timestamp, attempts below the limit, and not superseded.
3. Verify the password hash using a constant-time password verification primitive.
4. On an invalid code, increment attempts atomically; when the limit is reached, transition to a terminal locked/expired state.
5. On a valid code, perform account provisioning/loading, blocked-account check, server-session insertion, and challenge consumption in one database transaction.
6. Sign a token with the same server-calculated session expiry and claims as the committed session.
7. Commit all database changes before returning the token.
8. Never return a token if session persistence or commit fails.

If challenge lookup fails, the response should be generic and should not reveal whether the phone, challenge, or account exists.

The implementation must define how the system handles a challenge that expires or is superseded while a verification request is in progress. Row locking and conditional updates must make the outcome deterministic.

## 6. Rate-limit and concurrency contract

- Rate-limit by normalized phone and trusted source IP, with distinct request and verification budgets.
- Make reservation and counter updates atomic under concurrency (for example, a transaction-scoped advisory lock or a dedicated rate-limit bucket/atomic upsert).
- Define the trusted-proxy chain explicitly. Ignore arbitrary forwarded IP headers unless they come from configured trusted proxies.
- Avoid permanent lockout from a single shared IP; document separate thresholds, progressive cooldown and abuse monitoring.
- Retain only the minimum data needed for rate limiting and security investigations, with documented retention and access control.
- Return generic, consistent error messages and appropriate retry timing without disclosing account existence.
- Ensure provider retries do not consume a new user-visible OTP request budget when they are retrying the same challenge.

The existing source limits (three requests per phone and ten per IP in fifteen minutes; verification attempt counters) are current code constants, not approved product policy. Revisit them with the SMS provider's limits, abuse model and user support requirements before implementation.

## 7. Suggested data model fields (illustrative only)

The final design may use an extended OTP table or separate challenge and delivery tables. Do not apply this as SQL without a separately approved migration and rollback plan.

Challenge record concepts:
- opaque challenge ID;
- canonical phone;
- password hash;
- state enum/check constraint;
- created, expires, sent, consumed and updated timestamps;
- attempts and maximum attempts;
- superseded-by or terminal reason code;
- provider idempotency/reference value (non-secret);
- request IP only if justified, with retention controls.

Delivery attempt record concepts (if retries/audit require a separate table):
- challenge ID foreign key;
- attempt sequence/idempotency key;
- started/completed timestamps;
- normalized outcome class (accepted, rejected, unknown);
- provider message reference if safe and non-secret;
- latency/status class, not raw response body;
- retry eligibility and next-attempt time.

Never store the clear OTP, provider bearer token, complete provider payload, or raw provider response body.

## 8. Client API behavior

### Request OTP
- Return a generic acknowledgement for syntactically valid requests where account enumeration is a concern.
- Do not return the OTP in production.
- Return a challenge identifier and a server-defined retry-after value only if the API can safely expose them.
- Do not imply delivery is confirmed when the provider result is pending/unknown.
- Provide a neutral, non-enumerating error for provider failure; the client may offer retry after the server says it is safe.

### Verify OTP
- Submit the challenge identifier and code.
- On success, return the user-safe profile plus access token/session metadata.
- On invalid, expired, superseded, pending, unknown or failed delivery, use a generic verification error.
- On rate limiting, provide a safe retry-after value without revealing phone/account status.
- Never accept role, blocked status, account UUID or session owner from the client.

### Logout
- Use the server-side current-session revocation contract in docs/PHP_SESSION_REVOCATION_AND_OTP_PROVISIONING_CONTRACT.md.
- The client clears local credentials even when offline, but must distinguish local credential deletion from confirmed server revocation.

## 9. Privacy, abuse and observability

- Do not log OTP values, hashes, bearer tokens, JWTs, provider tokens, full phone numbers, or raw provider payloads.
- Use a request correlation ID that is not a credential and does not encode the phone number.
- If phone correlation is operationally necessary, use a keyed HMAC with a separately managed secret and limited retention.
- Record state transitions and normalized failure classes, not secrets.
- Alert on provider failure spikes, delivery-unknown accumulation, unusual request velocity, verification abuse and database/session-store failures.
- Restrict access to challenge records and audit events.
- Define deletion/retention windows for expired challenges and delivery metadata.

## 10. Required acceptance evidence before activation

- [ ] Provider success, definitive failure, timeout and duplicate response semantics documented.
- [ ] Challenge state transitions and terminal-state rules implemented.
- [ ] A failed or unknown delivery cannot be verified.
- [ ] Concurrent request and verification limits cannot be bypassed by races.
- [ ] Resend/supersession behavior is deterministic.
- [ ] OTP provisioning, consumption and session insertion commit consistently.
- [ ] Session revocation and exact token validation are active.
- [ ] API responses do not disclose account existence or provider internals.
- [ ] Logs and monitoring redact credentials and phone numbers.
- [ ] Backup, restore, rollback and incident owners are confirmed.
- [ ] A separately approved test plan covers duplicate delivery, crash windows, concurrency, expiry, replay and provider outage.

## 11. Open owner/provider decisions

- Actual SMS provider and documented acceptance/delivery semantics.
- Whether the provider supports idempotency keys, message lookup and delivery callbacks.
- Canonical phone-number normalization policy and supported regions.
- Challenge expiry, resend cooldown and attempt policy.
- Whether a new challenge supersedes all older challenges or only active ones.
- Retention period and operational access policy.
- Whether session inventory and logout-all are part of the first release.

Do not invent provider capabilities or credentials. If the selected provider cannot reconcile ambiguous outcomes, use the conservative unknown/expiry behavior.

## 12. Explicit hold

This is a documentation-only design artifact. No PHP, Flutter, SQL schema, migration, provider configuration, secrets, account data, deployment, Supabase setting, tests, PHP/Composer execution, Flutter analysis, app execution, database operation, RPC, backup/restore or APK/AAB build was performed. The implementation hold remains active; the main branch remains untouched.
