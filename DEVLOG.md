# Hisaab Kitaab — Development Log

> Single source of truth for project context, architecture decisions, milestone status, and session history.
> PRD: `hisaab-kitaab.prd.md` | UI mockups: `stitch/`

---

## Project Overview

**Hisaab Kitaab (PressBook)** — Flutter Android-first app for iron/laundry vendors in Indian residential societies. Vendors use it as a digital register to log items ironed, track customer balances, and send WhatsApp payment reminders with UPI links. All monetary values are whole rupees (integers).

**Tech Stack**
- Flutter 3.x, Dart
- State: Flutter Riverpod (manual `StreamProvider`/`StateNotifierProvider` — no build_runner for providers)
- DB: **Supabase (PostgreSQL)** — realtime `.stream()` for live queries, `.upsert()` for writes
- Auth: Supabase Auth + Google OAuth; role resolved via `get_my_role()` RPC
- Nav: go_router — hierarchical navigation (no bottom nav shell)
- UI: Material 3, Be Vietnam Pro (google_fonts), primary `#003886`
- Packages: `url_launcher`, `pdf`, `share_plus`, `csv`, `local_auth`, `sentry_flutter`, `flutter_localizations`, `flutter_dotenv`, `shared_preferences`

**Architecture** — feature-first clean architecture:
```
lib/
├── main.dart                   # flutter_dotenv load + Supabase.initialize + runApp
├── app.dart                    # HisaabKitaabApp — locale, lock, auth redirect
├── core/
│   ├── auth/                   # HKAuthState sealed class, AuthNotifier, authProvider
│   ├── models/                 # customer.dart, transaction_item.dart, society.dart
│   ├── repositories/           # customer, entry, payment, config, society, staff, transaction
│   ├── providers/              # settingsProvider (re-export), localeProvider
│   ├── router/                 # app_router.dart (hierarchical go_router + auth guard)
│   ├── supabase/               # supabase_client.dart, supabase_tables.dart
│   ├── theme/                  # app_theme.dart, app_colors.dart
│   └── utils/                  # whatsapp_helper, upi_helper, pdf_invoice_helper, csv_exporter
├── features/
│   ├── auth/                   # LoginScreen (Google OAuth)
│   ├── home/                   # HomeScreen, CustomerCard, filter tabs
│   ├── customer_detail/        # CustomerDetailScreen, TransactionTimeline
│   ├── add_entry/              # AddEntryScreen (customer picker), AddItemsSheet (modal)
│   ├── payment/                # RecordPaymentScreen
│   ├── reminders/              # OverdueRemindersScreen
│   ├── settings/               # SettingsScreen (societies, config, app lock)
│   ├── app_lock/               # PinLockScreen, PinSetupSheet, AppLockNotifier (SharedPrefs)
│   └── onboarding/             # OnboardingScreen (3-screen carousel)
└── shared/widgets/             # HKGradientHeader, HKAvatar, etc.
```

**Supabase schema — 6 tables**
`app_config`, `societies`, `staff`, `customers`, `entries`, `payments`

Config stored in `app_config` (single row, id=1). PIN and locale stored locally in `shared_preferences`.

---

## Milestone Status

| Milestone | Status | Date |
|-----------|--------|------|
| M0 — Scaffold | ✅ Complete | 2026-03-30 |
| M1 — Core CRUD | ✅ Complete | 2026-03-30 |
| M2 — Reminders | ✅ Complete | 2026-03-30 |
| M3 — PDF Invoice | ✅ Complete | 2026-03-30 |
| M4 — Cloud Backup (Google Drive) | ✅ Complete | 2026-03-31 |
| M4-Adhoc — Missing FRs (9 items) | ✅ Complete | 2026-03-31 |
| M5 — Polish | ✅ Complete | 2026-03-31 |
| Phase 12 — Supabase Schema + RLS + Seed | ✅ Complete | 2026-05-19 |
| Phase 13 — Flutter Supabase Migration (data layer) | ✅ Complete | 2026-05-19 |
| Phase 1 — Design System & Shared Widgets | ✅ Complete | 2026-05-19 |
| Phase 8 — Auth Screens (Login + Registration) | ✅ Complete | 2026-05-19 |
| Phase 2 — Home Screen Redesign | ✅ Complete | 2026-05-19 |
| Phase 3 — Customer Detail Screen Redesign | ✅ Complete | 2026-05-19 |
| Phase 4 — Pickup Entry Screen (You Gave) | ✅ Complete | 2026-05-19 |
| Phase 5 — Payment Screen (You Got) | ✅ Complete | 2026-05-19 |
| Phase 6 — Settings + Overdue Screen Redesign | ✅ Complete | 2026-05-19 |
| Phase 14.0 — Next.js web scaffold + Santhe Fresh landing page | ✅ Complete | 2026-05-21 |
| Phase 15 — WhatsApp notifications via AiSensy Edge Function | 🔲 Blocked (needs AiSensy credentials) | 2026-05-23 |
| Phase 15b — Razorpay payment links + webhook auto-insert | ✅ Code complete (needs Razorpay setup) | 2026-05-23 |
| Phase 14 — Web Admin Panel: owner + super-admin routes | ✅ Code complete | 2026-07-09 |
| Phase 16 — Dashboard CRUD Completion & Minimalist Redesign | ✅ Complete | 2026-07-10 |

