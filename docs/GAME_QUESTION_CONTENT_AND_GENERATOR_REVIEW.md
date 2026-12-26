# Game Question Content and Endless Generator Review

Date: 2026-12-26
Branch: design/no-ci-completion
Source: lib/games/mind_arena.dart
Method: read-only source inspection and arithmetic review. No tests or execution.

## Confirmed content issues

### CONTENT-01 — Contradictory explanation in authored Mind Room question
The stage 7 sequence question at source line 64 asks about 3, 8, 18, 38, 78, ?. The answer key 158 is consistent with the sequence rule next = previous × 2 + 2. However, the explanation first says “دو برابر و سپس ۲ واحد کم می‌شود؟” (subtract 2), then each worked step and the answer use +۲.
- Impact: the displayed explanation contradicts itself and may teach the wrong rule.
- Required correction: change the wording to “دو برابر و سپس ۲ واحد اضافه می‌شود” and retain the worked arithmetic.
- Status: CONFIRMED CONTENT DEFECT; code change deferred under current hold.

## Confirmed generated-question issue

### GENERATOR-01 — Percentage increase can be truncated to an integer
In the Mind Room endless generator, amount is selected in multiples of 25, while percent can be 10, 20, or 25. The increase is computed as amount * percent ~/ 100, which truncates fractional results.
- Example: amount 125 with 10% increase is mathematically 12.5, but integer division stores 12; the prompt says a 10% increase while the worked arithmetic uses the truncated amount.
- Impact: generated question and explanation can represent an inexact percentage calculation as exact.
- Required correction: generate only amount/percentage combinations with integral increases, or use a decimal-safe representation and format the question/options/explanation consistently.
- Status: CONFIRMED DESIGN DEFECT; code change deferred.

## Presentation defect

### UI-01 — Comeback bonus shown twice
In the _QuizExperience result card, the same conditional comeback bonus label is rendered twice around the opponent score line.
- Impact: duplicated result information when a comeback bonus exists.
- Required correction: keep one label only.
- Status: CONFIRMED PRESENTATION DEFECT; code change deferred.

## Positive checks and limitations
- The authored bank structural audit remains valid: 80 items per bank, 8 per stage, 4 distinct options, valid answer indices, and no duplicate prompts within each bank.
- The reviewed generated formulas for rate, average, combination counts, set union, and weighted scores were checked at source level; this is not an exhaustive randomized/property test.
- The question history mechanism is local SharedPreferences, so it is not portable across accounts/devices.
- The endless generator's scaling input is clamped to 25, so difficulty parameters depending on that value stop increasing after approximately stage 35.
- No claim is made that all 160 authored answer keys have been independently fact-checked.

## Required follow-up
1. Correct CONTENT-01, GENERATOR-01, and UI-01 when the source-change hold is lifted.
2. Review all remaining authored questions and explanations with an editorial checklist.
3. Add deterministic/property tests for generated arithmetic, unique options, valid answer indices, and difficulty tiers after explicit permission to resume testing.
4. Consider storing stable question IDs rather than full prompt text in repetition history; version IDs so copy edits do not reset history unexpectedly.

## Non-actions
- No source code or question bank content was modified.
- No tests, Flutter analysis, app execution, APK build, GitHub Actions workflow, or database change was performed.