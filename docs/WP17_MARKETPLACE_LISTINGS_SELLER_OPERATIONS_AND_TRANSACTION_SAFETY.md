# Gapino — WP-17 Marketplace, Classified Listings, Seller Operations and Transaction Safety Blueprint

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only product, API, data-ownership and operational contract.

## 1. Purpose and boundaries

WP-17 defines a safe, auditable marketplace and classified-advertising system: seller onboarding, listing creation, moderation, discovery, buyer enquiries, order lifecycle, payment-provider integration, disputes, refunds, seller operations and administrative oversight.

This is a target design, not a claim that a marketplace or payment system is currently operational. It reconciles the existing marketplace/Gold blueprint, WP-05 commerce sequence, administration/support/moderation blueprint, security and infrastructure contracts, WP-16 notification architecture, and current source snapshots.

Existing app navigation and approved destinations remain unchanged. In particular, Messaging and YOU & ME retain their current positions. This WP does not move or replace any menu, tab or route.

The owner’s hold remains active. No source, schema, live data, payment configuration, provider account, merchant credential, workflow, production setting, test, app execution, Flutter analysis, PHP/Composer command, SQL operation, APK/AAB build, deployment or store submission is authorized.

## 2. Current evidence baseline

Fresh read-only source retrieval confirmed:
- `lib/main.dart`: SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109`, 3,736 lines.
- `lib/api_service.dart`: SHA `1fd34cf1bf53495d2a2ec219c4ff7646662469b5`, 314 lines.
- `backend/public/index.php`: SHA `07c88fa54e5c1a02b8d73065a57ccab73f00d6ad`, 138 lines.

Static findings recorded by prior source reviews:
- Flutter contains a local advertising center with draft/edit state and local persistence; this is not proof of server-side listing publication, search, moderation or seller operations.
- Flutter Gold balance/history/cosmetics/reward state is stored locally in SharedPreferences; it is not a trusted monetary or marketplace settlement ledger.
- PHP has `payment_orders` and subscription foundations in the reviewed schema/contracts, but checkout currently returns HTTP 501 because provider integration and merchant credentials are required.
- Supabase has separately audited wallet/reward/store objects. These are not established as one canonical ledger with PHP or Flutter.
- The backend README characterizes the PHP backend as a development foundation, not production-approved.
- Current `backend/public/index.php` includes authentication, rooms and subscription routes, but the inspected 138-line router does not establish a complete marketplace listings, seller, order, payment, refund or dispute API.
- Management UI and reports have previously been assessed as incomplete; an `is_admin` flag is not a full staff permission model.
- Production hosting, TLS, durable workers, monitoring, restore evidence and merchant/provider credentials are not established.

These observations are limited to repository snapshots and previous static contracts. They do not prove the state of any external live service.

## 3. Marketplace product domains

Keep these domains separate even if the UI offers a unified marketplace:

1. **Classified listing:** seller advertises an item or service; Gapino may only facilitate discovery and contact.
2. **Platform-mediated order:** buyer places an order through Gapino; the platform must own a complete order, payment, fulfilment and refund state machine.
3. **Digital entitlement/store item:** virtual item or subscription; governed by WP-05 and applicable app-store billing rules.
4. **Promoted listing/advertising campaign:** paid visibility governed by campaign approval, budget, billing and ad labelling.
5. **Community recommendation/content:** ordinary user-generated content, not a paid or verified seller listing unless explicitly marked.

Never imply escrow, buyer protection, delivery guarantee, seller verification, refund guarantee or payment handling unless that service is implemented, contractually supported and operationally staffed.

## 4. Roles and eligibility

Proposed roles:
- guest: browse only public, approved listings;
- signed-in buyer: save, enquire, report and place eligible orders;
- seller: create and manage listings and fulfil permitted orders;
- seller staff: scoped listing/order operations granted by seller owner;
- moderator: review content and seller conduct within assigned scope;
- support agent: case handling without unrestricted financial adjustment;
- finance operator: read-only reconciliation and controlled refund workflows;
- administrator: policy/configuration authority with audited, least-privilege access.

Eligibility and safeguards:
- Age and legal capacity must be assessed according to the launch jurisdiction and applicable store/payment-provider rules before seller, buyer-contract or payment features are enabled.
- Minors must not be enabled to enter unsupported contracts, sell restricted goods or access age-restricted products/services. Where permitted participation requires a parent/guardian or adult account holder, the product must enforce the approved guardian workflow rather than rely on a checkbox.
- Do not provide categories or flows for prohibited/restricted goods, controlled substances, weapons, gambling, adult services or other unsafe/illegal items.
- Seller identity/business verification requirements are risk-based and provider/jurisdiction dependent; do not display a “verified” badge until checks are completed and current.
- A seller cannot approve their own listing moderation, resolve their own buyer dispute or alter financial audit records.

## 5. Seller onboarding and profile

Proposed seller profile:
- seller account ID linked to canonical Gapino account;
- seller type (individual/business, subject to eligibility);
- public display name and optional logo;
- verified contact method without exposing private phone/email by default;
- jurisdiction and permitted service area;
- seller status (draft, pending, active, restricted, suspended, closed);
- verification state and expiry/recheck state;
- policy acceptance version and timestamp;
- support and appeal references.

Onboarding sequence:
1. Explain seller obligations, fees, prohibited items, data use and dispute policy.
2. Check age/capacity and jurisdiction eligibility.
3. Collect only minimum necessary business/identity data through an approved secure provider or process.
4. Verify contact and required seller attributes.
5. Accept current seller terms and privacy notice.
6. Apply manual/risk review where required.
7. Activate seller only after all required gates pass.
8. Provide clear reason and appeal path for rejection/restriction.

Do not store identity-document images in ordinary public object storage or expose them to client logs. If a third-party verification provider is chosen, document data residency, retention, access, deletion and vendor obligations.

## 6. Listing lifecycle and data model

### 6.1 Listing states

```mermaid
stateDiagram-v2
  [*] --> Draft
  Draft --> Submitted: seller submits
  Submitted --> InReview: moderation claims
  InReview --> Approved: policy checks pass
  InReview --> ChangesRequested: edits required
  InReview --> Rejected: prohibited or unsafe
  ChangesRequested --> Submitted: seller resubmits
  Approved --> Published: seller activates
  Published --> Paused: seller pauses
  Paused --> Published: seller resumes
  Published --> Sold: seller confirms sale/order rule
  Published --> Expired: validity ends
  Published --> Removed: moderation/policy action
  Rejected --> Draft: appeal/revision allowed
  Removed --> [*]
  Sold --> [*]
  Expired --> [*]
