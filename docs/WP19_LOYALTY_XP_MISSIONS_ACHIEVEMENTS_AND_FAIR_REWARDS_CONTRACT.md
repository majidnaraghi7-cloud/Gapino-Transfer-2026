# Gapino — WP-19 Loyalty Club, XP, Missions, Achievements and Fair Rewards Contract

Date: 2026-12-26
Branch: `design/no-ci-completion`
Status: documentation-only product and architecture contract.

## 1. Purpose and scope

WP-19 defines a unified loyalty and achievement system for Gapino: user levels, experience points (XP), badges, daily/weekly missions, streaks, leaderboards, reward claims and a transparent loyalty club.

The system is intended to recognize meaningful participation, learning, creativity, community contribution and safe use. It must not encourage compulsive engagement, excessive screen time, spending, gambling-like mechanics or unsafe competition.

This is a target design, not a claim that a server-authoritative loyalty platform is already deployed. Existing game score, local coin/Gold state, achievement badges and progress must not be silently relabelled as XP or a unified loyalty ledger.

Existing app navigation and approved placements remain unchanged. Messaging and YOU & ME retain their current positions. No new primary navigation item is introduced by this document.

## 2. Current source evidence

Fresh read-only source snapshots:
- `lib/main.dart`: SHA `b6c1fdc7c77aa4d29f4c82dfc4b240d786eed109`, 3,736 lines.
- `lib/games/mind_arena.dart`: SHA `fa07443915b5e58c926fbaa2964e84875adf77a5`, 1,309 lines.

Static observations from the inspected source:
- `GameProgress` stores game-specific played count, total/best scores, perfect rounds, streak and stage checkpoints.
- `GameScore` includes local `gapino_coins`, `gapino_total_score`, `gapino_best_score`, Gold history, equipped badge and unlocked achievement badge state in SharedPreferences.
- Existing achievement badges are derived from game activity thresholds and saved locally.
- Game completion calls `recordGame`; a local coin reward is currently derived from points in that local flow.
- Mind Room and Brain Arena code includes local score/streak calculations and a simulated computer opponent; it does not prove a trusted global competitive ranking.
- Previous WP-06/WP-05 contracts distinguish game score/progression from Gold and require server validation for authoritative rewards. They also document local progress and unresolved canonical wallet ownership.

These are static repository observations only. They do not prove account-synced progress, server XP, daily missions, a live leaderboard, payout, or production reward delivery.

## 3. Core vocabulary — never conflate balances

| Measure | Meaning | Authority (target) | Transferable? |
|---|---|---|---|
| Session score | Result of one game round/session | Game session record | No |
| Best score | Personal best under a defined game/version | Game progression service | No |
| Cumulative game points | Sum under an explicit scoring definition | Game progression service | No |
| XP | Non-monetary account experience used for levels | Loyalty service | No |
| Level | Derived band from eligible XP | Loyalty service | No |
| Streak | Count of qualifying periods under published rules | Loyalty service | No |
| Badge | Achievement/identity decoration | Achievement service | No |
| Gold | Virtual product currency governed by WP-05 | One canonical financial/entitlement authority | No peer transfer in this WP |
| Cash payment | Real-money purchase/payment | Approved payment provider and financial ledger | Per legal/provider rules |
| Seller proceeds | Payable amount to eligible sellers | Marketplace financial service | Per settlement rules |
| Ad credit | Advertiser campaign budget | Advertising ledger | No cross-domain conversion |

XP is not money, Gold, a discount balance or a promise of financial value. Levels and badges cannot be redeemed for cash. No peer-to-peer transfer, exchange, withdrawal or conversion is included.

## 4. Loyalty club experience

The loyalty area may be surfaced within the existing Gold and rewards destination or other already-approved product surfaces; it must not alter the approved primary navigation without separate approval.

Suggested sections:
- My level and XP history;
- earned and locked badges with transparent criteria;
- available daily/weekly missions;
- learning and community milestones;
- reward catalogue/claim history, only for approved rewards;
- optional leaderboard;
- privacy and notification controls;
- rules, eligibility and dispute/support entry.

