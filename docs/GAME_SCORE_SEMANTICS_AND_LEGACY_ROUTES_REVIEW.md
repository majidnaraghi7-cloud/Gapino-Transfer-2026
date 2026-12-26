# Game Score Semantics and Legacy Routes Review

Date: 2026-12-26
Branch: design/no-ci-completion
Source: lib/main.dart
Method: read-only source and call-site inspection. No tests or execution.

## Confirmed findings

### SCORE-01 — Global “best score” is cumulative total, not a best round
GameScore.add first increments total by points and then assigns best = total whenever total exceeds best. With non-negative rewards this makes best track the cumulative lifetime score, not the highest single-round result. The dashboard and profile label this value “بهترین رکورد”, and the badge_logic progress uses it as the 100-point criterion. This differs from the per-game GameProgress.best field, which is updated using max(current.best, points).
- Impact: the global best-record label and achievement threshold do not represent a best single-game score.
- Recommendation: either rename the global field and UI to “بیشترین امتیاز تجمعی” or store a distinct maximum single-session score and migrate the badge rule deliberately.
- Status: CONFIRMED SEMANTIC MISMATCH.

### SCORE-02 — Global games-played counter counts reward events
GameScore.add increments the global played counter every time it awards points. The method is called by the exposed KnowledgePage once at the end of a quiz, and also by legacy mini-game implementations at different granularities: WordForge awards once per correct word, MindMatrix once per completed level, and CodeBreaker once on success. Consequently the global “بازی‌ها” count is not consistently a count of completed game sessions. The inspected GamesPage separately records one session per completed round for Mind Room and Brain Arena through recordGame.
- Impact: the dashboard “بازی‌ها” counter and focus/streak badge progress can advance based on reward events or individual correct words rather than completed sessions.
- Recommendation: separate awardGold/awardPoints from recordCompletedSession; increment session counters only once per completed session with a stable session identifier.
- Status: CONFIRMED SEMANTIC MISMATCH.

### ROUTE-01 — Legacy mini-game implementations remain in source
CodeBreaker, MindMatrix, and WordForge classes remain defined in lib/main.dart and call GameScore.add. No constructor/call site for these three classes was found in the inspected file, so this review does not claim they are currently reachable from the visible navigation. KnowledgePage is reachable from DiscoveryPage and the Gold/rewards surface and also calls GameScore.add at match completion.
- Impact: obsolete implementations and shared reward hooks remain in the source; later re-exposure could silently affect global counters and Gold.
- Recommendation: inventory and remove or formally retain these legacy classes only after confirming approved product scope and checking every route; do not remove by guesswork.
- Status: CONFIRMED SOURCE PRESENCE; route reachability of the three legacy classes NOT ESTABLISHED.

## Positive checks
- Mind Room and Brain Arena each guard their end-of-round callback with a local _saved flag.
- Brain Arena's question-loading routine resets _saved to false for a newly prepared round.
- Per-game best score uses max(previous best, current round score), unlike the global aggregate field.

## Follow-up
1. Define separate data fields for total points, best session score, and completed sessions.
2. Make achievement requirements refer to the intended metric explicitly.
3. Introduce one idempotent completion boundary per session before issuing Gold or counting a completed game.
4. Decide whether legacy mini-games are retired or remain part of the approved scope.
5. Preserve the existing QA hold; add tests only after explicit authorization.

## Non-actions
- No source code was modified.
- No tests, Flutter analysis, app execution, APK build, GitHub Actions workflow, or database mutation was performed.