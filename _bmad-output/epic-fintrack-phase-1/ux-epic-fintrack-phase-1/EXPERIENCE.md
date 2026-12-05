---
name: FinTrack Phase 1
status: final
sources:
  - "../epic-fintrack-phase-1.md"
  - "../prd-epic-fintrack-phase-1/prd-epic-fintrack-phase-1.md"
  - "DESIGN.md"
updated: "2026-12-02"
---

# FinTrack Phase 1 — Experience Spine (`EXPERIENCE.md`)

> `DESIGN.md` defines visual tokens; this spine defines information architecture, component behaviors, edge states, microcopy, and key flows. On any conflict with mockups, this spine wins.

## Foundation

Mobile-first Flutter application targeting iOS and Android parity (`100%` offline on-device storage, zero network calls, zero bottom-tab bloat). Supports both Light (`{colors.surface-base}`) and Dark (`{colors.surface-base-dark}`) system appearances via `DESIGN.md` tokens.

## Information Architecture

| Surface | Reached from | Purpose | Covers |
| :--- | :--- | :--- | :--- |
| **Home Dashboard** | App launch (cold/warm) | Total Net Worth (`₹`), `Liquid` vs. `Locked` proportional bar, actual Total Worth trend graph (`1M`–`All`), active category cards with staleness badges | `FR-1`, `FR-3`, `FR-4`, `FR-10`, `FR-11` (`R1`, `R3`, `R4`, `R9`) |
| **Inline `+` Check-In Sheet** | Tap `+` on any active category card | Fast absolute total entry with previous value, thumb-zone math keypad, live delta/% preview, editable `entry_date` (default today), haptic save | `FR-5`, `FR-6`, `FR-7`, `FR-8` (`R5`, `R6`, `R7`) |
| **Category Detail** | Tap body of any category card | Per-category actual valuation trend graph (`1M`–`All`) + reverse-chronological timestamped log with edit/delete entry | `FR-9`, `FR-10` (`R8`, `R9`) |
| **Category Manager** | Top-right `Manage` icon/button on Home Dashboard | Create/edit dynamic categories (`name`, `Liquid`/`Locked`, icon/color), archive active categories, view & unarchive archived | `FR-2`, `FR-12`, `FR-13` (`R1`, `R2`) |

→ Interactive 4-screen prototype: [`mockups/key-fintrack-flow.html`](mockups/key-fintrack-flow.html). On any conflict between this spine and mockups, this spine wins.

## Voice and Tone

| Do | Don't |
| :--- | :--- |
| `"Last: ₹4,20,000 · 14 Nov"` | `"Enter current balance"` |
| `"Updated 21d ago"` / `"No entries yet"` | `"Overdue! Update now!"` |
| `"+₹12,500 (+4.2%)"` | `"Great job! Streak: 4 weeks!"` |
| `"Archive removes it from Dashboard; history stays safe."` | `"Delete permanently?"` |

## Component Patterns

| Component | Surface | Behavioral Rules |
| :--- | :--- | :--- |
| **Hero Worth Card** | Home Dashboard | Shows Total Net Worth (`INR ₹` Indian lakh/crore grouping, up to 2 decimals), proportional `Liquid` vs. `Locked` split bar, and actual Total Worth trend graph with `1M / 3M / 6M / 1Y / All` pills. Touching/scrubbing the curve reveals exact date and `₹` value tooltip (`FR-3`, `FR-4`, `FR-10`, `FR-11`). |
| **Category Card** | Home Dashboard | Tap card body -> opens Category Detail. Tap right-side `+` button (`≥ 48dp` isolated hit box) -> opens Inline `+` Check-In Sheet (`FR-3`, `FR-5`). |
| **Inline `+` Check-In Sheet** | Modal over Dashboard / Category Detail | Opens with custom math keypad active (`0–9`, `.`, `+`, `-`, `*`, `/`, `=`, `⌫`). Shows previous value above input; evaluates arithmetic live; computes live delta & `%` against chronologically preceding entry; `entry_date` chip defaults to today and blocks future dates; Save triggers haptic tick and animated refresh (`FR-5`, `FR-6`, `FR-7`, `FR-8`). |
| **Audit Log Row** | Category Detail | Reverse chronological list showing `entry_date` (plus creation time when multiple entries share a date) and `INR (₹)` amount. Tap to edit (`amount`, `entry_date`) or swipe/tap delete with confirmation (`FR-9`). |
| **Category Form & Archive List** | Category Manager | Create/Edit sheet captures `name`, `Liquid`/`Locked` toggle, and optional icon/color; blocks duplicate active names (case-insensitive). Archived section lists archived categories with one-tap `Unarchive` (`FR-2`, `FR-12`, `FR-13`). |

## State Patterns

