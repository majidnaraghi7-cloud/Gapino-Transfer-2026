# Anti-abuse, account integrity and appeals contract

**Status:** branch source audit and design contract only. No account, Auth setting, live database, risk score, report, wallet or moderation record was changed.

## 1. Confirmed branch baseline

- `SupabaseAuthService` exposes phone OTP request and verification. The reviewed client method normalizes the phone and validates a six-digit OTP format; client validation is not a server-side abuse boundary.
- `SupabaseAccountService.submitReport` inserts directly into `reports`, sending `reporter_id` from the current client session along with client-supplied target attributes. It validates allowed target types and input lengths, but that does not establish server-side authorization, rate limiting or duplicate suppression.
- Existing report/moderation contracts already require reporter identity derived from `auth.uid()`, server-side target validation, duplicate/rate limits, staff-only moderation transitions and audit.
- Existing account lifecycle contract records no reviewed client/service method for account deletion, data export or global session revocation.
- No authoritative complete deployed Supabase migration chain or server RPC bodies are available in this branch snapshot. Actual Auth provider limits, edge/WAF limits, RLS, server risk controls and legacy PHP behavior remain unverified.
- These are repository observations, not proof that production has been attacked or that a specific deployed control is absent.

## 2. Threat model and principles

Protect users and platform integrity against:
- scripted OTP requests, verification guessing and account enumeration;
- automated account creation and coordinated multi-account reward abuse;
- spam, repeated unsolicited messages, harassment and mass reporting;
- reward/Gold farming, referral manipulation, fake engagement and transfer laundering;
- credential/session compromise, account takeover and malicious automation;
- false positives, malicious reports, mistaken restrictions and moderator abuse.

Principles:
1. Server-side enforcement is authoritative; client checks are usability only.
2. Use layered signals and progressive friction; never treat one weak signal as proof of fraud.
3. Minimize collection. Do not build invasive persistent device fingerprints, scrape contacts, collect unrelated location, or infer sensitive traits.
4. Do not use disability, language, ethnicity, religion, political views, health, or other sensitive traits as risk features.
5. Provide understandable notices, safe recovery and a meaningful appeal route.
6. Separate abuse prevention from advertising/engagement profiling.
7. Keep financial and moderation decisions attributable, reviewable and auditable.

## 3. OTP and authentication abuse controls

- Configure and verify provider/server limits for OTP sends per phone, IP/network range, account, destination region and rolling time window, with cooldowns and escalating friction.
- Apply resend cooldown and generic responses so callers cannot enumerate registered phone numbers.
- Enforce attempt limits and short-lived verification challenges server-side; expire and invalidate challenges after success or policy-defined failure threshold.
- Protect provider spend and delivery channels with global budget alarms, anomaly alerts and emergency circuit breakers.
- Avoid logging raw OTPs, access/refresh tokens, full phone numbers or authentication secrets. Use redacted identifiers and restricted security-event access.
- Provide safe recovery for a user who loses access to a phone; do not let a caller silently replace an account's verified phone using only a client-provided value.
- Reconcile Supabase Auth provider configuration and any legacy PHP/JWT path before changing limits.

## 4. Multi-account and reward-abuse controls

- Reward eligibility, referral qualification, campaign limits and issuance amount are computed by trusted server code, never by client flags.
- Apply per-account and campaign caps, time windows, referral graph checks where justified, and velocity limits to issuance and redemption.
- Detect suspicious coordination using minimized, short-retention operational signals such as repeated high-rate actions, campaign timing patterns and confirmed abuse history. Do not equate shared networks, shared household devices or public Wi-Fi with fraud.
- Do not automatically deny rewards solely because multiple accounts share an IP, device model, network or household. These signals may trigger a review or additional verification only when combined with independent evidence.
- Bind every claim/referral operation to authenticated actor, campaign version, canonical payload and durable idempotency key. Enforce uniqueness and atomic ledger credit in the database.
- Define a clear policy for legitimate shared devices, family members and accessibility tools so they are not treated as inherently suspicious.
- Make restrictions proportionate: cooldown or additional verification first; reserve suspension for high-confidence abuse or urgent safety cases.

## 5. Spam, messaging and report integrity

