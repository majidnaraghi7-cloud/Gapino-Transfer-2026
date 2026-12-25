# Gapino Monetization & Sponsorship Plan

## Product principles
- Keep core play and ordinary progression free.
- Never sell competitive advantage, score boosts in ranked competition, or paid entry into prize contests.
- Clearly label every paid placement as an advertisement, sponsored content, or partner promotion.
- Sponsors cannot influence answers, match outcomes, moderation decisions, or rankings.
- No manipulative ad timing, deceptive close controls, or forced ad views to continue a game.

## Advertising placements
1. Opt-in rewarded ads: the user chooses to watch; rewards are modest, clearly stated, and limited to non-competitive cosmetics or non-ranked convenience. Grant only after provider-confirmed completion.
2. Banner placements: optional, low-density placements in suitable non-game areas. Never cover navigation, text, controls, or accessibility elements.
3. Interstitial placements: only at natural transitions, with conservative frequency caps. Never during a question, match, message composition, or active interaction.
4. Ad-free option: a future subscription or one-time entitlement may remove eligible ads; core safety and essential app functions remain available.

## Sponsorships and partner campaigns
- Support clearly marked sponsor cards, sponsored game seasons, and time-limited partner campaigns.
- Each campaign needs an owner, approval status, start/end dates, placement list, destination, disclosure label, and frequency cap.
- Sponsorship must not buy score, leaderboard placement, user data, or editorial control.
- Provide a report/block route for misleading or unsuitable promotions.
- Review sponsor category and creative before publishing.

## Audience safety and privacy
- Determine the app's intended age rating and audience before selecting an ad provider or enabling personalized advertising.
- Use age-appropriate inventory and applicable consent/privacy settings; disable personalized targeting where required.
- Exclude unsuitable categories such as gambling, alcohol, tobacco/nicotine, adult content, and deceptive financial promotions.
- Do not collect sensitive personal data for ad targeting. Prefer aggregate campaign reporting.
- Provide clear privacy disclosures and a way to manage consent/preferences where legally required.

## Technical architecture to prepare
Keep monetization provider-neutral until a provider and business account are selected:
- AdService: initialize provider, request eligible placements, show opt-in rewarded ads, and report provider-confirmed completion.
- AdPlacement: stable placement identifiers such as home_banner, games_transition, and rewarded_cosmetic.
- SponsorCampaign: campaign ID, sponsor name, disclosure text, creative reference, destination, dates, status, placements, and frequency cap.
- MonetizationSettings: remote enable/disable flags, placement availability, frequency caps, and age/privacy configuration.
- RewardLedger: idempotent reward records; never trust a client-only callback as proof of payment or grant valuable balances from an unverified event.
- Keep provider keys and secrets out of the source repository. Use secure build configuration and server-side verification for rewards.

## Rollout sequence
1. Finish core app and game experience without ad dependencies.
2. Confirm target audience, store requirements, privacy disclosures, and provider eligibility.
3. Create the publisher account and configure approved app/placement IDs.
4. Implement one opt-in rewarded placement first, with server-side verification where supported.
5. Add limited banners and transition ads only after frequency and usability review.
6. Launch sponsor campaign management after an approval workflow and reporting are available.

## Current implementation status
- The in-app Ad Center is currently a local preview/request-form demonstration. Submitting its preview does not send an order to a server.
- The displayed time-slot multiplier is illustrative only; no approved base tariff, payment flow, or live inventory is configured.
- No ad network, publisher account, sponsor, backend verification service, or live campaign is connected or active.
- Gold balance and cosmetic ownership are currently stored locally in app preferences; they are not yet a server-authoritative wallet.

This document is the product and engineering plan, not evidence of an active commercial integration.