**Session 2026-07-10 — Phase 16: Dashboard CRUD Completion & Minimalist Redesign:**
- **Audited every dashboard route** against a full CRUD checklist. Found: customers had no Create/Update/soft-delete (Read-only table + detail); entries/payments had Create only, no way to fix or void a bad row; societies had no Delete; staff had no way to edit name/phone/email/society after creation; there was no profile menu or logout anywhere in the dashboard; and no route or action had loading feedback — client mutations went through `useTransition` but rendered no spinner, so the panel looked hung during every save (matches the reported UX complaint).
- **RLS check before writing any code**: confirmed `is_owner()` already grants full `ALL`-command RLS to `customers`, `staff`, `societies`, `entries`, `payments` for both `owner` and `super_admin` (super_admin rows live in `co_owners`, which `is_owner()` already matches). No new migration was needed to close the CRUD gaps.
- **Shell redesign**: `_components/Sidebar.tsx` (collapsible, desktop) + a horizontal-scroll nav for mobile, replacing the old single-row top nav; `_components/ProfileMenu.tsx` — avatar + email/role + **Log out** button, present on every dashboard page via `layout.tsx`.
- **Loading states**: `_components/Skeleton.tsx` + `_components/Spinner.tsx`; added Next.js-native `loading.tsx` to every route segment (`/dashboard`, `/customers`, `/customers/[id]`, `/staff`, `/overdue`, `/settings`, `/admin`) so navigations get an automatic skeleton via React Suspense; every existing form's submit button now shows a spinner + "Saving…"/"Adding…" state instead of just going opaque.
- **Customer CRUD closed**: `AddCustomerButton` (modal create), `CustomerSettingsPanel` (edit all fields + deactivate/reactivate — soft delete via `is_active`, since customers have FK-referencing entries/payments and can't be hard-deleted).
- **Entry/payment CRUD closed**: new `TransactionTable` client component (replacing the static table on the customer detail page) adds per-row **Edit** (reopens a prefilled modal) and **Void** (delete) actions.
- **Society delete added** in `SettingsManager`, with a translated error message instead of a raw Postgres FK-violation string when a society still has customers assigned.
- **Staff edit added**: modal for name/phone/email/society (previously only permission checkboxes and the active toggle were editable); society name now shown inline under each staff row.
- **Mobile app check**: grepped every Flutter CRUD save flow (add entry, record payment, staff add/edit, customer settings) — all already show a loading indicator, so no Flutter changes were needed for the "loaders on CRUD ops" ask.
- **Verification**: `npx tsc --noEmit` and `npx next build` both pass with 0 errors in `web/`. No `lib/` (Flutter) files were touched. Live browser QA against a real Google OAuth session was not performed in this environment (no test credentials available) — flagged in TODO.md as a manual smoke-test item before shipping.
- **Docs**: added a "Web Admin Panel" section to `README.md` covering the landing page, `/dashboard/login`, owner vs super_admin use cases, the full per-page CRUD table, and the profile/logout location; added Phase 16 to `TODO.md`.

**Session 2026-07-09 (2) — Phase 14 Web Admin Panel Completion:**
- **Completed the remaining dashboard routes** in the existing `web/` Next.js app without introducing new dependencies:
  - `/dashboard/customers` — searchable/filterable customer table with society chips, balance columns, and balance-desc ordering.
  - `/dashboard/customers/[id]` — customer ledger with summary cards, transaction history, and owner-side "You Gave"/"You Got" forms that insert through existing Supabase RLS.
  - `/dashboard/customers/[id]/report` — printable/save-as-PDF customer report with the same core summary and transaction layout as the mobile report.
  - `/dashboard/overdue` — threshold-based overdue list grouped by society, CSV export, and direct WhatsApp reminder links.
  - `/dashboard/settings` — vendor profile, UPI, reminder threshold, and society add/rename management.
  - `/dashboard/admin` — super-admin-only operational snapshot gated by `get_my_role() = 'super_admin'`.
- **Dashboard landing upgraded** from three static totals to a working owner console: totals, overdue summary, recent activity feed, and a direct customers CTA.
- **Shared web helpers added** under `web/src/app/dashboard/_lib/` for typed row shapes, balance aggregation, formatting, and reminder URL generation; small reusable stat/empty components added under `_components/`.
- **Verification**: `npm run build` in `web/` passes with Next.js 16.2.6 + Turbopack. No Flutter/Dart files were touched.

**Session 2026-07-09 — Phase 14a: Web Admin Panel Auth + Staff Assignment:**
- **Super-admin authorization design**: Reused the existing `co_owners` table (added `20260521000001_co_owners.sql`) instead of building a parallel access-control system. New migration `supabase/migrations/20260709000000_super_admin_role.sql` adds `co_owners.is_developer boolean`, a `is_super_admin()` SECURITY DEFINER function, and updates `get_my_role()` to return `'super_admin'` for developer-flagged co-owners. Since `is_owner()` already matches any `co_owners` row by email, super-admins get full CRUD via every existing `_owner_all` RLS policy — no new policies needed. Seeded `rohanm789@gmail.com` as the developer account. Applied to local dev DB and pushed to the remote "Hisaab Kitaab" Supabase project (`hodydebjtjejmhnctjlv`).
- **Web admin panel scaffolded** inside the existing `web/` Next.js app under a `/dashboard` path prefix (not a separate app/repo) — keeps one deploy, reuses the Supabase client setup, and avoids colliding with the Santhe Fresh marketing site at `/`.
  - `web/src/proxy.ts` — Next.js 16's `proxy.ts` (the framework renamed/deprecated `middleware.ts` in v16; caught via `web/AGENTS.md`'s warning and verified against the vendored Next docs). Refreshes the Supabase session and blocks any role other than `owner`/`super_admin` from every `/dashboard/*` route; matcher scoped so the public marketing site is untouched.
  - `web/src/lib/supabase/{client,server}.ts` — `@supabase/ssr`-based browser/server clients (new dependency).
  - `/dashboard/login` + `/dashboard/auth/callback` — Google OAuth sign-in flow.
  - `/dashboard` — role-aware nav layout + dashboard page with live totals (outstanding, collected, active customers).
  - `/dashboard/staff` — add staff, assign a society, toggle each of the 8 permissions live, activate/deactivate — all through RLS (owner-only enforced server-side).
- **Fixed a pre-existing seed bug** (unrelated to this feature): `supabase/seed.sql`'s `entries.created_by`/`payments.created_by` referenced a placeholder UUID with no matching `auth.users` row, violating `entries_created_by_fkey` and breaking `supabase db reset` entirely. Added a placeholder `auth.users` row for it.
- **Local dev environment**: Docker wasn't installed on this machine at all — installed Colima + docker CLI via Homebrew. Disabled `[analytics]` in `supabase/config.toml` (Colima can't mount its socket the way Supabase's log-analytics sidecar expects — standard Colima workaround). Edge Functions container still can't start locally under Colima due to a macOS Desktop-folder permission (TCC) — needs a manual grant in System Settings if local Edge Functions are needed; DB/RLS/seed all verified working.
- **New skills installed**: `npx skills add supabase/agent-skills` → `.agents/skills/supabase` + `.agents/skills/supabase-postgres-best-practices` (symlinked into `.claude/skills/`), tracked via `skills-lock.json`.
- **Remaining**: Phase 14b (customer detail pages), 14c (overdue + bulk actions), 14e (`/dashboard/admin` cross-vendor view) not yet built. `NEXT_PUBLIC_SUPABASE_URL`/`NEXT_PUBLIC_SUPABASE_ANON_KEY` still need to be set in `web/.env.local` and Vercel before the panel works end-to-end.