- Enforce server-side per-account and per-recipient message limits, burst controls, new-account quotas and block-aware delivery rules.
- Prevent repeated identical unsolicited messages and mass invitation/follow actions; offer recipient controls and easy block/report.
- Do not let users evade blocks by creating new conversation paths or group/channel membership routes.
- Replace direct client report inserts with an authenticated server operation deriving reporter from `auth.uid()`.
- Validate report target and visibility server-side; suppress duplicate reports using documented policy keys and rate windows.
- Prevent report brigading from automatically determining enforcement. A report is a signal, not a finding.
- Keep reporter identity and evidence private; avoid disclosing whether a private target exists to an unauthorized reporter.
- Store moderation state transitions, reviewer identity, reason codes and evidence access in a restricted append-only audit trail.

## 6. Risk decision model

Use a transparent tiered response:
- **Normal:** allow ordinary use.
- **Low confidence anomaly:** apply a short cooldown or request a fresh OTP/step-up verification.
- **Repeated policy-limit event:** temporarily limit only the affected action (for example OTP resend, messaging burst, or reward claim).
- **High-confidence account compromise or coordinated abuse:** temporarily protect the account, revoke affected sessions where supported, preserve evidence and route to trained review.
- **Confirmed severe abuse:** apply proportionate account enforcement under published rules, with appeal and audit.

Every automated decision must record policy version, event category, confidence band, action, expiry and appeal status. Do not expose exact detection thresholds or internal signals in user-facing errors. User notices should still explain the policy category and next recovery step.

## 7. Appeals, recovery and false-positive handling

- Provide a visible appeal route for restrictions, reward denials and account recovery decisions.
- Give a case reference, submission receipt, expected response window and status view.
- Keep appeal review separate from the original automated decision where practical; require human review for consequential or prolonged restrictions.
- Allow users to submit relevant context without demanding excessive personal documents.
- Do not disclose reporter identity, private moderation notes, internal detection thresholds or another user's data.
- Record reviewer actions, reason codes, evidence access and outcome. Prevent reviewers from editing or deleting the audit trail.
- Restore access and reverse erroneous restrictions promptly; reconcile missed legitimate reward/financial effects through explicit audited compensating entries.
- Define escalation for account takeover, lost phone, compromised email and inaccessible second factor.

## 8. Privacy, retention and safeguards for younger users

- Publish clear rules for account integrity, messaging limits, reward eligibility and appeals.
- Apply age-appropriate defaults and stronger anti-contact/spam protections for younger users; do not expose their phone, precise location or sensitive profile information to other users.
- Do not create public “risk scores” or labels for users.
- Retain security events only for a documented, proportionate period; restrict access, encrypt at rest and delete or aggregate data after expiry unless a documented legal/security hold applies.
- Separate financial ledger retention from behavioral telemetry retention.
- Provide access/deletion workflows consistent with legal retention requirements and the account lifecycle contract.

## 9. Operations and incident response

- Define ownership and on-call escalation for OTP cost spikes, account takeover waves, report brigading, reward abuse and wallet anomalies.
- Alert on unusual rates and provider spend without exposing secrets in logs.
- Maintain a kill switch for high-risk features (reward campaigns, referral issuance, transfers, bulk messaging) that does not corrupt existing ledger state.
- Keep an incident timeline, evidence preservation policy, user communications and post-incident review.
- Reconcile legacy and Supabase authorities so one action cannot bypass controls through a parallel endpoint.

## 10. Acceptance scenarios (not run)

- OTP resend and verification attempts are throttled server-side across repeated requests.
- Auth responses do not reveal whether a phone is registered.
- Shared household/network use alone does not cause an automatic ban.
- Repeated account creation cannot multiply one-time campaign rewards.
- Same reward request replay cannot credit twice; fresh request IDs cannot bypass campaign limits.
- Report spam and coordinated report brigading do not automatically trigger enforcement.
- A blocked recipient cannot be contacted through alternate direct-message entry points.
- New accounts cannot send high-volume unsolicited messages.
- Risk controls do not use sensitive personal traits or invasive persistent device fingerprints.
- An erroneous restriction can be appealed, reviewed, reversed and audited.
- Session revocation after confirmed compromise is scoped and verified against actual Auth semantics.
- Security logs contain no OTPs, bearer tokens or unnecessary raw personal identifiers.
- Abuse limits remain effective across legacy and Supabase endpoints.

## 11. Explicit non-claims

No anti-abuse detector, risk score, OTP setting, rate limit, moderation policy, RPC, RLS policy, account, report, wallet balance, reward or live setting was changed. No scanner, tests, Flutter analysis, app execution, CI dispatch, build, deployment or merge was performed.