The interface must show:
- what action qualifies;
- the exact reward type and amount;
- when progress is credited;
- any cap, expiry or eligibility rule;
- whether a reward is XP, badge, cosmetic entitlement or Gold;
- whether the reward is pending, confirmed, unavailable or reversed;
- why a mission is not available, without exposing sensitive risk signals.

No fake countdown, fabricated scarcity, hidden odds or misleading “almost won” language.

## 5. XP rules and level progression

### 5.1 XP earning

Potential qualifying actions, subject to owner approval:
- completing a learning/game session with valid server-recognized completion;
- finishing a tutorial or optional skill challenge;
- completing an accessibility or account-security education task;
- contributing a community post that passes the applicable quality/safety rules;
- receiving a legitimate verified contribution acknowledgement;
- completing an optional profile setup step without requiring sensitive personal data.

Do not award XP for:
- raw time spent or repeated app opens;
- sending large volumes of messages;
- adding contacts or exposing a phone book;
- following/unfollowing repeatedly;
- spam, self-referrals, duplicate accounts or coordinated manipulation;
- spending money, buying Gold or viewing ads as the sole qualifying action;
- prohibited, harmful or age-inappropriate activity.

### 5.2 Level formula

- XP is an integer, non-negative and server-authoritative for account-linked rewards.
- Level thresholds are versioned configuration, not hardcoded across screens.
- Thresholds should be monotonic and published in advance.
- Level is derived from lifetime eligible XP or another explicitly selected non-decreasing progression measure.
- Reversals of fraudulent XP are recorded as correction entries; no silent history rewrite.
- Avoid an unbounded inflation curve; model progression caps and review cadence before launch.
- XP never expires unless a clearly disclosed policy is approved; do not use expiry to pressure daily engagement.

A candidate threshold curve must be evaluated using simulated distributions before any production configuration. No numeric level curve is asserted by this contract.

## 6. Mission catalogue and lifecycle

### 6.1 Mission categories

- Learning: complete a selected lesson or question set.
- Game practice: finish an eligible session, with reasonable daily cap.
- Creativity: submit a contribution that meets community rules.
- Community: constructive, non-spam contribution with moderation safeguards.
- Safety and account care: review privacy/security guidance or complete supported account-protection steps.
- Optional exploration: visit a feature without requiring purchase, contact upload or sensitive permission.

Missions must not require:
- spending real money or purchasing Gold;
- watching ads as a condition for essential access;
- sharing private information or contact lists;
- repeated messaging/following/engagement spam;
- unsafe physical challenges, sleep disruption or excessive screen time;
- gambling, random paid rewards or loot boxes.

### 6.2 Mission states

```mermaid
stateDiagram-v2
  [*] --> Scheduled
  Scheduled --> Available: period begins and eligibility passes
  Available --> InProgress: qualifying event
  InProgress --> CompletedPending: target reached
  CompletedPending --> Credited: server validation succeeds
  CompletedPending --> Rejected: invalid/abusive event
  Available --> Expired: period ends
  InProgress --> Expired: period ends
  Credited --> Reversed: confirmed fraud/correction policy
  Rejected --> Appealed: user appeal
  Appealed --> Credited: appeal accepted
  Appealed --> Rejected: appeal denied
```

All transitions must be idempotent and attributable. Client progress indicators are provisional until server validation. Mission definitions are versioned; changing a target mid-period must not retroactively invalidate an in-progress mission without a documented migration/compensation rule.

### 6.3 Daily and weekly cadence

- Daily/weekly windows use a clearly disclosed timezone rule.
- Default to account-selected or region-appropriate timezone with a stable server interpretation.
- Avoid reset times designed to induce late-night use.
- Provide a small, sustainable mission set; completion of every mission must not be necessary to retain ordinary account features.
- Allow users to mute mission reminders.
- No streak loss shame, threatening language or punitive loss of earned XP.
- Grace/recovery rules must be explicit and consistent; do not sell streak repair.

## 7. Streaks and healthy engagement