**Session 2026-05-23 (2) — Phase 15b: Razorpay Payment Links + Webhook:**
- **Edge Function updated** (`notify-transaction/index.ts`): Added `generateRazorpayLink()` — calls Razorpay `/v1/payment_links` API (Basic auth, `RAZORPAY_KEY_ID` + `RAZORPAY_KEY_SECRET` from Supabase secrets). Uses `reference_id = customer_id`. Amount = current outstanding balance in paise. Gracefully falls back to the static `pay.santhe.in` placeholder if Razorpay keys are missing or the API call fails. Both `sendEntryNotification` and `sendPaymentReceipt` now generate real Razorpay short URLs when balance > 0.
- **Next.js webhook** (`web/src/app/api/webhooks/razorpay/route.ts`): POST route. Verifies `x-razorpay-signature` HMAC-SHA256 against `RAZORPAY_WEBHOOK_SECRET`. Handles `payment_link.paid` event only — silently ACKs all other events. Extracts `reference_id` (= `customer_id`) + `amount_paid` (paise → rupees). Looks up the most recent entry's `created_by` for the customer (payment attribution), then inserts into `payments` via Supabase service role key. Flutter real-time stream picks up the new row automatically.
- **Dependencies**: Added `@supabase/supabase-js` to `web/package.json`. TypeScript check passes (0 errors).
- **Env templates**: `supabase/.env.local.example` updated with `RAZORPAY_KEY_ID` + `RAZORPAY_KEY_SECRET`. New `web/.env.local.example` with `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `RAZORPAY_WEBHOOK_SECRET`.
- **Status**: Code complete, types clean. See Phase 15b in TODO.md for the 5-step activation checklist (secrets → deploy → webhook registration → env vars → smoke test).

**Session 2026-05-23 — Phase 15: WhatsApp Transaction Notifications (AiSensy):**
- **Architecture**: Designed AiSensy WhatsApp integration. Transactions trigger a Supabase Edge Function (server-side) that calls AiSensy — API key never touches the Flutter client.
- **Edge Function** (`supabase/functions/notify-transaction/index.ts`): Deno function reads `AISENSY_PROJECT_ID` + `AISENSY_API_KEY` from Supabase secrets. Fetches customer `name` + `phone` from DB, computes running balance (sum entries − sum payments), formats date, posts to AiSensy Send Message API with `santhe_transaction_notification` template (6 params: name, transaction type, amount, date, balance, payment link placeholder). Returns typed error codes: `NO_PHONE`, `INVALID_PHONE`, `CUSTOMER_NOT_FOUND`, `AISENSY_FAILED`.
- **Flutter service** (`lib/shared/services/whatsapp_notification_service.dart`): `sendTransactionNotification()` invokes the Edge Function via `supabase.functions.invoke`. Fired as `unawaited()` after transaction save — never blocks the save flow. Maps error codes to user-friendly SnackBar messages.
- **add_items_sheet.dart** + **record_payment_screen.dart**: both call the notification service. `ScaffoldMessenger` captured before any `await` to satisfy `use_build_context_synchronously`.
- **Secrets template**: `supabase/.env.local.example` added; `supabase/.env.local` added to `.gitignore`.
- **Status**: Code complete, `flutter analyze` → 0 issues. **Blocked on AiSensy credentials** — see Phase 15 in TODO.md for the 6-step activation checklist.
- **Razorpay phase deferred**: Payment link generation + webhook-to-Supabase flow tracked as Phase 15b in TODO.md.

**Session 2026-05-21 (2) — Phase 14.0 Santhe Fresh Landing Page + Git security fix:**
- **Landing page plan**: Designed Santhe Fresh brand landing page — fresh & natural visual direction (deep green `#1B5E20`, warm orange `#E65100`, cream), dual audience (consumers + business owners), informational showcase with brief Santhe Ledger callout. Plan refined via Ultraplan and implemented by remote Claude Code session.
- **Web scaffold created**: `web/` directory added with Next.js project (`feat/phase-14-0-web-setup` branch). Phase 14.0 commit: `6d049f3`.
- **Git security fix**: `568a3f8` accidentally committed `.env` (Google OAuth Client ID + Secret). GitHub secret scanning blocked the push. Fixed by:
  - Soft-reset the bad commit, re-staged all changes excluding `.env`
  - Added `.env`, `web/.next/`, `web/node_modules/`, `supabase/.temp/` to `.gitignore`
  - Recommitted clean as `203f996` (no secrets, no build artifacts)
  - Dropped duplicate bad commit from feature branch via `git rebase --onto`
  - Pushed both `main` and `feat/phase-14-0-web-setup` cleanly
- **Action required**: Rotate Google OAuth Client ID + Secret in Google Cloud Console (credentials were in local commit history before fix).
- Branch: `feat/phase-14-0-web-setup` → PR ready at GitHub.

**Session 2026-05-21 — Rebrand to Santhe Ledger:**
- App display name changed to **"Santhe Ledger"** (brand owner: Santhe Fresh). Internal package name (`hisaab_kitaab`) and OAuth scheme (`io.supabase.hisaabkitaab`) unchanged.
- `AndroidManifest.xml`: `android:label` → `"Santhe Ledger"`.
- `pubspec.yaml`: description updated to reflect Santhe Ledger / Santhe Fresh positioning.
- `app.dart`: `MaterialApp.router` title → `"Santhe Ledger"`.
- **Login screen**: hero title → `"Welcome to\nSanthe Ledger"`, subtitle → `"Manage customer accounts, payments and balances."`, added `"by Santhe Fresh"` tagline.
- **Onboarding screen**: app name → `"Santhe Ledger"` + `"by Santhe Fresh"` subtitle, tagline → `"Customer ledger and payment tracking for owners and staff"`.
- **PIN lock screen**: app name → `"Santhe Ledger"` + `"by Santhe Fresh"` subtitle.
- **app_lock_provider**: biometric prompt → `"Unlock Santhe Ledger"`.
- **Home screen**: fallback business name → `"Santhe Ledger"`.
- **PDF invoice helper + PDF report screen**: footer → `"Generated by Santhe Ledger"`.

