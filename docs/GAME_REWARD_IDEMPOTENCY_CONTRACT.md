# Game reward idempotency contract

Status: implementation contract only. This document does not mean that a reward API, database migration, or wallet credit flow is deployed.

## Goal

Move game-earned coins from device-local state to an authenticated, server-authoritative wallet. A client retry, app restart, duplicate callback, or replayed HTTP request must not credit the same eligible game result twice.

## Trust boundaries

- The authenticated user ID comes only from the verified bearer token on the server. Never accept an owner/user ID supplied by the client as the credit recipient.
- The server computes or validates the reward amount from trusted game-result data and server policy. A client-provided points or coins value is not authoritative.
- The wallet balance and transaction ledger are server-owned. Local GameScore.coins remains a local/offline presentation value until this flow is implemented; it must not be described as a purchased or spendable server balance.
- Reject unauthenticated requests, unknown game/result types, malformed identifiers, negative values, and amounts outside configured limits.

## Proposed API

POST /v1/game-rewards

Headers:
- Authorization: Bearer <session token>
- Idempotency-Key: <opaque stable result key>
- Content-Type: application/json

Body:
```json
{
  "game": "speed_race",
  "result_id": "stable-client-generated-uuid",
  "result": {
    "completed": true,
    "score": 420
  }
}
```

For Mystery Case, result_id identifies the immutable case attempt/version, not merely the game name. For Speed Race, every legitimate completed run gets a new result ID; retries of that same run must reuse the same ID. Do not use a single lifetime key for all races.

The server derives the account from the token and checks that the idempotency key and result ID agree. If the same account submits the same key and identical canonical payload again, return the original transaction and balance without another credit. If the key is reused with a different payload, return HTTP 409.

## Atomic persistence

Use a database transaction with a unique constraint, conceptually:

- game_reward_claims: id, user_id, game, result_id, idempotency_key, payload_hash, reward_amount, wallet_transaction_id, created_at.
- Unique (user_id, game, result_id).
- Unique (user_id, idempotency_key).
- wallet_transactions: append-only ledger row with source game_reward, source reference, signed amount, and timestamp.
- Wallet balance update and claim/ledger insert must commit or roll back together.

Suggested server sequence:
1. Authenticate and derive user_id.
2. Validate game, result ID, idempotency key and result schema.
3. Calculate the eligible reward using server-side rules.
4. Begin transaction.
5. Insert the claim under the unique constraints; on conflict, load the existing claim.
6. If the existing payload hash differs, return 409. If it matches, return its existing result with duplicate: true.
7. Insert exactly one ledger transaction and update the user's wallet balance.
8. Commit and return the authoritative balance, reward, transaction ID and duplicate flag.

Never credit first and record idempotency later; that creates a double-credit window on retry.

## Game-specific policy

### Speed Race
- Only completed runs are eligible; collision/aborted runs award zero.
- Each distinct completed run may earn a reward.
- Duplicate callback or network retry for the same run must reuse the same result_id.
- Personal-best persistence is separate from reward claiming.

### Mystery Case
- Only a fully evaluated case result is eligible.
- The same case attempt/version can be rewarded once per account.
- Loading a solved case must not submit a new claim.
- A genuinely new case version/attempt must use a new result ID.

## Client integration requirements

- Generate and persist a result UUID before attempting submission; retain it across offline retries.
- Queue the full claim under the authenticated account ID, never under a guest account.
- Send the same idempotency key and canonical payload on every retry.
- Remove the queued claim only after a valid server acknowledgement.
- On HTTP 409, stop retrying and surface a reconciliation error; do not silently mint a new key.
- Refresh the wallet from the server after success. Do not locally increment the authoritative wallet balance.
- Clear or quarantine pending claims on logout/account switch; never submit one user's pending claim using another user's token.

## Acceptance checks (not executed)

1. Two identical requests for one Speed Race result produce one ledger credit.
2. Same key with altered score returns 409 and produces no second credit.
3. Two distinct completed race result IDs can both earn eligible rewards.
4. Mystery Case result replay after app restart returns the original transaction only.
5. User A's pending claim cannot be credited to user B.
6. A crash between database commit and HTTP response is safely retried without a second credit.
7. Wallet balance equals the ledger-derived balance after every accepted claim.

## Release gate

This contract is not complete until the actual PHP route, schema migration, authenticated integration tests, and client outbox are implemented and reviewed. Do not enable game rewards as real wallet funds before those gates pass.


## Current implementation checkpoint

The PHP API now exposes a deliberately fail-closed route contract: it validates the game identifier, UUID result ID, and matching Idempotency-Key header, then returns HTTP 501 until independently verifiable gameplay evidence exists. The Flutter API client can submit the same stable key. The database schema reserves account-scoped unique claim keys and a wallet transaction reference, but no reward is credited yet. This avoids trusting client-controlled scores or minting spendable coins from a modified app.