- A streak records qualifying periods, not minutes or app-open count.
- One qualifying action per period is sufficient where a streak is offered.
- No push notification should pressure a user to return to preserve a streak.
- Users can hide streak display or disable reminders.
- No streak freeze purchase, paid recovery, random streak multiplier or loss of previously earned rewards.
- Breaks are normal; missed periods do not reduce level or previously earned XP.
- Leaderboards must not reward excessive daily activity or screen time.

## 8. Badges and achievements

Badge categories:
- learning milestones;
- game skill milestones;
- creative contribution;
- constructive community participation;
- accessibility/quality milestones;
- account-care/security milestones.

Each badge definition includes:
- stable ID and version;
- public name and accessible description;
- exact qualifying condition;
- eligible source event;
- whether it is public/private by default;
- issue timestamp and evidence reference;
- revocation/correction rule;
- icon/asset and accessible text alternative.

Badges must not imply professional certification, official verification, financial status, health status or sensitive identity. A badge can be hidden from public profile. Avoid badges for contact count, message volume, follower count or spending.

## 9. Rewards and catalogue boundaries

Permitted reward concepts, subject to WP-05:
- non-transferable cosmetic entitlement;
- profile decoration or theme item;
- a clearly defined XP milestone badge;
- optional Gold grant only after canonical ledger authority, budget, anti-fraud and server validation are approved.

Rules:
- No random paid reward, loot box, paid spin or chance-based prize.
- No reward should be marketed as cash or guaranteed monetary value.
- No reward for buying, gambling, excessive engagement or ad viewing alone.
- No Gold issuance from client-side calculations.
- Reward availability, eligibility, caps and expiry must be disclosed.
- Do not use XP as a payment method.
- If a reward has real-world value, it requires separate legal, tax, age and fulfillment review and is out of scope here.

## 10. Reward issuance and ledger consistency

Every reward grant must have:
- unique grant ID;
- account ID resolved through canonical identity;
- source event and mission/achievement ID;
- rule/configuration version;
- reward type and exact amount/item;
- idempotency key;
- validation status;
- created/confirmed/reversed timestamps;
- audit and correction reason.

For Gold grants, WP-05 rules apply:
- one canonical financial writer;
- append-only ledger;
- integer units;
- atomic transaction;
- idempotent grant key;
- concurrency-safe balance update;
- reconciliation and reversal entries;
- no local SharedPreferences balance as authority.

For cosmetic entitlements, the entitlement service owns grant state. Replaying a mission completion or retrying an API call must not create duplicate items or Gold.

## 11. Anti-cheat and abuse prevention

- Validate eligible event origin and account ownership server-side.
- Reject impossible score/time/sequence combinations according to versioned game rules.
- Distinguish practice/simulated opponent sessions from verified competitive sessions.
- Do not accept client-supplied XP totals, Gold totals, mission completion flags or leaderboard ranks.
- Use session IDs, nonce/idempotency keys and replay protection.
- Apply velocity and anomaly checks with human-review/appeal safeguards.
- Avoid device fingerprinting or invasive collection as a default anti-cheat method.
- Prevent multi-account referral loops, scripted event farming, duplicate claims and collusive activity.
- Keep fraud signals private; provide a clear generic outcome and appeal path.
- Corrections are append-only and auditable; do not silently erase legitimate history.
- Do not automatically confiscate unrelated Gold or seller proceeds based solely on a mission anomaly.

## 12. Leaderboards and privacy

Leaderboards are optional and must be privacy-preserving:
- opt-in participation;
- default display name can be pseudonymous;
- hide exact profile identifiers and contact data;
- allow private participation or no leaderboard;
- separate game-specific scoreboards from XP/loyalty levels;
- separate friends/community/seasonal boards with explicit audience;
- minimum cohort size for aggregate lists;
- block and privacy preferences apply;
- no precise location leaderboard;
- no public display of streaks, mission history or spend;
- no ranking by message volume, app time or spending;
- season reset affects only seasonal score, never lifetime XP or earned badges.

A user can leave a leaderboard without losing XP, badges or ordinary access. No automatic enrollment.

