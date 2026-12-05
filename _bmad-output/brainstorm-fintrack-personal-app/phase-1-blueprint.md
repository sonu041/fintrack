# FinTrack — Phase 1 Blueprint

**Scope:** Offline-first Flutter personal financial asset & investment growth tracker.  
**Source of Truth:** [`ideas.md`](ideas.md)

---

## 1. Conceptual 2-Table Local DB Schema

| Table | Purpose | Core Fields & Semantics |
| :--- | :--- | :--- |
| **`categories`** | User-defined dynamic asset categories (no hardcoded list) | • `id` (PK)<br>• `name` (e.g., *Fixed Deposit*, *Stock*, *Mutual Fund*, *PPF*)<br>• `liquidity` (`liquid` \| `locked` — first-class attribute set at creation, e.g., FD = Liquid, PPF = Locked)<br>• Optional metadata (`icon`, `color`) |
| **`valuation_entries`** | Timestamped absolute valuation log powering trend graphs | • `id` (PK)<br>• `category_id` (FK -> `categories.id`)<br>• `valuation` (flat category-level current total value, not delta; multi-source totals merged by user before entry)<br>• `entry_date` (defaults to today; editable for backdated historical backfill)<br>• Supports **edit/correct** and **delete** for erroneous entries |

---

## 2. Core Screen Flow

```text
[Home Dashboard] ──(tap '+' on card)──> [Inline Valuation Check-in Modal] ──(save)──> [Animated Total Worth & Graph Update]
       │
       ├──(tap category card)──> [Category Detail: Actual Valuation Trend Graph + Audit Log (Edit/Delete)]
       │
       └──(manage categories)──> [Category Management (Create/Edit: Name, Liquid/Locked, Icon/Color)]
```

1. **Home Dashboard**: Opens directly to **Total Net Worth** with an **Accessible (Liquid) vs. Locked Wealth** breakdown, an interactive **Actual Valuation Trend Graph**, and category-by-category breakdown cards (with subtle staleness pills such as `21d ago`).
2. **Inline `+` Valuation Check-in Modal**: Launched directly from the `+` button on any category card:
   - Shows previous-value context for sanity checking.
   - Accepts total current valuation with inline math evaluation (e.g., `45200 + 18900`).
   - Displays a **live delta & percentage preview** (e.g., `+₹12,500 / +4.2% since last check-in`) while typing.
   - Includes an editable **`entry_date` picker** (defaults to today; supports backdating).
   - Triggers **haptic feedback** on save and animates the updated Total Worth and trend graph.
3. **Category Detail / Audit Log / Trend Graph**: Shows the category's actual valuation trend graph and timestamped entry history with **edit/correct** and **delete** actions.
4. **Category Management**: Dynamic creation and maintenance of categories (`name`, `liquid`/`locked`, optional `icon`/`color`).

---

## 3. Time-Series Valuation Rule

Because users check external sources asynchronously (staggered dates across categories) and may insert backdated historical entries:

- **Carry-Forward Valuation on Date `t`**: For any category `c` and graph date `t`, the category's value on date `t` equals the `valuation` of the most recent entry in `valuation_entries` for `c` where `entry_date <= t`. (If `c` has no entry on or before `t`, it contributes `0`.)
- **Total Worth & Liquidity Split on Date `t`**:
  - $\text{Total Worth}(t) = \sum_{c} \text{Value}(c, t)$
  - $\text{Liquid}(t)$ and $\text{Locked}(t)$ sum $\text{Value}(c, t)$ grouped by each category's `liquidity` attribute.
- **Backfill / Edit / Delete Consistency**: Inserting a backdated entry, editing a valuation/date, or deleting an entry recalculates the carry-forward series from the affected `entry_date` onward so historical curves remain accurate.

---

## 4. Phase 1 MVP Acceptance Checklist vs. Explicit Non-Goals

### Phase 1 MVP Acceptance Checklist
- [ ] **Local Persistence**: Offline-first 2-table schema (`categories` + `valuation_entries`) with no server dependency.
- [ ] **Dynamic Categories**: Create/manage categories with `name`, `liquid`/`locked` attribute, and optional `icon`/`color`.
- [ ] **Dashboard**: Total Net Worth, Liquid vs. Locked wealth view, category cards with staleness indicators (`21d ago`), and interactive actual Total Worth trend graph.
- [ ] **Inline `+` Check-in**: Absolute value entry (with previous value context + inline math), live delta & `%` preview while typing, editable `entry_date` (default today, backdating supported), haptic save feedback, and animated Total Worth/graph update.
- [ ] **Audit & Trend**: Per-category actual valuation trend graph and entry log supporting edit/correction and deletion.
- [ ] **Time-Series Accuracy**: Carry-forward valuation logic accurately handles staggered updates and backdated historical entries.

### Explicit Non-Goals (Deferred to Phase 2+)
- **Financial Goals Module**: Goals kept strictly separate and excluded from Phase 1.
- **Ideal / Goal-vs-Actual Graph Overlays**: Phase 1 graphs render **strictly actual valuation trends** (no expected/ideal curves or goal overlays).
- **Export / Import Backup**: Portable encrypted backup (`.fintrack` / CSV-JSON) for device transfer deferred to Phase 2+.
- **Other Deferred / Uncommitted Scope**: Contributions vs. Market Growth (CAGR/XIRR) decomposition, guided Check-in Ritual flow, biometric lock / privacy-blur toggle, and sub-category/account-level ledger splitting.