| State | Surface | Treatment |
| :--- | :--- | :--- |
| **First-launch seeded** | Home Dashboard | Pre-seeds `Fixed Deposit` (Liquid), `Stock` (Liquid), `Mutual Fund` (Liquid), `PPF` (Locked) at `₹0` with `"No entries yet"` pills and `"Tap + on any category to record your first check-in"` subtle hint (`FR-1`). |
| **Empty graph (< 2 points)** | Dashboard / Category Detail | Shows baseline dot or gentle `"Log 2+ dates to plot your trend"` placeholder without distorting axes (`FR-10`). |
| **All categories archived** | Home Dashboard | Hero shows `₹0` (while preserving historical graph toggle for past periods) + `"All categories archived"` card linking directly to Category Manager (`FR-12`, `FR-13`). |
| **Zero valuation (`₹0`)** | Inline Check-In Sheet | Permitted; Save remains enabled so emptied accounts record `₹0` accurately (`C5`). |
| **Invalid math / negative / div-by-zero** | Inline Check-In Sheet | Live preview shows plain inline hint (e.g., `"Amount cannot be negative"` or `"Finish expression"`) and Save button stays disabled (`C5`). |
| **Backdated entry inserted** | Inline Check-In Sheet | Delta preview compares against the entry immediately preceding the selected `entry_date`; saving recalculates carry-forward series from that date onward (`FR-4`, `FR-6`, `FR-7`). |
| **Same-date multiple check-ins** | Category Detail / Graph | Both entries appear in Audit Log with timestamps; latest timestamp wins for that date's point on the graph (`FR-6`, `C2`). |
| **Offline** | All surfaces | 100% normal operation; zero offline banners or degraded states (`INV-1`). |

### Check-In Keyframe Storyboard (`K0` -> `K3`)
- **K0 Idle:** Category card shows `Fixed Deposit · ₹4,20,000 · 14d ago` with `+` button.
- **K1 Sheet Open & Typing:** Bottom sheet slides up; keypad ready; typing `420000 + 25000` shows `= ₹4,45,000` and live pill `+₹25,000 (+5.95% since Nov 18)`; date chip reads `Today, 2 Dec`.
- **K2 Validation Error (Branch):** Entering `420000 / 0` or `-500` disables `Save Valuation` and surfaces subtle inline guidance under the preview line.
- **K3 Save & Reward:** Tap `Save Valuation` -> tactile haptic tick -> sheet dismisses -> Dashboard Total Worth and trend line animate smoothly to `₹4,45,000` and pill updates to `Today`.

## Key Flows

### Flow 1 — Quick Portfolio Check-In (`UJ-2`, `UJ-3`)
1. User opens FinTrack cold directly to **Home Dashboard** (`FR-3`).
2. Scans Total Net Worth (`₹24,85,000`), `Liquid` vs. `Locked` split, and sees `Mutual Fund` marked `18d ago`.
3. Taps `+` on `Mutual Fund` card -> **Inline Check-In Sheet** opens (`FR-5`).
4. Enters `845000 + 15000`; sees `= ₹8,60,000` and `+₹32,000 (+3.86%)` live delta preview (`FR-7`).
5. **Climax:** Taps `Save Valuation` -> haptic tick fires -> Total Net Worth and trend curve animate upward (`FR-8`).

### Flow 2 — Backdated Historical Entry & Correction (`UJ-3`, `UJ-4`)
1. User taps `PPF` card -> **Category Detail** opens showing `PPF` trend graph and log (`FR-10`).
2. Taps `+` -> selects `15 Aug 2026` in date chip -> enters `150000` -> saves (`FR-6`).
3. Notices a typo on an older `10 Jul` entry (`142000` instead of `140200`), taps that row -> edits amount -> saves (`FR-9`).
4. **Climax:** Both `PPF` curve and Home Dashboard historical Total Worth curve immediately reflect the corrected carry-forward timeline (`FR-4`, `FR-9`).

### Flow 3 — Dynamic Category Creation, Archive & Unarchive (`UJ-1`, `UJ-5`)
1. User taps `Manage` on Home Dashboard -> **Category Manager** opens.
2. Creates `"Sovereign Gold"` classified as `Locked` (`FR-2`).
3. Archives an old closed `"Fixed Deposit"` -> confirms non-destructive archive (`FR-12`).
4. **Climax:** `"Fixed Deposit"` drops off current Dashboard while past Total Worth history stays intact; user can unarchive it anytime from **Archived Categories** (`FR-13`).

## Accessibility Floor

- **Tap Targets:** Minimum `48×48 dp` on all `+` buttons, keypad keys, time-range pills, and action icons.
- **Dynamic Type & Tabular Alignment:** All `₹` amounts use tabular numerals and wrap gracefully without clipping at large system font sizes.
- **Legibility & Reduce Motion:** High-contrast ink on warm stone/forest-slate (`DESIGN.md`); respect OS Reduce Motion by snapping Total Worth transitions when enabled.