**Session 2026-05-20 (2) — Transaction Editing feature:**
- **DB migration** (`20260521000000_entry_edits.sql`): Added `edit_count int DEFAULT 0` to `entries`; created `entry_edits` audit table (captures `amount/description/date` before+after per edit, editor name+uid+timestamp); trigger `on_entry_edit_inserted` auto-increments `edit_count`; RLS: owner ALL, staff/customer SELECT; added to `supabase_realtime` publication.
- **New `EditRecord` model** (`lib/core/models/edit_record.dart`): immutable DTO for audit rows with computed `amountChanged`/`descriptionChanged`/`dateChanged` getters and `formattedEditedAt`.
- **Updated `TransactionItem` + `AppEntry`**: added `editCount` field (default 0); `AppEntry.fromJson` reads `edit_count` from DB; `TransactionRepository._buildTimeline` forwards `editCount` into each `TransactionItem`.
- **Updated `EntryRepository`**: added `updateEntry` (fetches current values → inserts audit row → updates entry; trigger handles edit_count) and `getEditHistory` (ordered newest-first).
- **New `EntryEditSheet`** (`lib/features/add_entry/presentation/entry_edit_sheet.dart`): replaces old delete+re-add edit flow. Owner: editable amount/description/date + Save (disabled when no changes) + Delete with confirmation. Staff/customer: read-only. Amber "EDITED" badge in header when `editCount > 0`. Edit history section with amber `_EditHistoryCard` tiles showing who/when/what changed.
- **Updated `TransactionTable`**: long-press menu removed; single tap on "gave" rows opens `EntryEditSheet`; amber "EDITED" pill badge appears on rows with `editCount > 0`; `onEditEntry`/`onDeleteEntry` replaced with `onTapEntry`.
- **Updated `CustomerDetailScreen`**: wired new `_showTransactionSheet`; removed `_confirmDeleteEntry`; removed unused `entry_repository` import.
- Zero analyzer issues.

**Session 2026-05-20 — Bug fixes:**
- **Add Entry modal keyboard UX**: Sheet content (amount field, description, save button) was hidden behind the system numpad. Fixed by using `MediaQuery.viewInsets.bottom` for bottom padding and wrapping the column in `SingleChildScrollView`.
- **Balance card showing ₹0**: `CustomerWithBalance.totalGave/totalGot` are fetched by `watchWithBalance` which only fires on customer row changes — adding entries/payments never triggered a re-fetch. Fixed `_BalanceCard` to compute totals live from `transactionsAsync` (which correctly watches the `entries` table via realtime).

**Phase 6 complete — settings screen redesigned with HKGradientHeader (vendor avatar, business name, UPI ID), grouped settings sections (Business Profile, Reminders, Manage, App, Data), quick-select threshold chips (₹100/200/300/500/1000), Staff Management stub row (owner-only), Societies inline list. Overdue screen redesigned with amber/orange gradient header (`#92400E → #F59E0B`), 3-box summary (Overdue count, Total Due, Can Remind), customers grouped by society with society-level totals, balance progress bar per customer, call button, spinner→checkmark animation on individual WhatsApp sends. Zero analyzer issues.**

**Phase 5 complete — payment screen redesigned with green gradient header showing customer name + outstanding balance, large ₹ amount input, quick-tap chips (₹50/100/200/500/Full balance), Cash/Online payment mode selector, optional note field. Inserts into `payments` via PaymentRepository. Zero analyzer issues.**

**Phase 2 complete — home screen redesigned with HKGradientHeader (business name, role badge, overdue badge, settings/logout actions), summary card (total outstanding + customer count), society chip tabs for filtering, updated CustomerCard (Flat · Name, society subtitle, OVERDUE/SETTLED/DUE badges with amber left border), FAB gated by role/permission. Zero analyzer issues.**

**Phase 4 complete — pickup entry sheet (AddItemsSheet) updated to match design spec. Amount input container now uses `gaveRed` border + `gaveRedLight` fill with red ₹ prefix and amount text. Amber "Past entry" badge appears when the selected date is not today. Save button styled with `gaveRed` background and "YOU GAVE ₹" label. No architectural changes — Riverpod + EntryRepository unchanged. Zero analyzer issues.**

**Phase 3 complete — customer detail screen fully redesigned. Gradient header with customer avatar (HKAvatar), flat tag, name, society, phone; phone call and settings icons. Balance card shows "YOU WILL GET" amount with DUE/SETTLED badge, Total Gave (red) / Total Got (green) stats. Quick actions row: Report, Reminder, CSV export. Transaction history replaced with table-style layout (TransactionTable) — red/green left border per row, You Gave / You Got columns, long-press edit/delete menu. Dual FABs: red "YOU GAVE ₹" + green "YOU GOT ₹". Settings bottom sheet: edit name/flat/phone/society + remove customer (soft delete). Reminder sheet: WhatsApp + SMS with message preview and no-phone warning. Zero analyzer issues.**

---

## Detailed Milestone Notes

### M0 — Project Scaffold
- Flutter project, pubspec dependencies, feature-first folder structure
- Drift DB schema (7 tables), code generation, seed data (5 item types + default settings)
- go_router with `StatefulShellRoute` (Home / Add Entry / Settings)
- Glassmorphism bottom nav shell, Material 3 theme from Stitch mockups

### M1 — Core CRUD
- `CustomerWithBalance` model (balance = totalBilled − totalPaid)
- `TransactionItem` sealed class (`EntryTransaction` + `PaymentTransaction`)
- All DAO methods as `async*` reactive streams
- HomeScreen (SliverAppBar, filter chips, FAB), CustomerCard (Stitch design), AddCustomerSheet
- AddEntryScreen (customer picker) + AddItemsSheet modal (item steppers, custom item, date picker)
- CustomerDetailScreen (balance card, transaction timeline), RecordPaymentScreen (quick chips, mode selector)
- SettingsScreen (business identity, alert threshold)

### M2 — Reminders
- `WhatsAppHelper` — template builder (`{customer_name}`, `{amount}`, `{business_name}`) + `wa.me` deep-link with `whatsapp://` fallback
- `UpiHelper` — `upi://pay` link builder
- `overdueCustomersProvider` — reactive filter against `alertThresholdProvider`
- `OverdueRemindersScreen` — per-card Send Reminder + bulk Send All
- CustomerCard + CustomerDetailScreen app bar WhatsApp buttons live

### M3 — PDF Invoice
- `pdf: ^3.11.1` + `share_plus: ^10.1.4`
- `PdfInvoiceHelper.buildCustomerInvoice()` — blue header, balance strip, entries table, payments table, footer
- `PdfInvoiceHelper.buildMonthlySummary()` — all-customer summary table
- CustomerDetailScreen PDF button (spinner + share sheet)
- SettingsScreen REPORTS card with Export Monthly Summary button

