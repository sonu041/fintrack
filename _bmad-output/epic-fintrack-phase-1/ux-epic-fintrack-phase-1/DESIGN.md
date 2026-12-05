---
name: FinTrack
description: Calm, offline-first personal financial asset & wealth ledger for India (INR). Warm stone light mode and deep forest-slate dark mode with restrained emerald/amber liquidity cues and tabular numerals.
colors:
  surface-base: "#F7F6F2"
  surface-raised: "#FFFFFF"
  surface-subtle: "#EFECE6"
  ink-primary: "#141A18"
  ink-secondary: "#5B6460"
  ink-muted: "#8B938F"
  border-hairline: "#E3DFD6"
  accent-primary: "#0F766E"
  accent-primary-ink: "#FFFFFF"
  accent-liquid: "#0F766E"
  accent-locked: "#B45309"
  accent-danger: "#B91C1C"
  surface-base-dark: "#0F1413"
  surface-raised-dark: "#171E1C"
  surface-subtle-dark: "#202926"
  ink-primary-dark: "#F2F4F2"
  ink-secondary-dark: "#9FA9A4"
  ink-muted-dark: "#6B7671"
  border-hairline-dark: "#28332F"
  accent-primary-dark: "#2DD4BF"
  accent-primary-ink-dark: "#09211E"
  accent-liquid-dark: "#2DD4BF"
  accent-locked-dark: "#F59E0B"
  accent-danger-dark: "#F87171"
typography:
  hero-amount:
    note: "Platform native display bold with tabular lining numerals (tnum) — iOS Large Title · Android Display Small"
  title:
    note: "Platform native — iOS Title 2 · Android Title Large"
  card-amount:
    note: "Platform native semibold with tabular lining numerals (tnum) — iOS Headline · Android Title Medium"
  body:
    note: "Platform native — iOS Body · Android Body Large"
  meta:
    note: "Platform native — iOS Footnote · Android Body Small"
rounded:
  sm: "8px"
  md: "14px"
  lg: "20px"
  full: "9999px"
spacing:
  "1": "4px"
  "2": "8px"
  "3": "12px"
  "4": "16px"
  "5": "24px"
  "6": "32px"
components:
  hero-worth-card:
    surface: "{colors.surface-raised}"
    border: "{colors.border-hairline}"
    radius: "{rounded.lg}"
    padding: "{spacing.5}"
  category-card:
    surface: "{colors.surface-raised}"
    border: "{colors.border-hairline}"
    radius: "{rounded.md}"
    padding: "{spacing.4}"
  quick-checkin-button:
    surface: "{colors.surface-subtle}"
    ink: "{colors.accent-primary}"
    radius: "{rounded.full}"
    min-tap: "48px"
  liquidity-pill-liquid:
    ink: "{colors.accent-liquid}"
    radius: "{rounded.full}"
  liquidity-pill-locked:
    ink: "{colors.accent-locked}"
    radius: "{rounded.full}"
  primary-button:
    surface: "{colors.accent-primary}"
    ink: "{colors.accent-primary-ink}"
    radius: "{rounded.md}"
---

# FinTrack — Design System (`DESIGN.md`)

## Brand & Style

FinTrack is a quiet, high-trust personal wealth ledger. Unlike expense trackers or trading apps saturated with red/green ticker noise, streaks, and badges, FinTrack uses warm paper-stone surfaces (`{colors.surface-base}`) in light mode and deep forest-slate (`{colors.surface-base-dark}`) in dark mode, paired with calm emerald (`{colors.accent-liquid}`) for liquid assets and warm amber (`{colors.accent-locked}`) for locked long-term holdings.

## Colors

- **Surfaces (`{colors.surface-base}`, `{colors.surface-raised}`):** Warm stone and crisp card white avoid harsh clinical glare while distinguishing cards purely by subtle tone and `1px` hairlines (`{colors.border-hairline}`).
- **Ink (`{colors.ink-primary}`, `{colors.ink-secondary}`, `{colors.ink-muted}`):** Deep charcoal-slate keeps `INR (₹)` numerals effortless to scan; muted ink carries staleness pills (`21d ago`) without competing with balances.
- **Emerald Growth & Liquid (`{colors.accent-primary}`, `{colors.accent-liquid}`):** Signals primary Save actions, active trend curves, positive delta previews, and `Liquid` assets.
- **Warm Amber Locked (`{colors.accent-locked}`):** Distinguishes `Locked` assets (like `PPF`) and the locked segment of the portfolio split bar without looking like a warning or error.
- **Danger (`{colors.accent-danger}`):** Reserved strictly for entry deletion confirmations and malformed input validation text — never used for portfolio dips.

## Typography

Platform-native typography (`iOS SF Pro` / `Android Roboto`) keeps FinTrack feeling native on both stores. All monetary amounts (`{typography.hero-amount}`, `{typography.card-amount}`) enforce tabular lining numerals (`font-variant-numeric: tabular-nums`) so digits align vertically across category rows and never shift horizontally while typing into the check-in keypad.

## Layout & Spacing

- Scale: `4 / 8 / 12 / 16 / 24 / 32 px` with `16px` mobile screen margins (`{spacing.4}`).
- Single-column scrollable Dashboard with zero bottom tab bar clutter; modal overlays stack at most one level deep (`Home Dashboard` -> `Inline + Check-In Sheet`).

## Elevation & Depth

Tonal layering plus `1px` `{colors.border-hairline}` borders establish hierarchy without heavy drop shadows. Only the bottom sheet overlay uses a soft scrim and top-edge elevation.

## Shapes

`{rounded.lg}` (`20px`) for the Hero Net Worth card and bottom sheets; `{rounded.md}` (`14px`) for category cards, audit rows, and primary buttons; `{rounded.sm}` (`8px`) for keypad keys and date chips; `{rounded.full}` (`9999px`) for `+` buttons and `Liquid`/`Locked` pills.

## Components

- **Hero Worth Card (`{components.hero-worth-card}`):** Total Net Worth (`{typography.hero-amount}`), proportional `Liquid` vs. `Locked` bar, and embedded actual valuation trend graph with `1M`–`All` pills.
- **Category Card (`{components.category-card}`):** Left color/icon dot + Category Name + `Liquid`/`Locked` pill + staleness chip; right-aligned `INR (₹)` valuation + `48×48` `+` quick check-in button (`{components.quick-checkin-button}`).
- **Inline `+` Check-In Sheet:** Header with previous valuation context, tabular expression display, live delta & `%` preview pill, editable `entry_date` chip, custom thumb-zone math keypad (`0–9`, `.`, `+`, `-`, `*`, `/`, `⌫`, `=`), and primary `Save Valuation` CTA (`{components.primary-button}`).

## Do's and Don'ts

| Do | Don't |
| :--- | :--- |
| Enforce `tabular-nums` on every `₹` amount and delta | Use proportional digits that jitter during live typing |
| Keep `+` touch targets at least `48×48` (`{components.quick-checkin-button}`) | Cram small icon buttons next to tappable card bodies |
| Reserve `{colors.accent-danger}` for destructive delete/errors | Paint negative asset movements in alarming red alerts |
| Support both light and dark surfaces via paired tokens | Hardcode light-only hex colors inside components |