## 13. Notifications and reminders

- Mission reminders are opt-in and independently configurable.
- Distinguish in-app preference, Android OS permission and server push registration.
- No repeated nagging, countdown pressure or shame copy.
- Respect quiet hours and notification limits.
- Do not reveal private mission or account information on lock-screen previews by default.
- Notification delivery is informational; failure to receive a reminder never invalidates earned progress.
- Use WP-16 device lifecycle and notification consent contract.

## 14. Administration and content governance

Staff console requirements:
- mission definition/version management;
- start/end schedule and audience eligibility;
- XP/reward caps and budget;
- approval workflow with separation of duties;
- audit trail for rule changes;
- reward issuance/reversal review;
- leaderboard abuse reports;
- user appeals and support cases;
- aggregate fraud/quality metrics;
- emergency pause/kill switch.

No staff member should be able to create a mission, approve it and reconcile its financial rewards alone. Financial grants and corrections require dual control where material. Admin role alone is not sufficient permission.

## 15. Proposed data model (conceptual only)

Potential entities:
- `loyalty_accounts`: canonical account reference, lifetime XP summary, level version, status.
- `xp_ledger_entries`: append-only integer XP grants/reversals, source event, idempotency key.
- `level_definitions`: versioned threshold configuration.
- `mission_definitions`: type, version, target, period, eligibility and reward terms.
- `mission_assignments`: account, mission version, period window, state and progress.
- `mission_events`: validated source event references and idempotency.
- `achievement_definitions`: badge metadata and criteria version.
- `achievement_awards`: account, badge version, evidence and visibility.
- `reward_grants`: typed reward, source, state and idempotency.
- `leaderboard_seasons`: scope, start/end, scoring definition and visibility.
- `leaderboard_entries`: pseudonymous account reference, score and consent state.
- `loyalty_preferences`: reminder, public badge and leaderboard controls.
- `loyalty_audit_events`: staff/configuration/correction actions.

All account IDs must use the selected canonical identity authority. Do not duplicate XP, Gold or achievement ownership across PHP, Supabase and Flutter.

## 16. Proposed API domains (not existing endpoint claims)

Candidate routes, subject to WP-00/WP-01 and ownership decisions:
- `GET /v1/loyalty/me`
- `GET /v1/loyalty/xp-history`
- `GET /v1/loyalty/levels`
- `GET /v1/loyalty/missions`
- `GET /v1/loyalty/missions/{id}`
- `POST /v1/loyalty/missions/{id}/claim` — server validates source event
- `GET /v1/loyalty/achievements`
- `GET/PATCH /v1/loyalty/preferences`
- `GET /v1/leaderboards/{scope}` — opt-in/authorized view
- `PUT/DELETE /v1/leaderboards/{scope}/participation`
- `GET /v1/rewards/catalogue`
- `POST /v1/rewards/{id}/claim` — only if reward is claimable and authorized
- `POST /v1/support/loyalty-appeals`
- Admin-only versioned mission/level/reward configuration routes.

All routes require authenticated account ownership, authorization, idempotency, rate limits, typed errors, audit and retention rules.

## 17. UX and accessibility

- Preserve red/white/gold identity and existing approved navigation.
- Clearly label XP, score, Gold and reward type; never use one generic “coin” label for all.
- Provide visible mission rules, caps, progress and claim state.
- Support RTL Persian text, mixed-script numbers, dynamic text, TalkBack and reduced motion.
- Avoid flashing reward effects and excessive celebratory animation; respect reduced-motion preference.
- No punitive red warning for missed streaks or incomplete optional missions.
- Provide loading, empty, offline, stale, unavailable and error states.
- If offline, show local practice progress as pending/unverified where appropriate; do not claim server reward credited.
- Avoid displaying fake leaderboard entries, fake counts or sample rewards as live data.

## 18. Delivery sequence and dependencies

