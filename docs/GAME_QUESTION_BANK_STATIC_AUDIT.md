# Game Question Bank — Static Structural Audit

Date: 2026-12-26  
Branch: `design/no-ci-completion`  
Source: `lib/games/mind_arena.dart`  
Method: read-only source retrieval and structural parsing of authored question declarations. No app execution, tests, or Flutter analysis.

## Structural inventory

| Bank | Total authored entries | Stages | Entries per stage | Duplicate prompts | Invalid answer index | Option count/duplicate-option issue |
|---|---:|---:|---:|---:|---:|---:|
| `_mindQuestions` | 80 | 1–10 | 8 | 0 | 0 | 0 |
| `_brainQuestions` | 80 | 1–10 | 8 | 0 | 0 | 0 |

Each authored entry parsed successfully. Each has four distinct options and an answer index within the available option list. Every stage 1–10 has exactly eight entries in each bank.

## Findings and limits

### QBANK-01 — Structural integrity
The authored question arrays are structurally consistent under the checks above.
- Status: STRUCTURE CHECKED (source-level only).
- This is not a claim that every answer key, explanation, translation, ambiguity, or difficulty rating is factually correct.

### QBANK-02 — Content correctness still requires editorial review
A structural parser cannot establish whether a question has exactly one defensible answer, whether the explanation proves the keyed answer, whether distractors are plausible, or whether stage difficulty is consistent.
- Required: independent subject-matter review of all 160 authored items; record item ID, keyed answer, rationale, ambiguity, language quality, and target difficulty.
- Status: OPEN.

### QBANK-03 — Endless question quality is a separate concern
Generated questions are not part of the 160 authored fixed questions above. Their generation logic, numeric bounds, uniqueness, distractor plausibility, and difficulty scaling need a separate review. The existing endless difficulty input is capped at 25 additional levels (approximately stage 35).
- Status: OPEN.

### QBANK-04 — Local question history is not account-portable
Question history is stored in `SharedPreferences` under per-game/per-stage keys. It is a local repetition-avoidance aid, not a cross-device or account-level history service.
- Required: after backend integration, decide whether question exposure history is account-scoped, device-scoped, or intentionally resettable. Do not use client history as proof of eligibility for rewards or ranked play.
- Status: OPEN.

## Follow-up review sequence
1. Editorially validate all 160 authored questions and explanations.
2. Review generated question families and distractor generation, including high-stage numeric bounds.
3. Define difficulty bands beyond stage 35 and add deterministic, reproducible question-set IDs for support/analytics.
4. Add test cases only after the owner explicitly lifts the current test/build hold.

## Non-actions
- No source code or question content was changed.
- No tests, Flutter analysis, app execution, APK build, workflow, or database mutation was performed.
- The result is a source-level structural check, not runtime or educational-content certification.