### M4 — Cloud Backup (Google Drive)
- `google_sign_in`, `googleapis`, `extension_google_sign_in_as_googleapis_auth`
- `DriveBackupHelper` singleton — WAL checkpoint, upload/download whole `.db` to Drive `appDataFolder`, file-swap restore
- `BackupNotifier` / `backupProvider` (StateNotifier)
- DATA BACKUP card in SettingsScreen — sign-in flow, Back Up Now (spinner), Restore from Drive (confirm + restart dialog), last backup time

### M4-Adhoc — Missing Functional Requirements
All 9 items built in a single session:
1. **Edit/Delete Customer** — `deleteCustomer` DAO (cascade); `AddCustomerSheet` pre-filled edit mode; CustomerDetailScreen PopupMenu (Edit → sheet, Delete → confirm)
2. **Society Management UI** — `watchSocieties/insert/update/delete` DAOs; `societiesProvider`; Settings Societies section (add/edit/delete dialogs); blocks delete if customers assigned
3. **Customer Search** — search bar on HomeScreen filtering name/flat/phone; works with tab filters; clear button; empty state
4. **Item Rate Config** — `insertItemType/updateItemType/deactivateItemType` DAOs; Settings Item Types & Rates section; prevents removing last active item
5. **Edit/Delete Entry** — `deleteEntry/updateEntryWithItems` DAOs; AddItemsSheet edit mode params; TransactionTimeline entry PopupMenu (Edit/Delete + confirm)
6. **WhatsApp Template Editor** — multi-line TextField, variable `ActionChip`s, `AnimatedBuilder` live preview (WhatsApp green bubble), Reset Default + Save Template; persisted to `whatsapp_template` setting
7. **SQLCipher Encryption** — swapped `sqlite3_flutter_libs` → `sqlcipher_flutter_libs`; `PRAGMA key='hk@pressbook2024!'` as first statement in `NativeDatabase` setup callback
8. **CSV Export** — `CsvExporter` utility (`shareAllCustomers` summary CSV, `shareCustomerTransactions` per-customer CSV); Settings DATA EXPORT button; CustomerDetailScreen popup Export CSV item
9. **Zero-Balance Badge** — CustomerCard: green bordered chip (check_circle + "SETTLED", color #059669) when balance ≤ 0

### M5 — Polish
1. **App Lock (PIN + biometric)** — `local_auth`; `AppLockNotifier` (StateNotifier); `PinLockScreen` (numpad + biometric prompt); `PinSetupSheet` (2-step confirm); lifecycle locking on `paused`; APP LOCK card in Settings (enable/disable + Change PIN)
2. **Onboarding Flow** — 3-screen carousel (`OnboardingScreen`); `onboarding_done` DB flag; shown before lock screen on first ever launch; Skip button
3. **Auto Daily Backup** — `workmanager`; `BackupScheduler` (`scheduleDaily` / `cancel`); `callbackDispatcher` top-level function; Auto Daily Backup toggle in DATA BACKUP settings card
4. **Language Toggle** — `flutter_localizations`; `LocaleNotifier` (StateNotifier); locale persisted to `language` setting; Language card in Settings (English / हिंदी dropdown); wired to `MaterialApp.router` via `locale` prop
5. **Crash Monitoring** — `sentry_flutter`; DSN injected at build time via `--dart-define=SENTRY_DSN=...`; runs in no-op mode if DSN not provided; `tracesSampleRate: 0.2`

---

## Session Log

| Date | Session | What was built | Status after |
|------|---------|----------------|-------------|
| 2026-12-25 02:45 | 47 | Removed dead code, unused icons, old mockups and generated graph files (about 14,200 lines). Fast-forwarded `main` to `feat/mvp-ledger` and pushed both. Added optional `ZOHO_API_BASE` (sandbox) and a dedicated `SEND_BILLS_KEY` for send-bills. | Cleanup is `ad82951`; Zoho changes are in this session's closing commit on `feat/mvp-ledger`. Analyzer 0 issues; 92 Flutter, 7 web and 67 function tests passed. Rohan reported the sandbox payment worked once; not checked in the database. |
| 2026-12-17 | 46 | Checked the live inbound WhatsApp test and added customer reply handling to the backlog. | A signed POST returned HTTP 200 at 15:59:59 IST. No message content was stored. |
| 2026-12-17 | 45 | Confirmed OTP receipt. Published Santhe Ledger with its privacy URL, deployed whatsapp-webhook and subscribed the production WABA and messages field. | Nine tests passed. Meta sample succeeded. Signed delivery simulation returned 200 and bad signature returned 401. No reply inbox implemented. |
| 2026-12-17 | 44 | Registered Santhe Ledger on the production WABA, verified funding and both templates, and activated the rotated system user token in hosted Supabase after revoking the token exposed in diagnostic output. | Meta reported CONNECTED and accepted one direct login_code test. Temporary functions removed. App login and webhooks still need verification. |
| 2026-12-16 01:17 | 43 | Set up closed testing on `feat/mvp-ledger`. App ID renamed to `com.santhefresh.ledger`, anon key build override, upload key created, `/privacy` page and Play graphics added. Applied both 20261214 migrations to hosted, added a test admin and test OTPs, deployed web to santhefresh.com. Completed Play forms and listing. | Release 1 (1.0.0) in Google review. Analyze clean, 92 Flutter tests passed. Edge Functions not redeployed. |
| 2026-12-15 23:17 | 42 | Checked Meta and hosted Supabase on feat/mvp-ledger. Added production checklist and updated handoff. | 92 Flutter, 7 web, 67 Deno and 179 pgTAP checks passed on matched DB image 17.6.1.121. Flutter analysis clean. Webpack build passed. Default DB image crashed on login test. No deployment. |
| 2026-12-15 10:57 | 41 | Checked Santhe Fresh messaging accounts after user confirmed another API provider on `feat/mvp-ledger`. | Only test account visible. Provider and source WABA pending. No migration attempted. |
| 2026-12-15 10:56 | 40 | Attempted Santhe Ledger production registration in Santhe Fresh on `feat/mvp-ledger`. Both test templates active. | Meta #2388103, existing WhatsApp account. No phone verification or Supabase changes. |
| 2026-12-15 08:46 | 39 | Checked hosted Supabase functions and Meta secret names on `feat/mvp-ledger`. Updated WABA handoff. | 17 local tests passed. Only send-sms-hook v3 deployed. Production registration pending Chrome access and SIM confirmation. |
| 2026-12-14 12:20 | 38 | Finished payment-link safeguards on `feat/mvp-ledger`. Added per-resident reservation before Zoho creation, explicit 30-day IST expiry, cancellation status lookup and dashboard alerts. Updated handoff. | 178 rollback-only pgTAP assertions, 67 Deno tests, Deno check/lint, Flutter analysis, web typecheck and Webpack build passed. Earlier 92 Flutter and 7 web tests passed. Live provider and device checks pending. No deployment. |
| 2026-12-14 12:16 | 37 | Security and correctness review on `feat/mvp-ledger`. Updated device storage, ledger pagination, dashboard dependencies, roles, entry audit, statement snapshots and gateway handling. Meta business verified. | 92 Flutter, 7 web, 66 Deno and 172 pgTAP checks passed. Flutter analysis, debug APK, TypeScript, Webpack build and Deno lint/check passed. Turbopack port restricted. SQL rolled back. No deployment. |
| 2026-12-14 01:26 | 36 | Updated handoff on `feat/mvp-ledger` after confirming WhatsApp business verification is in review. | Initial registration ID warning gone after refresh. Test OTP active and revised bill in review. |
| 2026-12-14 01:20 | 35 | Updated handoff on `feat/mvp-ledger`. Revised test `monthly_bill` submitted and confirmed in review. | Meta business verification paused at address selection. No documents uploaded. |
| 2026-12-14 01:14 | 34 | Updated handoff on `feat/mvp-ledger` after checking WhatsApp Manager. | Both English test templates active with quality pending. `monthly_bill` still uses Santhe Fresh laundry wording. No edits to Meta or sends. |
| 2026-12-13 07:19 | 33 | `2f044d4`: side-by-side `.validate` debug build. `592ebf1`: home header redesign (one-line name, avatar menu, split totals, overdue banner), pinned one-line search/filter/society/sort bar, `formatRupees` on home amounts, darker green on cards and WhatsApp/Remind buttons, 48dp chips. | flutter analyze clean, 81 Flutter tests passed. `.validate` build launched on a phone; only the home screen was viewed, nothing tapped |
| 2026-12-13 06:06 | 32 | Committed the dashboard WhatsApp login (`6d9e927`). `.env` and `skills-lock.json` untracked (`d67d1c8`); `supabase/config.toml` stays tracked with Twilio placeholders (`30a6a42`). `e4c0c47`: shared amount formatter on add entry, edit entry and record payment; no time on history rows; `formatIndianPhone` accepts any input and is used on customer detail, Overdue, pending customers and the PDF invoice; "Added by" hidden when the name is missing. | flutter analyze clean, 69 Flutter and 3 web tests, web types and build passed. Not checked on a device. Both Meta templates still in review |
| 2026-12-13 | 31 | Enabled hosted phone auth and deployed and connected the signed send-sms-hook with the Meta test sender. | 15 local tests passed. Public settings confirmed phone enabled and unsigned hook returned 401. Meta token and live OTP tests pending. |
| 2026-12-13 | 30 | Checked hosted OTP prerequisites and role counts. Three dashboard tests passed. | Phone auth disabled, hook undeployed, credentials missing. No live OTP or template change. |
| 2026-12-13 00:11 | 29 | Replaced dashboard Google login with WhatsApp OTP via the existing phone hook. Restricted dashboard to admins and developers and the Admin page to developers. Updated access list to use admins. | Three Node tests, TypeScript and production build passed. Live delivery and account checks pending. |
| 2026-12-13 00:06 | 28 | On `feat/mvp-ledger`, verified hosted Supabase restoration, deactivated one duplicate test customer and preserved its entry. Applied nine migrations and registered one developer and one admin. | All 19 migrations verified, zero active flat conflicts. Admin phone also matches active test staff. Flutter analysis clean. Web phone login and OTP testing pending. |
| 2026-12-12 13:52 | 27 | `59ee869`: Santhe Ledger branding and generic bill wording across the app, report PDF, bill page and dashboard (no "laundry" or "Santhe Fresh"; public site unchanged); `/b` and `/dashboard` get their own title and description through new layouts; fallback business name changed in `send-bills` and in place in the undeployed `20261211000008_bill_page.sql`. Client's new `monthly_bill` text recorded; Meta refused the edit while the template is in review. flutter analyze clean, 59 Flutter and 60 Deno tests and the Next.js build passed; pgTAP not rerun. | Templates still in review |
| 2026-12-12 13:15 | 26 | `eb3d791`: SMS off by default behind flags (Flutter `SMS_ENABLED` dart-define, edge functions `SMS_ENABLED`, web `NEXT_PUBLIC_SMS_ENABLED`); free-text WhatsApp reminders replaced by a WhatsApp button that queues the bill template (customer card, customer detail, Overdue, web overdue); added `font_awesome_flutter`; deleted `whatsapp_helper.dart` and `reminder_sheet.dart`. Meta setup, outside git: Santhe Fresh business portfolio, "Santhe Ledger" app, WhatsApp test number, templates `login_code` and `monthly_bill` submitted on the test account, `hello_world` received on a phone. Meta's WhatsApp MCP server added at local scope. flutter analyze clean, 59 Flutter and 60 Deno tests, web types and build passed. | Templates in review; real number waits on the client |
| 2026-12-11 20:20 | 24 | Splash and unified start screen on `feat/mvp-ledger`: Android launch styling, Flutter splash (`features/splash`), and `/intro` (`features/intro`) with slides on top and phone + OTP sign-in below (`auth/presentation/phone_verification_form.dart`); `login_screen.dart` deleted, `/login` redirects to `/intro`. Router is now `appRouterProvider` and holds startup on `/splash` until auth and the admin onboarding check resolve. Fixed a layout assertion when system animations are off (zero-duration `AnimatedSize`). Tests moved to `phone_verification_form_test.dart` and `startup_splash_test.dart`. Checks: analyze clean, 59 Flutter tests. Medium_Phone emulator: start screen and keyboard state checked; OTP step not reached (hosted Supabase inactive). | Start screen ready; OTP step needs a live backend |
| 2026-12-11 21:00 | 25 | Play Console screenshots: 8 phone shots at 1080×1920 in `docs/play-screenshots/` (start, home, customer, You Gave, You Got, overdue, ledger report, settings), taken on the emulator against local Supabase seed data as the admin (test OTP). Seed dates were shifted +230 days in the local DB only. Six bugs found and logged in STATUS.md. No code changes. | Screenshots ready for upload |
| 2026-12-11 19:07 | 23 | Task 16 preparation on `feat/mvp-ledger`: Android release Internet permission and required upload signing, full list of 17 Edge Function settings, deployment steps and duplicate queries. Verified the APK permission and certificate with a temporary key, and confirmed Gradle requires a signing key. Flutter analyze, 53 Flutter tests, 58 Deno tests, 131 pgTAP tests and Next.js build passed. Hosted Supabase reports `INACTIVE`, and Vercel has no production env vars. | Awaiting Supabase restoration, Play upload key, provider setup and live smoke test |
| 2026-12-11 16:01 | 21 | Tasks 12–14 on `feat/mvp-ledger`, not pushed. `20b32a2`: onboarding reloads app config after login. `1666df0`: STATUS.md handoff rule. Task 12 (`8b07fec`): `whatsapp-webhook` sends one SMS backup per failed WhatsApp bill; SMS send shared in `_shared/bill_sms.ts`. Task 13 (`775ae25`): migration `20261211000006_gateway_payment.sql` (`record_gateway_payment`, paid status final), `zoho-webhook` with Zoho signature check (amounts are rupee strings), send-bills skips bills already paid online. Task 14 (`17ad40c`): `billing_repository.dart`, `bill_results_sheet.dart` (confirm dialog with one request id, live results, Retry failed), Overdue screen header and Send button, per-resident Send bill on customer screen, setting renamed Minimum due, old bulk WhatsApp path removed, migration `20261211000007_bills_realtime.sql`. Local `supabase db reset` run. Checks: 53 Flutter tests, analyze clean, 124 pgTAP, 58 Deno tests. | Tasks 12–14 ✅ |
| 2026-12-11 16:07 | 22 | Task 15 (`d66e691`) on `feat/mvp-ledger`, not pushed. Migration `20261211000008_bill_page.sql`: `get_bill_by_token` (SECURITY DEFINER, anon; rows since balance last zero; pay_url only when link open; pdf_url hidden after expiry). Public page `web/src/app/b/page.tsx` + `not-found.tsx`, at `/b?<token>` to match the SMS link (plan said `/b/[token]`). Deleted `web/src/app/api/webhooks/razorpay/` and `supabase/functions/notify-transaction/`. Removed Razorpay/service-role vars from gitignored `web/.env.local.example`. Checks: 131 pgTAP, 58 Deno tests, `npm run build` passes; page checked locally (open, paid, bad token). | Task 15 ✅ |
| 2026-12-11 11:52 | 20 | Task 10 (`3638bbb`, review fixes `da5536a`): migration `20261211000005_billing.sql` with `bill_batches`, `bills`, `start_bill_batch` (idempotent, advisory lock, 24 h skip), `retry_failed_bills`, `claim_bills`, `bill_batch_summary`, `mark_sms_sent`, cash-cancels-link trigger, private `bills` bucket, `send-bills` cron via vault secrets; pgTAP `06_billing` (27 tests). Task 11 (`4714517`): `send-bills` Edge Function (`worker.ts` + `index.ts`), `_shared/zoho.ts` (rupee amounts, per Zoho payment-links doc), `_shared/bill_pdf.ts` (pdf-lib), `safeEqual` in `verify.ts`, `verify_jwt = false` for send-bills in `config.toml`; 17 Deno tests. Totals: 107 pgTAP, 31 Deno tests pass. | Task 11 review fixes open, then Task 12 |
| 2026-12-11 04:48 | 18 | Implemented MVP ledger Task 7 on `feat/mvp-ledger`: ledger totals, filters and sorting, resident attribution, realtime reads from `customer_balances`, keyboard focus for notes, and removal of automatic WhatsApp on entry/payment saves. Local Supabase pgTAP passed 69 tests. | Task 8 is next |
| 2026-12-11 10:22 | 19 | Task 8 (`987e413`): fixed the `TextDirection` clash with `intl` in `pdf_invoice_helper.dart`; report across residents with date/society filters, totals, PDF and CSV export at `/report`. Task 9 (`e6c2f73`): migration `20261211000004_import.sql` adds `import_residents(jsonb)` (admins only, one transaction, skips existing active flats, opening entry/payment only for new rows, 5,000-row cap); CSV/xlsx parser, import plan, import screen at `/import` (admin-guarded, linked from Settings); added `file_picker` 11.0.3 and `excel` 4.0.6, which downgraded `archive` to 3.6.1 and `image` to 4.3.0. Flutter: 48 tests pass, analyze 0 issues. pgTAP: 80 pass. | Task 10 is next |
| 2026-12-11 | 17 | Design approved; offline entry moved to Phase 2; 16-task build plan `docs/superpowers/plans/2026-12-11-mvp-ledger.md` on branch `feat/mvp-ledger` | Plan ready, build not started |
| 2026-03-30 | 1 | M0 — Flutter scaffold, Drift DB (7 tables + seed), go_router + bottom nav, M3 theme, all placeholder screens | M0 ✅ |
| 2026-03-30 | 2 | M1 — All DAO streams, manual Riverpod providers, HomeScreen, CustomerCard, AddCustomerSheet, AddEntryScreen + AddItemsSheet modal, CustomerDetailScreen, RecordPaymentScreen, SettingsScreen | M1 ✅ |
| 2026-03-30 | 3 | M2 — WhatsAppHelper + UpiHelper, settingsProvider + alertThresholdProvider, overdueCustomersProvider, OverdueRemindersScreen (per-card + bulk Send All), CustomerCard + CustomerDetailScreen WhatsApp buttons live | M2 ✅ |
| 2026-03-30 | 4 | M3 — PdfInvoiceHelper (buildCustomerInvoice + buildMonthlySummary), CustomerDetailScreen PDF button, SettingsScreen REPORTS card; bug fix: useRootNavigator: true on all showModalBottomSheet calls | M3 ✅ |
| 2026-03-31 | 5 | M4 — DriveBackupHelper (WAL checkpoint, upload/download .db to Drive appDataFolder, file-swap restore), BackupNotifier/backupProvider, DATA BACKUP card in SettingsScreen (sign-in, back-up-now, restore + restart dialog); GCP OAuth setup done | M4 ✅ |
| 2026-03-31 | 6 | M4-Adhoc Units 1–9 — Edit/delete customer, society management UI, customer search, item rate config, edit/delete entry, WhatsApp template editor, SQLCipher encryption, CSV export, zero-balance badge | M4-Adhoc ✅ |
| 2026-03-31 | 7 | M5 — App lock (PIN+biometric), onboarding carousel, auto daily backup (workmanager), language toggle (flutter_localizations), crash monitoring (sentry_flutter); also fixed pre-existing missing packages (google_sign_in, googleapis, checkpoint DAO method) | M5 ✅ — ALL DONE |
| 2026-05-19 | 8 | Phase 13 — Complete Drift → Supabase migration: repositories (customer, entry, payment, config, society, staff, transaction), removed Drift/SQLCipher/WorkManager/DriveBackup, rewrote all screens/widgets to use Supabase models, replaced bottom nav shell with hierarchical go_router + auth guard, switched app_lock + locale to shared_preferences, `flutter analyze` = 0 issues | Phase 13 ✅ |
| 2026-05-19 | 9 | Phase 1 — Design system & shared widgets: added semantic color tokens (gaveRed, gotGreen, warnAmber, textSub, textMuted, borderColor, etc.) to AppColors; set scaffoldBackgroundColor to #F0F2F5; created `lib/shared/widgets/` — HKGradientHeader, HKAvatar, HKChip, HKBottomSheet (showHKBottomSheet helper), HKFab (primary/gave/got variants), BalanceCard; `flutter analyze` = 0 issues | Phase 1 ✅ |
| 2026-05-19 | 10 | Phase 8 — Auth screens: enhanced LoginScreen (brand hero, 3 role info cards, register link); created RegistrationScreen (two states: pre-auth Google prompt / post-auth profile form with societies dropdown, name/phone/flat); router redirect updated — UnknownRole→/register, CustomerRole→/ (Phase 10 placeholder); added `selfRegister()` + `isPendingRegistration()` to CustomerRepository; added migration `20260425000002_registration_policies.sql` (societies public read, customer self-insert with is_active=false); `flutter analyze` = 0 issues | Phase 8 ✅ |
| 2026-05-19 | 11 | Phase 5 — Payment screen redesign: green gradient header with customer name + outstanding balance; large ₹ input with green accent border; quick-tap chips ₹50/100/200/500 + Full balance (deduplicated — skips fixed chip if it equals balance); Cash/Online mode toggle only (removed UPI/Other); save button "YOU GOT ₹"; `flutter analyze` = 0 issues | Phase 5 ✅ |
| 2026-05-19 | 12 | Phase 7 — PDF Report Screen: `PdfReportScreen` at `/customer/:id/report`; date range filter (From/To pickers, clear button) filters transactions in memory; invoice preview card (blue gradient header, customer info + period badge, 3 summary boxes, alternating-row transaction table, UPI footer); Export FAB → bottom sheet with Share PDF + Share via WhatsApp (both via share_plus); routed in app_router.dart; `flutter analyze` = 0 issues | Phase 7 ✅ |
| 2026-05-19 | 13 | Phase 9 — Staff Management Screen: `StaffSettingsScreen` at `/staff`; staff cards with purple avatar + initials, name/phone/email, active-permission pills; PopupMenu with Edit/Remove per card; empty state with CTA; `AddEditStaffSheet` (modal bottom sheet) — name/phone/email fields + 8-permission toggle list; add `StaffRepository.update()` for editing; Settings screen Staff Management row wired to `/staff` (was "coming soon"); `flutter analyze` = 0 issues | Phase 9 ✅ |
| 2026-05-19 | 14 | Phase 10 — Customer Home Screen: `CustomerHomeScreen` at `/customer-home`; gradient header with customer avatar, name/flat/society, logout button; balance summary card ("You Owe" / "You're Settled" label, laundry + paid totals); 3-button quick-action row — WhatsApp Pay (disabled when balance=0), Download Report (→ existing pdfReport route), Request SMS; read-only TransactionTable with "YOU OWE" / "YOU PAID" column labels; `TransactionTable` extended with optional `gaveLabel`/`gotLabel` params; router redirect: `CustomerRole` + `/` → `/customer-home`, non-customer + `/customer-home` → `/`; `flutter analyze` = 0 issues | Phase 10 ✅ |
| 2026-05-19 | 15 | Phase 11 — Onboarding Wizard Redesign: replaced 3-page carousel with 6-step wizard (Welcome → Profile → UPI → Societies → Alert Settings → All Set); gradient hero on Welcome with 🧺 emoji + feature bullets; linear progress bar + back button on form steps; live UPI payment link preview; ChoiceChip threshold picker (₹100/200/300/500/1000); society chips add/remove (max 5, Enter key support); summary card on All Set; `onboardingDoneProvider` changed from `FutureProvider<bool>` to synchronous `Provider<bool?>` watching `appConfigProvider`; router extended to redirect OwnerRole to `/onboarding` when `onboardingDone == false`; `_AuthNotifierListenable` listens to both auth and onboarding state; `flutter analyze` = 0 issues | Phase 11 ✅ |

| 2026-12-11 03:01 | 16 | Go-live review and MVP design. Found Supabase project paused, release build debug-signed and missing INTERNET permission, payment-link and webhook bugs. Deleted dead code and 6 unused dependencies (uncommitted earlier, now in `78308b8`). Wrote `docs/superpowers/specs/2026-12-11-mvp-ledger-design.md` (app-first ledger, Meta WhatsApp + MSG91 SMS backup, Zoho Payments, Excel/CSV import, one-tap billing). Added Session End rule to CLAUDE.md, created STATUS.md and removed TODO.md (its phase history is in this log; its setup checklists were superseded by the design and STATUS.md). Researched SMS (MSG91 chosen, Fast2SMS fallback) and gateways (Zoho Payments chosen over Razorpay, Cashfree, PhonePe, PayU, JusPay). Commits 906a995..this one on branch `docs/mvp-ledger-design`, not pushed. | Design awaiting approval |
---

## Key Conventions

- `useRootNavigator: true` on all `showModalBottomSheet` calls (outer scaffold uses `extendBody: true`)
- `ref.read` (not `ref.watch`) inside button/async handlers
- All monetary values are `int` (whole rupees, no decimals)
- IDs are UUID strings — never `int` for customer/entry/payment IDs
- `entry_date` / `payment_date` are DATE — format with `.toIso8601String().substring(0, 10)`
- Supabase anon key lives in `.env` — never in source code, never service-role key in client
- App lock PIN + locale stored in `shared_preferences` (device-local, not Supabase)
- Run `flutter analyze` after every session — must be 0 issues before committing
- To build with Sentry: `flutter run --dart-define=SENTRY_DSN=https://your-dsn@sentry.io/project`

---

## Commands

```bash
flutter run
flutter emulators --launch Pixel_7 && flutter run
flutter pub run build_runner build
flutter analyze
flutter test
```