| Order | Work package | Dependency |
|---|---|---|
| LOY-0 | Approve reward philosophy and non-monetary scope | Product owner |
| LOY-1 | Canonical identity and XP ownership | WP-00/WP-01 |
| LOY-2 | Align game session semantics and score events | WP-06 |
| LOY-3 | XP ledger, level versioning and idempotency | LOY-1/2 |
| LOY-4 | Badge criteria and privacy defaults | Profile/privacy contract |
| LOY-5 | Mission catalogue and assignment lifecycle | LOY-1–3 |
| LOY-6 | Reward entitlement integration | WP-05 canonical ledger decision |
| LOY-7 | Optional leaderboards and consent | Privacy/anti-cheat gates |
| LOY-8 | Reminders and notification preferences | WP-16 |
| LOY-9 | Admin controls, audit, appeal and anti-fraud | Operations blueprint |
| LOY-10 | Accessibility, quality review and staged rollout | UX/release evidence |

Start with XP and badges as non-transferable, non-monetary recognition. Do not activate Gold grants or any reward with monetary value until WP-05 financial ownership and legal/provider gates pass.

## 19. Future verification matrix

No tests are run in this WP. After separate authorization, verify:
- client cannot mint XP, Gold, badges or mission completion;
- repeated claim and webhook/event replay produce one grant;
- XP, session score, best score and Gold remain separate in UI/API/storage;
- mission version changes do not silently invalidate active assignments;
- timezones and period boundaries are deterministic;
- missed streaks never remove earned XP or badges;
- spending/ad views/contact uploads are not required to complete missions;
- no chance-based paid rewards exist;
- private badges and leaderboard participation remain hidden;
- block/privacy controls apply to leaderboards and social achievement cards;
- simulated opponent sessions cannot enter verified competitive boards;
- corrections are append-only and auditable;
- staff separation of duties and dual-control policies are enforced;
- offline state never claims unverified rewards as credited;
- reminder opt-out and quiet hours are respected;
- accessibility and reduced-motion behavior meet the approved criteria.

No criterion is marked passed.

## 20. Stop/go gates

- **L0:** reward philosophy and allowed reward types approved.
- **L1:** canonical account and XP authority selected.
- **L2:** score/session definitions reconciled with WP-06.
- **L3:** XP and reward idempotency/correction model approved.
- **L4:** badge and leaderboard privacy approved.
- **L5:** mission eligibility, age/jurisdiction and safety policy approved.
- **L6:** Gold grant ownership and WP-05 ledger integration approved.
- **L7:** admin RBAC, audit, appeals and anti-fraud staffing ready.
- **L8:** notification consent and reminder limits approved.
- **L9:** accessibility and operational monitoring ready.
- **L10:** implementation/test/runtime work separately authorized.

Any unchecked gate means design-only. Do not activate real rewards, Gold grants, leaderboards or push reminders by implication.

## 21. Related contracts

- `docs/WP06_GAMES_PROGRESSION_COMPETITIVE_INTEGRITY_AND_REWARD_DELIVERY_SEQUENCE.md`
- `docs/WP05_GOLD_WALLET_STORE_PURCHASES_REWARDS_AND_ADVERTISING_DELIVERY_SEQUENCE.md`
- `docs/GAME_PROGRESS_AND_REWARD_STATIC_REVIEW.md`
- `docs/GAME_SCORE_SEMANTICS_AND_LEGACY_ROUTES_REVIEW.md`
- `docs/WP16_NOTIFICATIONS_REALTIME_DEVICE_AND_CALL_ARCHITECTURE.md`
- `docs/WP18_UNIFIED_SEARCH_DISCOVERY_RECOMMENDATIONS_AND_PERSONALIZATION_CONTRACT.md`

## 22. Explicit non-actions

Documentation-only. No Flutter/PHP source, asset, dependency, Android configuration, database schema/data, Auth, RLS, Storage, XP, Gold balance, reward, mission, badge, leaderboard, user progress, notification preference, provider, staff role, workflow or production setting was modified. No user/account/game data was read. No reward was issued and no payment or external transaction was initiated. No tests, Flutter analysis, app execution, PHP/Composer command, SQL operation, profiling, workflow dispatch, APK/AAB build, deployment or store submission was performed. The owner's hold remains active; `main` remains untouched.