```

All transitions must be server-authorized, timestamped and audited. Client-side status values are presentation only.

### 6.2 Listing fields

Proposed canonical fields:
- listing ID and seller ID;
- category and category schema version;
- title, description and structured attributes;
- price in integer minor units plus ISO currency, or explicit “contact seller/price not set” where allowed;
- location/service region at privacy-appropriate precision;
- media references with moderation/scan state;
- condition, availability, delivery/pickup options;
- publication state, review reason code and moderation revision;
- created/updated/published/expiry timestamps;
- listing version for optimistic concurrency;
- view/enquiry counters as derived aggregates;
- optional promoted campaign reference, visibly labelled;
- policy and seller terms version.

Do not accept floating-point money. Never trust seller ID, approval status, counters, fees, currency conversion or moderation state supplied by the client.

### 6.3 Listing content and media

- Validate title, description, structured attributes and category-specific fields server-side.
- Apply category-specific prohibited-item and safety policy before publication.
- Quarantine uploads until type, size, malware and content safety checks pass.
- Use private storage objects and short-lived scoped delivery grants where appropriate.
- Strip unnecessary EXIF/location metadata from public images.
- Revoke media access when listing is removed, seller is suspended or access expires.
- Keep moderation evidence access separate from public media access.
- Do not allow arbitrary executable files, archives or unsafe document types.

## 7. Search, discovery and ranking

Public search requirements:
- only published, non-expired, eligible listings;
- server-enforced visibility, region and account restrictions;
- normalized Persian text search and mixed Persian/Latin query handling;
- category and structured filters;
- bounded cursor pagination with stable ordering;
- explicit sponsored/promoted labelling;
- deduplication and stale-cache handling;
- safe empty, offline and error states;
- abuse-resistant query rate limits.

Ranking must not silently sell organic rank. If promoted results are shown, label them “تبلیغ‌شده” or equivalent and disclose the distinction. Do not rank sellers based on sensitive traits or expose private buyer activity. Seller rating/review summaries must be protected against manipulation, retaliation and review extortion.

Location:
- request location only when it materially improves a user-selected search;
- provide manual region selection;
- display coarse location publicly unless precise location is essential and separately consented;
- never expose a seller’s home address by default.

## 8. Buyer enquiry and safe communication

- Enquiries are account-scoped and linked to listing version and seller.
- Reuse the existing Messaging destination; do not invent a parallel private-chat system.
- A listing enquiry may open or reference a conversation only after server-side eligibility and block checks.
- Share listing ID/title snapshot, not private seller data, in the conversation context.
- Support block/report and rate limits for unsolicited contact.
- Warn users against off-platform payment or sharing one-time codes/passwords.
- Do not promise that off-platform transactions are covered by Gapino buyer protection.
- Preserve the existing Messaging and YOU & ME placements.

## 9. Order lifecycle (only for platform-mediated transactions)

If Gapino does not mediate payment and fulfilment, use the classified-only model and do not show an in-app “order paid” state.

For a genuine platform-mediated order, proposed states:

```mermaid
stateDiagram-v2
  [*] --> PendingPayment
  PendingPayment --> Paid: verified provider confirmation
  PendingPayment --> Expired: payment window ends
  PendingPayment --> Cancelled: eligible cancellation
  Paid --> AcceptedBySeller: seller confirms
  Paid --> RefundPending: cancellation/dispute policy
  AcceptedBySeller --> Fulfilment
  Fulfilment --> Completed: fulfilment evidence/policy
  Fulfilment --> Disputed: buyer/seller dispute
  Completed --> Disputed: within eligible dispute window
  RefundPending --> PartiallyRefunded
  RefundPending --> Refunded
  Disputed --> Refunded
  Disputed --> PartiallyRefunded
  Disputed --> Completed: decision and appeal window
  Expired --> [*]
  Cancelled --> [*]
  Refunded --> [*]
