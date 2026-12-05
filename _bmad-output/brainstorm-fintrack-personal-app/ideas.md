---
topic: FinTrack — Offline-First Personal Finance Mobile App
goal: Build the cleanest personal daily expense & budget tool, launchable as a privacy-first App Store/Play Store product and open-source showcase
mode: partner
created: 2026-12-02T18:33
status: complete
---

- (direction) Solo personal daily expense & budget tracker, offline-first/privacy, Flutter mobile app, App Store/Play Store + open-source showcase
- (technique) started First Principles Thinking
- (idea by coach) Launch straight into a sub-3-second capture keypad/quick-bar instead of a dashboard, putting analytics one swipe away
- (decision) Refocused FinTrack from daily expense tracker to personal financial asset & investment growth tracker (offline-first, categorized, goal-driven, trend graphs)
- (idea by user) Categorized financial asset capture (core asset portfolio)
- (idea by user) Track asset growth and investment trends with interactive graphs
- (idea by user) Financial goals linked to asset growth and targets
- (idea by coach) Separate Contributions vs Market Growth in asset snapshots so trend graphs show savings discipline alongside real investment return (CAGR/XIRR) offline
- (idea by user) Home dashboard opens directly to Total Net Worth with category-by-category breakdown
- (idea by user) Inline '+' add/update button directly on each category card to enter the latest valuation
- (idea by user) Manual source check-in workflow: user checks external sources and enters total current value (not delta)
- (idea by user) Every valuation update appends an immutable timestamped log entry to power historical trend graphs
- (technique) started Assumption Reversal
- (idea by coach) Async check-in timeline: carry forward last-known category valuations so staggered updates still render an accurate Total Worth curve, paired with subtle staleness pills ('21d ago') and a guided 'Check-in Ritual' for stale categories
- (decision) Keep asset categories and financial goals strictly separate — design asset categories cleanly first, defer goals without mixing them
- (idea by coach) Inline math & previous-value context in the '+' check-in modal (e.g. showing last value for sanity check and evaluating '45200 + 18900' directly without a separate calculator)
- (idea by user) Flat category-level valuation: user manually merges multi-source values (e.g. combining two bank accounts) into one category entry
- (idea by user) Dynamic user-defined categories (Fixed Deposit, Stock, Mutual Fund, etc.) persisted in a local category DB table instead of hardcoded
- (technique) started SCAMPER Method
- (idea by coach) SCAMPER Combine/Modify: enrich the dynamic Category DB table with optional metadata (e.g. Liquid vs Locked, icon/color) so the dashboard reveals Accessible Cash vs Locked Wealth with zero extra check-in effort
- (idea by user) Liquidity (Liquid vs Locked, e.g. FD=Liquid, PPF=Locked) is a first-class category attribute captured at category creation
- (idea by user) Keep graphs strictly to actual valuation trend in v1; defer expected/ideal trend lines and goal-vs-actual overlays to later
- (idea by coach) SCAMPER Adapt/Eliminate: zero-server privacy paired with a one-tap encrypted portable backup file (.fintrack / CSV-JSON export) plus biometric lock and instant privacy-blur toggle for public viewing
- (idea by user) Ability to edit/correct or delete a wrong valuation entry in the category log (Phase 1 requirement)
- (idea by user) Export/Import backup for device transfer deferred to Phase 2+ (keep Phase 1 focused)
- (technique) started One Feature Only
- (idea by coach) One Feature Only polish: live delta & percentage preview ('+₹12,500 / +4.2% since last check-in') as you type the new valuation, followed by haptic feedback and animated Total Worth / graph update
- (decision) Committed Coach Spark to Phase 1 spec: live delta & percentage preview while typing new valuation, haptic save feedback, and animated Total Worth / trend graph update
- (idea by user) Each valuation entry includes an editable date field (defaults to today) allowing backdated insertion of historical records
- (idea by user) Phase 1 MVP core: clean entry screen + dashboard Total Worth/category breakdown + nice investment trend graph
- (insight) Core architecture: offline-first Flutter app with two clean local DB entities — Dynamic Categories (name, Liquid/Locked) and Timestamped Valuation Entries (valuation, entry_date)
- (insight) Phase 1 MVP scope: Dashboard (Total Worth + category cards) + inline '+' absolute check-in (default today, editable date for historical backfill, live delta/% preview, haptic save) + entry edit/delete + actual valuation trend graphs
- (insight) Phase 2+ deferred cleanly: separate Financial Goals module, Expected/Ideal & Goal-vs-Actual graph overlays, and Export/Import backup
