# FinTrack

An offline-first, privacy-first personal financial asset & wealth ledger built with Flutter (`INR / ₹`), targeting **Web** and **Android**.

All categories and valuation check-ins stay strictly on-device with zero accounts, zero cloud sync, and zero telemetry.

## Phase 1 Features

- **Starter Portfolio & Dynamic Categories**
  - Seeds four editable starter categories on an empty database: `Fixed Deposit` (`Liquid`), `Stock` (`Liquid`), `Mutual Fund` (`Liquid`), and `PPF` (`Locked`).
  - Create, edit (`name`, `Liquid` | `Locked`, color swatch, optional icon), archive non-destructively (removing from current Dashboard while preserving valuation history), and unarchive categories with case-insensitive active name uniqueness.
- **Carry-Forward Net Worth Home Dashboard**
  - Single-hub Dashboard displaying Total Net Worth in `en_IN` lakh/crore grouping (up to 2 decimal places with `tabular-nums`), a proportional `Liquid` vs. `Locked` split bar, and per-category staleness badges (`No entries yet`, `Updated today`, `Updated Xd ago`).
  - Aggregates each category by carrying forward its latest valuation entry where `entry_date <= t` (tie-broken by `created_at` and `id`) and excluding archived categories from `archived_date` onward.
- **Inline `+` Check-In Sheet**
  - Opens from any category card's `>= 48dp` `+` button with previous valuation context and a custom thumb-zone math keypad (`+`, `-`, `*`, `/`, `.`, `=`, `⌫`, `Clear`).
  - Evaluates arithmetic locally with 2-decimal `roundToPaise` normalization, displays live absolute & `%` delta preview against the chronologically preceding check-in, supports backdating (`YYYY-MM-DD`, blocking future dates), preserves multiple same-day entries, and triggers haptic feedback + Reduce-Motion-aware animated refreshes.
- **Actual Valuation Trend Graphs & Category Audit Log**
  - Interactive `fl_chart` actual-only trend graphs (`1M`, `3M`, `6M`, `1Y`, `All`) with touch/scrub tooltips across both Home Dashboard and Category Detail.
  - Reverse-chronological per-category Valuation History displaying same-day `HH:mm` timestamps, inline edit reuse, and two-step delete confirmation with immediate Dashboard and graph recalculation.

## Architecture & Stack

- **Runtime Targets:** Web (`sqlite3.wasm` + `drift_worker.js` via `DriftWebOptions`) and Android
- **Persistence:** `drift` + `drift_flutter` (2-table SQLite schema: `categories` & `valuation_entries`)
- **State & Domain:** `flutter_riverpod` reactive streams + pure-Dart `PortfolioAggregator` & `ExpressionEvaluator`
- **Charts & Formatting:** `fl_chart` (`ValuationTrendChart`) & `intl` (`en_IN` formatting)

```text
lib/
├── core/        # Quiet Sovereign Ledger light/dark theme, INR/date utils, animated text
├── data/        # Drift schema, migrations, CategoryRepository, ValuationRepository
├── domain/      # PortfolioAggregator (carry-forward, deltas, trend series), ExpressionEvaluator
└── features/    # Dashboard, Inline Check-In Sheet, Category Manager & Detail, Trend Chart
```

## Running Locally

```bash
# Install dependencies
flutter pub get

# (Only needed if modifying Drift tables in lib/data/db/)
dart run build_runner build --delete-conflicting-outputs

# Run on Web (Chrome)
flutter run -d chrome

# Run on Android (connected device or emulator)
flutter run

# Static analysis & test suite
flutter analyze
flutter test
```

## Phase Boundaries

Out of scope for Phase 1 (deferred to Phase 2+): daily expense/budget tracking, Financial Goals, Expected/Ideal or Goal-vs-Actual chart overlays, and Export/Import backup.
