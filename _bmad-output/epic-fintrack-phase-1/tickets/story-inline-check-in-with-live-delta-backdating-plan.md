---
title: 'Inline + Check-In with Live Delta & Backdating'
type: feature
ticket: '3'
created: '2026-12-04'
status: built
baseline_revision: NO_VCS
route: full
route_source: auto
risk: medium
review: quick
review_source: pinned
lenses_ran: [quick]
review_loop_iteration: 0
context:
  - _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/DESIGN.md
  - _bmad-output/epic-fintrack-phase-1/ux-epic-fintrack-phase-1/EXPERIENCE.md
  - _bmad-output/epic-fintrack-phase-1/arch-epic-fintrack-phase-1/arch-epic-fintrack-phase-1.md
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Tapping the `+` button on Story 2's Dashboard category cards only shows a placeholder snackbar, so users cannot evaluate inline arithmetic check-ins, preview live deltas, backdate valuations, or persist new entries with haptic and animated feedback.

**Approach:** Implement `ExpressionEvaluator`, extend `ValuationRepository` (`addEntry`) and `PortfolioAggregator` (`computeDeltaPreview`), build `InlineCheckInSheet` with a thumb-zone math keypad and constrained backdate picker, and wire haptic save plus Reduce-Motion-aware animated Dashboard refreshes.

## Boundaries & Constraints

**Always:**
- Parse inline `+`, `-`, `*`, `/` expressions (supporting decimals and unary leading signs) with standard `*`/`/` before `+`/`-` precedence, rounding valid results via `roundToPaise` (`AD-2`, `AD-5`).
- Permit exact `₹0`, while disabling `Save Valuation` with plain inline validation text for empty input, incomplete/malformed expressions, division by zero, or negative evaluated amounts (`C5`).
- Compute live delta preview against the category's chronologically preceding entry (`entry_date < targetDate`, or `entry_date == targetDate` prior to save timestamp), omitting `%` cleanly when no preceding entry exists or when prior amount is `₹0`.
- Default `entry_date` to today (`YYYY-MM-DD`), allow backdating, block future dates after today in both picker and repository, preserve multiple same-day timestamped entries, and trigger `HapticFeedback` plus animated `HeroWorthCard` / `CategoryCard` updates respecting `MediaQuery.disableAnimationsOf(context)` (`FR-6`, `FR-8`, `EXPERIENCE.md`).
- Keep keypad keys, date chip, close button, and CTA `>= 48x48dp` with `AppTheme.tabularFigures` and `DESIGN.md` light/dark tokens (`C6`).

**Never:**
- Mutate or delete existing historical `valuation_entries` when saving a check-in, or build Category Detail / Audit Log / `fl_chart` trend graphs (owned by Story 4 (`4`)).
- Prompt for delta-only entry, contribution-vs-return splits, daily expenses, Financial Goals, or trigger network calls (`INV-1`, `INV-2`).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
| :--- | :--- | :--- | :--- |
| Precedence & 2dp rounding | `"420000 + 25000.335"`, prior `₹4,20,000` (`14 Nov`) | Evaluates to `445000.34` (`₹4,45,000.34`); preview `+₹25,000.34 (+5.95%) since 14 Nov`; saves new row cleanly | Older entries untouched |
| Operator precedence | `"100 + 50 * 2"` | Evaluates `*` before `+` -> `200.0` (`₹200`) | Malformed syntax flagged inline |
| Guardrails & zero | `""`, `"420000 +"`, `"420000 / 0"`, `"-500"`, `"0"` | First 4 disable Save with inline hint (`"Enter an amount"`, `"Finish expression"`, `"Cannot divide by zero"`, `"Amount cannot be negative"`); `"0"` enables Save for `₹0` | Repository also rejects `< 0` & non-finite |
| No prior / `₹0` prior | New category or prior entry `₹0` on `14 Nov` | First entry shows `"First valuation · ₹..."`; `₹0` prior shows `"+₹..."` without `%` | Zero division omitted cleanly |
| Backdating & same-day tie | Select `2026-08-15`; try future date; save 2nd entry on `2026-12-02` | Future dates disabled in `showDatePicker` and rejected in `addEntry`; backdate updates carry-forward timeline; both same-day entries kept in DB | Repository throws validation error on future date |
| Haptic save & speed | Tap `+` -> enter value -> `Save Valuation` | `HapticFeedback` triggers, sheet closes, `HeroWorthCard` & `CategoryCard` animate (`0ms` under Reduce Motion); full loop completes `< 5s` | Zero uncaught errors under rapid taps |

</frozen-after-approval>

## Code Map