```

Order invariants:
- immutable order ID and item/price/tax/fee snapshot at checkout;
- inventory/availability reservation with expiry and concurrency control;
- payment state derived only from verified provider callback/reconciliation, never client redirect;
- one idempotent order/payment attempt identity;
- seller fulfilment events are timestamped and attributable;
- cancellation, partial refund and full refund are explicit transitions;
- no seller payout before applicable fulfilment, risk, reserve and dispute rules pass;
- no manual balance editing to simulate payment or refund;
- order changes after payment require an auditable adjustment/refund flow.

## 10. Payment, fees, refunds and reconciliation

Payment provider selection is a release blocker, not a coding assumption. Evaluate launch-country coverage, merchant eligibility, app-store rules, supported payment methods, refund APIs, webhook signatures, settlement reports, data residency, fees, dispute support and operational support.

Required flow:
1. Server calculates immutable price, currency, fee, tax and total.
2. Server creates a pending order and payment attempt with idempotency key.
3. Client receives a short-lived provider checkout reference/URL from server.
4. User completes payment at provider.
5. Server verifies signed webhook or queries provider using server credentials.
6. Server records provider transaction reference and state transition atomically.
7. Client refreshes order from authenticated API; redirect alone never marks paid.
8. Reconciliation worker compares provider settlement/refund records with internal ledger.
9. Refunds use provider-confirmed result and append-only ledger entries.

Money representation:
- integer minor units, currency explicit;
- no floating point;
- immutable snapshots;
- append-only double-entry ledger for platform-held funds and liabilities;
- idempotent posting keys;
- transactional locking for balance-affecting operations;
- reversal entries, never destructive edits;
- daily reconciliation and exception queue;
- separate customer funds, seller payable, platform fee, tax and refund liability accounts as legally appropriate.

Do not implement escrow, stored value, wallet transfer or seller payout until legal, provider, licensing and custody requirements are reviewed for the launch jurisdiction.

## 11. Gold and virtual goods separation

Gold is a virtual product balance, not automatically a cash balance or payment method for real-world goods.

- Keep Gold, XP, game score, real-money payment, seller proceeds and advertising credit as distinct ledgers/units.
- Never allow local SharedPreferences balance to authorize purchases or seller payouts.
- If Gold is used for digital items, server validates entitlement and transaction idempotently.
- If Gold is proposed for marketplace purchases, stop and perform separate legal/store/provider review; do not silently treat virtual currency as withdrawable or cash-equivalent.
- No peer-to-peer Gold transfer or conversion to cash in this WP.
- No loot boxes or chance-based paid rewards.
- Display exact price, currency, renewal, refund and entitlement terms before any purchase.

## 12. Seller fulfilment and buyer protection

For platform-mediated orders, policy must specify:
- accepted fulfilment methods;
- delivery or pickup evidence;
- estimated date and delay handling;
- cancellation eligibility;
- damaged/not-as-described/non-delivery claims;
- return windows and exceptions;
- seller response deadlines;
- buyer response deadlines;
- evidence submission and retention;
- partial/full refund decision rules;
- appeal path and independent review;
- when funds can be released to seller;
- support escalation and service availability.

Do not advertise “buyer protection” until funds flow, dispute staffing, response times and refund provider capability are operational. For classified-only listings, clearly state that payment and fulfilment are arranged independently.

## 13. Reviews, ratings and seller reputation

- Only eligible completed transactions may create verified-purchase reviews.
- One review per eligible order, with policy for amendments and seller response.
- Do not sell or reward positive reviews.
- Detect duplicate, coordinated, retaliatory and incentivized abuse.
- Allow reporting and moderation, with evidence and appeal.
- Separate moderation removal from financial/order state.
- Show sample size and recency; avoid misleading aggregate ratings from very few reviews.
- Do not expose private buyer identity or transaction details.

## 14. Promoted listings and advertising

Promoted listings are a separate paid campaign product:
- campaign owner and advertiser verification;
- listing/campaign eligibility and policy review;
- start/end schedule, budget, bid or fixed fee, placement and frequency cap;
- explicit sponsored label in every placement;
- audience selection with privacy-preserving, non-sensitive criteria;
- user consent and preference handling where required;
- impression/click accounting with bot/fraud filtering;
- billing and refund policy;
- campaign pause/reject/appeal workflow;
- advertiser dashboard and immutable billing records.

No paid campaign may override prohibited-content moderation or conceal its sponsored status. Advertising revenue, seller proceeds, Gold and game rewards remain separate financial domains.

## 15. Reporting, moderation and seller enforcement

Report reasons include prohibited goods, fraud/scam, counterfeit, misleading description, harassment, unsafe media, privacy exposure and suspicious payment behavior.

Moderation lifecycle:
- report submitted;
- evidence safely retained;
- triage and severity assignment;
- listing visibility action where policy permits;
- seller notification with reason code;
- review decision;
- appeal and second-person review for high-impact actions;
- final resolution and audit.

Possible actions: request edits, restrict listing, remove listing, pause seller, suspend seller, freeze pending payout where legally/provider permitted, preserve evidence and refer to appropriate support/legal process. Financial freezes require strict authority and documented legal/provider basis; moderators must not arbitrarily seize funds.

Every privileged action records actor, role, scope, reason, target, timestamp, before/after state and appeal reference. Staff access is least-privilege and reviewed periodically.

## 16. Support and dispute operations

Support console requirements:
- order/listing/seller lookup with privacy-scoped access;
- case ownership and SLA;
- evidence timeline and immutable event references;
- buyer/seller communications;
- escalation and appeal;
- refund request workflow;
- no direct editable wallet balance;
- dual control for financial adjustment and exceptional refund;
- read-only finance reconciliation view;
- export/access audit and retention.

A support agent must not be able to both request and approve a high-risk financial adjustment. Admin status is not a substitute for role-scoped permissions.

## 17. Proposed data ownership

| Domain | Canonical writer (target) | Client responsibility |
|---|---|---|
| Seller account/status | One selected backend authority | Draft form/cache only |
| Listings and moderation | Same backend authority | Editor drafts/cache |
| Search index | Derived from canonical listings | Query/cache |
| Enquiries | Existing authorized messaging service | Local optimistic UI/outbox |
| Orders | Backend order service | Display/cache only |
| Payment attempts | Server + verified provider | Checkout navigation only |
| Ledger/refunds/payouts | One canonical financial service | Never authoritative |
| Media grants | Authorized backend/storage service | Temporary upload/download |
| Reviews | Backend order/review service | Draft and display |
| Campaigns/billing | Advertising service + financial ledger | Campaign editor draft |
| Reports/disputes | Moderation/support service | Submit and display status |
| Metrics | Derived analytics pipeline | No client-trusted totals |

Do not split one money domain between PHP, Supabase and Flutter. The canonical writer must be explicitly selected before schema or implementation. Existing separate PHP/Supabase/Flutter records are not automatically merged.

## 18. Proposed API domains (not existing endpoint claims)

Candidate versioned routes, subject to identity and backend review:
- `GET /v1/marketplace/categories`
- `GET /v1/marketplace/listings` — public approved search, cursor pagination
- `GET /v1/marketplace/listings/{id}`
- `POST /v1/seller/onboarding`
- `GET/PATCH /v1/seller/profile`
- `POST /v1/seller/listings`
- `PATCH /v1/seller/listings/{id}` — version/ownership check
- `POST /v1/seller/listings/{id}/submit`
- `POST /v1/marketplace/listings/{id}/enquiries` — authorize existing Messaging handoff
- `POST /v1/orders` — only if mediated transactions approved
- `GET /v1/orders/{id}`
- `POST /v1/orders/{id}/cancel`
- `POST /v1/orders/{id}/disputes`
- `POST /v1/orders/{id}/refund-requests`
- `POST /v1/payments/provider-webhook` — signature verified, idempotent
- `GET /v1/seller/orders`
- `GET/PATCH /v1/seller/campaigns`
- `POST /v1/marketplace/reports`
- `GET /v1/support/cases/{id}`

Every endpoint requires request/response schema, PHP session policy, object-level authorization, rate limits, idempotency, error taxonomy, audit and retention before implementation.

## 19. UX and accessibility requirements

- Preserve current navigation and visual identity (red/white/gold); do not add a competing top-level navigation item without separate approval.
- The marketplace entry point and ad-center destination must use existing approved product architecture.
- Clear distinction between classified enquiry and platform-mediated order.
- Show seller status and verification scope truthfully.
- Listing editor has save-draft, validation, preview, submit, changes-requested and appeal states.
- Search includes filters, sort, sponsored labels, pagination and offline/stale states.
- Order screen shows immutable price breakdown, payment state, fulfilment, cancellation/refund/dispute status.
- Never show “paid”, “verified”, “protected” or “delivered” based only on optimistic UI.
- Support Persian RTL, mixed-script text, dynamic text scaling, TalkBack, contrast, keyboard focus, reduced motion and small screens.
- Provide safe empty/loading/error/offline/permission states; do not fabricate listings, seller ratings or inventory.

## 20. Delivery sequence and dependencies

| Sequence | Work package | Hard dependency |
|---|---|---|
| MKT-0 | Product model decision: classified-only vs platform-mediated | Owner + legal/business scope |
| MKT-1 | Canonical identity and seller eligibility | WP-00/WP-01 |
| MKT-2 | Data ownership and jurisdiction/privacy review | Canonical writer decision |
| MKT-3 | Listing schema, category policy and moderation | MKT-0/2 |
| MKT-4 | Seller onboarding and verification | Provider/process selected |
| MKT-5 | Listing/media workflow and search | Storage, scanning and moderation ready |
| MKT-6 | Enquiry handoff to existing Messaging | WP-15 authorization and session gates |
| MKT-7 | Order/payment/ledger/refund | Legal, merchant, provider and WP-05 gates |
| MKT-8 | Fulfilment, disputes, payout and support | Operational staffing and provider capabilities |
| MKT-9 | Promoted listings and advertiser billing | Ad policy, consent and ledger |
| MKT-10 | Analytics, fraud controls and staged rollout | Observability, incident and rollback readiness |

Classified-only MVP and full platform-mediated commerce are separate release scopes. Do not implement payment/order UI until MKT-7 through MKT-8 are approved.

## 21. Verification matrix after separate authorization

No tests or live transactions are performed in this WP. Future authorized verification must include:
- unauthorized seller cannot edit another seller's listing;
- unapproved/expired/removed listing never appears in public search;
- prohibited category/content is blocked before publication;
- media remains private until scan/moderation succeeds;
- concurrent edits are detected using listing version;
- cursor pagination has stable order and no duplicates;
- sponsored results are always labelled;
- enquiries respect block, membership and rate-limit rules;
- order total is server-calculated and immutable;
- duplicate checkout/webhook produces one financial posting;
- client redirect cannot mark an order paid;
- invalid webhook signature is rejected;
- refunds create reversal entries and reconcile to provider;
- local Gold cannot authorize real-world payment or seller payout;
- staff actions enforce least privilege and immutable audit;
- disputes have evidence, deadlines, appeals and dual-control financial decisions;
- account deletion/export and retention policies are enforced;
- UI truthfully distinguishes classified contact from protected checkout.

No criterion is marked passed.

## 22. Stop/go gates

- **G0:** product scope selected (classified-only or platform-mediated).
- **G1:** launch jurisdiction, age/capacity, prohibited-category and seller eligibility policy approved.
- **G2:** canonical identity, seller and data ownership authority selected.
- **G3:** privacy, retention, media and verification-provider review approved.
- **G4:** listing schema, moderation rules and appeal process approved.
- **G5:** payment merchant/provider, licensing and app-store policy reviewed.
- **G6:** financial ledger, settlement, refund, tax and payout design approved.
- **G7:** dispute/support staffing and service commitments approved.
- **G8:** advertising labelling, consent and billing approved.
- **G9:** production infrastructure, observability, backup and incident runbooks ready.
- **G10:** implementation and test/runtime work separately authorized.

Any unchecked gate means documentation-only. No checkout, escrow, wallet transfer, payout, buyer-protection or seller-verification claim may be enabled.

## 23. Reconciled source contracts

- `docs/MARKETPLACE_GOLD_PAYMENTS_REWARDS_AND_ADVERTISING_DELIVERY_BLUEPRINT.md`
- `docs/WP05_GOLD_WALLET_STORE_PURCHASES_REWARDS_AND_ADVERTISING_DELIVERY_SEQUENCE.md`
- `docs/ADMINISTRATION_SUPPORT_MODERATION_AND_OPERATIONS_CONSOLE_BLUEPRINT.md`
- `docs/SECURITY_PRIVACY_TRUST_AND_SAFETY_OPERATIONS_CONTRACT.md`
- `docs/INFRASTRUCTURE_DEPLOYMENT_OBSERVABILITY_BACKUP_AND_RECOVERY_CONTRACT.md`
- `docs/WP15_MESSAGING_LIFECYCLE_OFFLINE_DELIVERY_AND_SYNC_CONTRACT.md`
- `docs/WP16_NOTIFICATIONS_REALTIME_DEVICE_AND_CALL_ARCHITECTURE.md`

## 24. Explicit non-actions

Documentation-only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, migration, Auth, RLS, Storage, payment provider, merchant account, secret, seller, listing, order, payment, refund, wallet, Gold balance, campaign, report, staff role, workflow or production setting was changed. No actual user, seller or buyer data was read. No payment or external transaction was initiated. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.