- Existing foundation to reuse/extend:
  - `lib/core/utils/currency_utils.dart` -- `roundToPaise`, `InrFormatter.format`
  - `lib/core/utils/date_utils.dart` -- add `formatShortDate` (`14 Nov`) alongside `parseLocalDate`, `formatDisplayDate`, `todayLocalDate`
  - `lib/core/theme/app_theme.dart` -- `FinTrackColors`, `AppTheme.tabularFigures`, `AppTheme.minTapTarget` (`48`)
  - `lib/data/db/tables.dart` & `lib/data/db/app_database.dart` -- `ValuationEntries` table & index `idx_entries_cat_date_created`
  - `lib/data/repositories/valuation_repository.dart` -- extend read-side `ValuationRepository` with `addEntry` and `ValuationValidationException`
  - `lib/domain/portfolio/portfolio_aggregator.dart` -- extend with `DeltaPreview` and `computeDeltaPreview`
  - `lib/features/dashboard/dashboard_providers.dart`, `dashboard_screen.dart`, `widgets/hero_worth_card.dart`, `widgets/category_card.dart` -- wire `+` tap to `InlineCheckInSheet.show` and add Reduce-Motion-aware animated amount transitions
- Toolchain rule: import `package:material_ui/material_ui.dart` for Material widgets/icons/haptics (`Flutter 3.50.1`); run `C:\Software\flutter\bin\flutter.bat analyze` and `C:\Software\flutter\bin\flutter.bat test` with `BypassSandbox: true`.
- New files to create:
  - `lib/domain/valuation/expression_evaluator.dart` -- pure-Dart deterministic recursive-descent parser (`EvalResult`, `EvalValid`, `EvalError`, `EvalErrorReason`)
  - `lib/features/check_in/inline_check_in_sheet.dart` -- modal check-in sheet (`InlineCheckInSheet`), live preview, backdate chip, custom `48dp+` thumb-zone math keypad, haptic save
  - `test/domain/valuation/expression_evaluator_test.dart`, `test/data/valuation_repository_test.dart`, `test/features/check_in/inline_check_in_sheet_test.dart`

## Tasks & Acceptance

**Execution:**
- [x] `lib/domain/valuation/expression_evaluator.dart` & `test/domain/valuation/expression_evaluator_test.dart` -- implement pure-Dart recursive-descent arithmetic evaluator (`+`, `-`, `*`, `/`, decimals, unary `+`/`-`, standard precedence, `roundToPaise`, explicit `empty` / `malformed` / `divisionByZero` / `negative` errors, `0` allowed) and unit tests -- fulfills `AD-5`, `FR-5`, `C5`.
- [x] `lib/core/utils/date_utils.dart` & `lib/domain/portfolio/portfolio_aggregator.dart` -- add `formatShortDate` (`d MMM`, e.g. `14 Nov`) and `DeltaPreview` / `PortfolioAggregator.computeDeltaPreview` comparing `candidateAmount` against the latest entry preceding `(targetDate, referenceCreatedAt)` (omitting `%` when no prior or `0.0` prior) plus unit tests in `test/domain/portfolio_aggregator_test.dart` -- satisfies `FR-7` and `arch-epic-fintrack-phase-1.md`.
- [x] `lib/data/repositories/valuation_repository.dart` & `test/data/valuation_repository_test.dart` -- add `ValuationValidationException` and `addEntry(categoryId, amount, entryDate, {todayDate})` (validates finite `>= 0.0`, `roundToPaise`, valid non-future `YYYY-MM-DD`, non-destructive insert preserving all same-day and prior entries) and Drift integration tests -- enforces `AD-1`, `AD-2`, `AD-4`, `FR-6`, `INV-2`.
- [x] `lib/features/check_in/inline_check_in_sheet.dart` -- build modal check-in bottom sheet showing category pill, previous valuation context, tabular expression + `= ₹...` readout, live `DeltaPreview` / inline validation pill, editable `entry_date` chip (`showDatePicker` blocking dates after `todayDateProvider` + `Today` reset button), custom `>= 48dp` keypad (`0-9`, `.`, `+`, `-`, `*`, `/`, `⌫`, `Clear`, `=`), haptic tick + save CTA -- delivers Story 3 UX (`K0`–`K3`).
- [x] `lib/features/dashboard/dashboard_screen.dart`, `widgets/hero_worth_card.dart`, `widgets/category_card.dart`, & `test/features/check_in/inline_check_in_sheet_test.dart` -- wire `CategoryCard.onQuickCheckIn` to `InlineCheckInSheet.show`, add smooth `TweenAnimationBuilder<double>` valuation transitions (`Duration.zero` when `MediaQuery.disableAnimationsOf(context)` is true), and add comprehensive widget + end-to-end timed `< 5s` check-in benchmark tests (`INST-1`) across Light/Dark themes -- proves all Story 3 ACs & regressions pass.

**Acceptance Criteria:**
- Given an active category card (`+` `>= 48dp`), when the user opens the sheet and enters `420000 + 25000.335`, then previous context, live rounded `₹4,45,000.34`, and live delta (`+₹25,000.34 (+5.95%) since ...`) display live and save without touching older entries.
- Given invalid/incomplete/negative/div-by-zero inputs or future dates, when live validation runs or date selection opens, then `Save Valuation` stays disabled with plain inline errors and future dates are blocked while `₹0` saves normally.
- Given valid valuation input (today or backdated, including same-day repeat entries), when tapping `Save Valuation`, then haptic feedback triggers, the sheet dismisses, Dashboard totals/cards animate smoothly (snapping under Reduce Motion), and the end-to-end flow completes in `< 5s` in timed widget benchmark (`INST-1`).

## Implementation Notes

- Implemented Story 3 across `lib/domain/valuation/expression_evaluator.dart`, `lib/core/utils/date_utils.dart`, `lib/core/widgets/animated_inr_text.dart`, `lib/data/repositories/valuation_repository.dart`, `lib/domain/portfolio/portfolio_aggregator.dart`, `lib/features/check_in/inline_check_in_sheet.dart`, `lib/features/dashboard/` (`dashboard_screen.dart`, `widgets/hero_worth_card.dart`, `widgets/category_card.dart`), and tests (`test/domain/valuation/expression_evaluator_test.dart`, `test/core/date_utils_test.dart`, `test/domain/portfolio_aggregator_test.dart`, `test/data/valuation_repository_test.dart`, `test/features/check_in/inline_check_in_sheet_test.dart`).
- Re-engaged implementer for 3 `quick` review patches (`maxSupportedAmount = 9e13` saturation guard, expandable accessible `_KeypadButton` layout at `2.0x` text scale, and non-clobbering late-arriving stream prefill); post-patch `flutter analyze` (`No issues found!`) and `flutter test -r expanded` (`+62: All tests passed!`) exited `0`. Category Detail, Audit Log edit/delete, and interactive `fl_chart` trend graphs remain deferred to Story 4.

## Plan Change Log

## Review Triage Log

- **Pass 1 (`quick`):** `0` high / `1` medium / `2` low / `0` false / `0` maybe-false — **All 3 patched & verified:**
  - `lib/features/check_in/inline_check_in_sheet.dart:871-900` — **medium / patch -> fixed**: Replaced fixed `SizedBox(height: AppTheme.minTapTarget)` with expandable `ConstrainedBox(minHeight: AppTheme.minTapTarget)` + padding and `Flexible` date label (`+` `2.0x` scale widget test).
  - `lib/domain/valuation/expression_evaluator.dart:88-98` & `inline_check_in_sheet.dart:48-59` — **low / patch -> fixed**: Added `ExpressionEvaluator.maxSupportedAmount = 9e13` guard before `roundToPaise` / `(rounded * 100).round()` (`+` unit tests).
  - `lib/features/check_in/inline_check_in_sheet.dart:74-86` — **low / patch -> fixed**: Added `_userEditedExpr` + `ref.listen(allValuationEntriesProvider, ...)` for safe late stream prefill (`+` 2 widget tests).

## Design Notes

- **Recursive-Descent Expression Grammar (`expression_evaluator.dart`):** Parse `expr -> term (('+' | '-') term)*`, `term -> unary (('*' | '/') unary)*`, `unary -> ('+' | '-') unary | number`. Enforce that trailing dots (`.`) or multiple dots (`1.2.3`) fail cleanly as `malformed`, division by zero checks `rhs.abs() < 1e-12` before dividing to return `divisionByZero`, and final value applies `roundToPaise` before checking `< 0.0` (`negative`).
- **Keypad Ergonomics & Initial Prefill (`inline_check_in_sheet.dart`):** When a prior valuation exists for today, prefill `_expr` with its clean numeric string (`420000` or `420000.5`) so users can tap `+ 25000` in 2 taps (`< 5s` loop) or tap `Clear`/`⌫` for a full replacement; tapping `=` simplifies a valid multi-token expression in place cleanly.
- **Testable Haptics & Reduce Motion:** Keep `HapticFeedback.lightImpact()` wrapped safely and use `MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 320)` on Dashboard `TweenAnimationBuilder<double>` amount animations so accessibility and fast widget tests stay crisp.

## Verification

**Commands:**
- `C:\Software\flutter\bin\flutter.bat analyze` (with `BypassSandbox: true`) -- expected: `No issues found!`, exit `0`.
- `C:\Software\flutter\bin\flutter.bat test -r expanded` (with `BypassSandbox: true`) -- expected: all unit, Drift repository, widget, and timed check-in benchmark tests pass with 0 failures.
