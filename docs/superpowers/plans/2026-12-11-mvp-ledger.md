# MVP Ledger Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Turn the existing Flutter + Supabase app into Santhe Fresh's ledger: phone login, society-scoped staff, Khatabook-style ledger, report, bulk import, one-tap billing with Zoho Payments links over WhatsApp with SMS backup, and a public bill page.

**Architecture:** The Supabase database holds every rule that protects money and data: roles, society scoping, balances, import, one payment per gateway ID, one SMS per bill. Edge Functions (Deno) talk to Meta, MSG91 and Zoho. A `pg_cron` worker sends bills so the phone can close. The Flutter app reads balances from a view and calls RPCs. The Next.js `web/` app gains a single public bill page.

**Tech Stack:** Flutter 3.41 / Riverpod 2 / go_router 14 / supabase_flutter 2; Supabase Postgres 15 + pgTAP (`supabase test db`), `pg_cron`, `pg_net`, Storage; Deno Edge Functions (`npm:standardwebhooks`, `npm:pdf-lib`); Next.js 16 (`web/`).

**Spec:** `docs/superpowers/specs/2026-12-11-mvp-ledger-design.md` (approved 2026-12-11).

## Global Constraints

- Money is whole rupees, `integer` in SQL and `int` in Dart. Gateways get `rupees * 100` paise only at the API call.
- Phone numbers are stored in one form everywhere: 12 digits, `91` + 10-digit mobile (e.g. `919876543210`). This matches `auth.users.phone`.
- Balance = sum(entries.total_amount) − sum(payments.amount). Positive = resident owes ("You'll Get"); negative = advance ("You'll Give"); zero = "Settled".
- Entries and payments flagged `is_opening` count in balances and are left out of report totals.
- Staff see and change only rows of their own `staff.society_id`; staff with none see nothing. This is enforced in RLS.
- Codes are sent only to phone numbers in `admins` or active `staff`.
- Never ship the service-role key, Meta token, MSG91 key or Zoho secrets in Flutter or in `web/` client code. Edge Functions read them from `supabase secrets`.
- `showModalBottomSheet` uses `useRootNavigator: true`. `flutter analyze` reports 0 issues before every commit.
- Resident login, registration and customer home are hidden, not deleted.
- Migrations must apply cleanly on top of the existing remote schema and data.

## Review Focus

1. **Existing data breaks a new unique index.** If the remote DB has two residents with the same society and flat, or two staff with the same phone, the migration fails halfway. Task 3 adds a pre-check query and a dedupe instruction.
2. **The same Zoho webhook delivered twice or concurrently.** Exactly one payment row. Task 13 tests this with two inserts of the same `gateway_payment_id`.
3. **A resident pays the old link after a new bill was sent, or after staff took cash.** The payment still records and the balance can go negative. Task 13 tests a payment against a cancelled bill.
4. **Phone numbers typed as `+91 98765 43210`, `098765-43210` or 10 digits.** All normalise to the same 12 digits. Anything else is rejected, not stored. Tasks 1 and 9 test this.
5. **A billing run larger than one function call can handle (99+ residents), or Meta/Zoho rate-limiting mid-run.** No resident is silently dropped: unsent bills stay `queued` and the next cron tick picks them up. Task 11 tests a claim limit smaller than the batch.

---

## File Structure

```
supabase/
  migrations/
    20261211000000_phone_roles.sql          # admins table, phone roles, get_my_role, drop first-owner rule
    20261211000001_society_rls.sql          # staff society scoping on customers/entries/payments/entry_edits
    20261211000002_ledger_columns.sql       # opening flags, gateway ids, created_by, unique flat, customer_balances view, ledger_report()
    20261211000003_login_requests.sql       # login_code_requests + request_login_code() + login_channel_for()
    20261211000004_import.sql               # import_residents()
    20261211000005_billing.sql              # bill_batches, bills, start_bill_batch(), claim/mark fns, cash trigger, bill page RPC, record_gateway_payment(), cron
  tests/                                    # pgTAP, run with `supabase test db`
    00_helpers.sql  01_roles.test.sql  02_society_rls.test.sql  03_ledger.test.sql
    04_login.test.sql  05_import.test.sql  06_billing.test.sql  07_gateway.test.sql
  functions/
    _shared/phone.ts  meta.ts  msg91.ts  zoho.ts  bill_pdf.ts  verify.ts  db.ts
    send-sms-hook/index.ts                  # Supabase Send SMS hook → WhatsApp or SMS
    send-bills/index.ts                     # cron worker
    whatsapp-webhook/index.ts               # Meta status → SMS backup
    zoho-webhook/index.ts                   # payment confirmation
    tests/*.test.ts                         # deno test
    (delete) notify-transaction/
lib/
  core/utils/phone.dart                     # normalizeIndianPhone
  core/auth/user_role.dart, auth_provider.dart   # Developer/Admin roles, phone OTP
  core/repositories/customer_repository.dart     # reads customer_balances view
  core/repositories/admin_repository.dart        # new
  core/repositories/billing_repository.dart      # new
  core/repositories/report_repository.dart       # new
  features/auth/presentation/login_screen.dart   # phone + code
  features/auth/presentation/no_access_screen.dart  # new
  features/home/ledger_view.dart                 # new: filter/sort/totals (pure)
  features/report/                               # new: report screen + export
  features/import/                               # new: parser, plan, preview screen
  features/reminders/                            # billing UI
  features/staff/                                # phone-based staff + admins
  (delete) shared/services/whatsapp_notification_service.dart
web/src/app/b/[token]/page.tsx                   # public bill page
(delete) web/src/app/api/webhooks/razorpay/route.ts
test/                                            # Flutter tests
```

---

### Task 1: Test harness and phone roles in the database

**Files:**
- Create: `supabase/tests/00_helpers.sql`, `supabase/tests/01_roles.test.sql`, `supabase/migrations/20261211000000_phone_roles.sql`
- Modify: `supabase/seed.sql`, `docs/superpowers/specs/2026-12-11-mvp-ledger-design.md` (status line → "Approved 2026-12-11")

**Interfaces:**
- Produces: `public.normalize_phone(text) returns text` (12 digits or NULL); table `public.admins(id uuid pk, phone text unique not null, name text not null, is_developer boolean not null default false, user_id uuid null references auth.users, created_at)`; `public.my_phone() returns text` (from `auth.users.phone`); `public.is_owner()` = admin match by phone (name kept so existing `_owner_all` policies keep working); `public.is_developer()`; `public.get_my_role()` returns `'developer' | 'admin' | 'staff' | 'unknown'`; `staff.phone` unique and normalised, `staff.email` nullable.
- Test helper: `tests.as_user(phone text)` sets `request.jwt.claims` and `role authenticated` for a user created with that phone, used by every later DB test.

- [ ] **Step 1: Set up tooling.** Start Docker Desktop. Run `brew install deno` and `supabase start`. Expected: `supabase status` prints an API URL. Enable `pg_cron`, `pg_net` and `pgtap` in the first migration (`create extension if not exists ...`).

- [ ] **Step 2: Write the failing tests** in `01_roles.test.sql`. As a plain admin: inserting an admin with `is_developer=false` succeeds, and with `is_developer=true` throws. Also (pgTAP, `begin; select plan(n); ... rollback;`):
  - `normalize_phone('+91 98765 43210') = '919876543210'`, also for `'09876543210'`, `'9876543210'` and `'919876543210'`; `normalize_phone('12345')` IS NULL; `normalize_phone('+1 4155550100')` IS NULL.
  - Admin phone with `is_developer` → `get_my_role() = 'developer'`; plain admin → `'admin'`; active staff → `'staff'`, and their `staff.user_id` gets linked; inactive staff → `'unknown'`; stranger → `'unknown'`.
  - A stranger inserting into `app_config` when the table is empty is denied (`throws_ok`).
  - Inserting staff with phone `'98765 43210'` stores `'919876543210'` (trigger); a second staff with the same phone violates unique.

- [ ] **Step 3: Run** `supabase test db`. Expected: FAIL (`function normalize_phone does not exist`).

- [ ] **Step 4: Write the migration.**
  - `normalize_phone`: strip non-digits; 10 digits starting 6–9 → `'91'||d`; 11 starting `0` → `'91'||substr(d,2)`; 12 starting `91` with the 3rd digit 6–9 → d; else NULL. `IMMUTABLE`.
  - `admins` table: RLS lets `is_owner()` read, insert and delete rows where `is_developer = false`. Only `is_developer()` may write rows with `is_developer = true` (the spec says admins add admins).
  - `co_owners` has emails, not phones, so it stays in place unused. The developer and the first admin come from `seed.sql` locally, and on remote from a one-off `insert into admins` recorded in DEVLOG.
  - Staff: a `BEFORE INSERT OR UPDATE` trigger sets `phone := normalize_phone(phone)` and raises if the result is NULL. Add a unique index on `phone`. Make `email` nullable and drop its unique constraint.
  - `get_my_role()` matches by `my_phone()`.
  - `DROP POLICY config_initial_insert`.
  - Keep the existing `owner` path working for `app_config.owner_uid`. Add `OR EXISTS (select 1 from admins where phone = my_phone())` to `is_owner()`.

- [ ] **Step 5: Update `seed.sql`.** Add a developer admin `919999900001` and an admin `919999900002`. Give staff phones `919999900011` (society 1) and `919999900012` (no society). Add `[auth.sms.test_otp]` in `config.toml` mapping those four numbers to `123456`; this is the spec's test number.

- [ ] **Step 6: Run** `supabase db reset && supabase test db`. Expected: PASS.

- [ ] **Step 7: Commit** `feat(db): phone-based roles, admins table, remove first-owner rule`.

---

### Task 2: Society scoping for staff in RLS

**Files:**
- Create: `supabase/migrations/20261211000001_society_rls.sql`, `supabase/tests/02_society_rls.test.sql`

**Interfaces:**
- Consumes: `tests.as_user`, seed staff from Task 1.
- Produces: `public.my_staff_society() returns uuid` (NULL when there's none); staff policies on `customers`, `entries`, `payments` and `entry_edits` scoped to that society; staff permission key `send_bills` (default false).

- [ ] **Step 1: Write the failing tests.** As staff A (society 1):
  - `count(*)` from customers = number of society-1 customers.
  - Selecting entries of a society-2 customer returns 0 rows.
  - Inserting an entry for a society-2 customer throws.
  - Updating a society-2 customer changes 0 rows.

  As staff B (no society): customers, entries and payments counts are all 0. As admin: all rows are visible.

- [ ] **Step 2: Run** `supabase test db`. Expected: FAIL on the society-2 visibility tests.

- [ ] **Step 3: Write the migration.** Drop and recreate these policies with an added `AND <customer in my_staff_society()>` condition:
  - `customers_staff_read`, `customers_staff_insert`, `customers_staff_update`
  - `entries_staff_read`, `entries_staff_insert`, `entries_staff_update_own`
  - `payments_staff_read`, `payments_staff_insert`, `payments_staff_update_own`
  - `entry_edits_staff_read`

  For entries and payments, check through `customer_id IN (select id from customers where society_id = my_staff_society())`. Drop `customers_self_register` (resident registration is hidden). Add `send_bills: false` to the staff `permissions` column default, and to existing rows via `permissions || '{"send_bills": false}'` where the key is missing.

- [ ] **Step 4: Run tests.** Expected: PASS.

- [ ] **Step 5: Commit** `feat(db): scope staff access to their society`.

---

### Task 3: Ledger columns, balance view and report function

**Files:**
- Create: `supabase/migrations/20261211000002_ledger_columns.sql`, `supabase/tests/03_ledger.test.sql`

**Interfaces:**
- Produces:
  - `entries.is_opening boolean not null default false`
  - `payments.is_opening boolean not null default false`
  - `payments.source text not null default 'staff' check (source in ('staff','gateway','opening'))`
  - `payments.gateway_payment_id text unique`
  - `payments.created_by` nullable, with a check that it's NOT NULL unless `source = 'gateway'`
  - `customers.created_by uuid default auth.uid()`
  - `customers.created_by_name text`, set by a trigger from the `staff` or `admins` name
  - Unique index `customers_society_flat_uniq` on `(society_id, lower(trim(flat_number)))` where `is_active`
  - `customers.phone` normalised by trigger (NULL allowed; non-empty invalid input raises)
  - View `public.customer_balances (customer_id, name, flat_number, society_id, society_name, phone, created_by_name, total_gave int, total_got int, balance int, last_activity date, created_at)` with `security_invoker = true`, active customers only
  - `public.customer_balance(p_customer uuid) returns int`
  - `public.ledger_report(p_from date, p_to date, p_society uuid default null) returns table(kind text, customer_id uuid, name text, flat_number text, society_name text, amount int, on_date date, note text)` with `SECURITY INVOKER`, excluding `is_opening`, ordered by `on_date, name`
  - `customer_balances` added to nothing realtime; the app still listens to the tables

- [ ] **Step 1: Pre-check the remote data.** Restore the Supabase project first (Task 16, step 1, can be done now). Then run in the SQL editor: `select society_id, lower(trim(flat_number)), count(*) from customers where is_active group by 1,2 having count(*)>1;` and `select normalize_phone(phone), count(*) from staff group by 1 having count(*)>1;`. Expected: no rows. If there are rows, stop and ask the user which duplicates to merge or deactivate.

- [ ] **Step 2: Write the failing tests:**
  - A customer with entries 500+300 and payment 200 has `balance = 600` in `customer_balances` and from `customer_balance()`.
  - A customer with only a payment of 100 has `balance = -100`.
  - `ledger_report` for this month excludes an `is_opening` entry and includes a normal one.
  - Staff A sees only society-1 rows in both the view and the report.
  - A payment with `source='staff'` and NULL `created_by` throws.
  - Inserting a second active customer with flat `' b-204 '` in the same society throws.
  - `last_activity` = max of entry and payment dates.

- [ ] **Step 3: Run.** Expected: FAIL.

- [ ] **Step 4: Write the migration.**

- [ ] **Step 5: Run.** Expected: PASS.

- [ ] **Step 6: Commit** `feat(db): opening flags, gateway ids, balance view, report function`.

---

### Task 4: Login code gating and the Send SMS hook

**Files:**
- Create: `supabase/migrations/20261211000003_login_requests.sql`, `supabase/tests/04_login.test.sql`, `supabase/functions/_shared/{phone.ts,meta.ts,msg91.ts,verify.ts,db.ts}`, `supabase/functions/send-sms-hook/index.ts`, `supabase/functions/tests/send_sms_hook.test.ts`, `supabase/functions/tests/phone.test.ts`
- Modify: `supabase/config.toml` (`[auth.sms] enable_signup = true`, `[auth.hook.send_sms] enabled = true, uri = "http://host.docker.internal:54321/functions/v1/send-sms-hook"`, `secrets = "env(SEND_SMS_HOOK_SECRET)"`)

**Interfaces:**
- Produces:
  - Table `login_code_requests(id, phone text, channel text check in ('whatsapp','sms'), created_at)`
  - `public.request_login_code(p_phone text, p_channel text) returns void`, SECURITY DEFINER, granted to `anon`. It normalises the phone and inserts a row only if the phone is an admin or active staff and fewer than 5 rows exist for it in the last hour. It always returns void, so it never reveals whether a number is registered.
  - `public.login_channel_for(p_phone text) returns text`, granted to `service_role` only: the channel of the newest request in the last 10 minutes, else NULL.
  - `_shared/phone.ts`: `normalizeIndianPhone(raw: string): string | null`, same rules as SQL.
  - `_shared/meta.ts`: `sendTemplate(to: string, template: string, components: unknown[]): Promise<{ ok: true; messageId: string } | { ok: false; reason: string }>`
  - `_shared/msg91.ts`: `sendSms(to: string, templateId: string, vars: Record<string,string>): Promise<{ ok: boolean; reason?: string }>`
  - `_shared/verify.ts`: `verifyMetaSignature(body: string, header: string | null, appSecret: string): Promise<boolean>` (HMAC-SHA256, `sha256=` prefix, constant-time compare)
  - The hook flow: verify the Standard Webhooks signature with `SEND_SMS_HOOK_SECRET` (strip `v1,whsec_`). Read `user.phone` and `sms.otp`. Call `login_channel_for`. If NULL → `{ error: { http_code: 403, message: 'Not registered' } }`; `whatsapp` → Meta template `META_LOGIN_TEMPLATE` with the code; `sms` → MSG91 `MSG91_LOGIN_TEMPLATE_ID`. If the send fails → 500 with the reason.

- [ ] **Step 1: Write the failing pgTAP tests.**
  - A stranger's request inserts 0 rows.
  - Staff A's request inserts 1 row with channel `sms`.
  - The 6th request within the hour inserts nothing.
  - `login_channel_for` returns the newest channel, and NULL after 10 minutes (insert a row with `created_at = now() - interval '11 min'`).

- [ ] **Step 2: Write the failing Deno tests.** Inject `fetch` and the DB lookup into a pure `handleHook(req, deps)` exported from `send-sms-hook/index.ts`.
  - A bad signature → 401.
  - Channel NULL → 403 and no send.
  - Channel `whatsapp` → the Meta fake is called with `to = '919876543210'` and the code.
  - Channel `sms` → the MSG91 fake is called.
  - The Meta fake fails → 500.
  - `phone.test.ts` mirrors the SQL normalisation cases.

- [ ] **Step 3: Run** `supabase test db` and `deno test supabase/functions/tests`. Expected: FAIL.

- [ ] **Step 4: Implement.**

- [ ] **Step 5: Run both.** Expected: PASS.

- [ ] **Step 6: Commit** `feat(auth): gated login codes via WhatsApp or SMS hook`.

---

### Task 5: Phone login and roles in the app

**Files:**
- Create: `lib/core/utils/phone.dart`, `lib/features/auth/presentation/no_access_screen.dart`, `test/core/phone_test.dart`, `test/core/user_role_test.dart`
- Modify: `lib/core/auth/user_role.dart`, `lib/core/auth/auth_provider.dart`, `lib/features/auth/presentation/login_screen.dart`, `lib/core/router/app_router.dart`, `lib/core/supabase/supabase_tables.dart`, `lib/features/onboarding/providers/onboarding_provider.dart` (delete `createInitialConfig`)

**Interfaces:**
- Produces:
  - `String? normalizeIndianPhone(String raw)`
  - `sealed class UserRole`: `AdminRole({required bool isDeveloper})` (replaces `OwnerRole`, rename all uses), `StaffRole`, `CustomerRole` (kept, unused), `UnknownRole`
  - `UserRole roleFromRpc(String value, {Map<String,dynamic>? staffRow})` as a pure function
  - `AuthNotifier.requestCode(String phone, LoginChannel channel)`, which calls RPC `request_login_code` then `auth.signInWithOtp(phone: '+$normalized')`
  - `AuthNotifier.verifyCode(String phone, String code)` → `auth.verifyOTP(type: OtpType.sms, ...)`
  - `enum LoginChannel { whatsapp, sms }`
  - Route `/no-access`

- [ ] **Step 1: Write the failing tests.**
  - `normalizeIndianPhone` uses the same cases as Task 1.
  - `roleFromRpc('developer')` is `AdminRole` with `isDeveloper == true`; `'admin'` is an AdminRole that is not a developer.
  - `'staff'` with row `{permissions: {send_bills: true}, society_id: 's1'}` is a StaffRole with `can('send_bills')` and society `s1`.
  - `'customer'` and `'unknown'` → `UnknownRole` (resident login is Phase 2).

- [ ] **Step 2: Run** `flutter test test/core`. Expected: FAIL.

- [ ] **Step 3: Implement the login screen.** It has:
  - A phone field (+91 prefix)
  - **Send code on WhatsApp** (primary) and **Send code by SMS** (secondary) buttons
  - A 6-digit code field
  - A resend button disabled for 30 s
  - Errors: invalid number → "Enter a 10-digit mobile number"; no code within 60 s → "No code? Try SMS"

  Remove Google sign-in.

  Router changes:
  - `UnknownRole` → `/no-access`. That screen shows "Ask Santhe Fresh to add you" and a Sign out button.
  - Remove the `/register` and `/customer-home` redirects. Keep their routes, but unreachable.
  - The onboarding gate applies to `AdminRole`.

- [ ] **Step 4: Run** `flutter test` and `flutter analyze`. Expected: PASS, 0 issues.

- [ ] **Step 5: Manual check.** `flutter run` against local Supabase. Sign in as `9999900011` with code `123456`; the home screen shows society 1 only. Sign in as `9999900003`; it shows no access.

- [ ] **Step 6: Commit** `feat(app): phone login with WhatsApp/SMS code, admin and developer roles`.

---

### Task 6: People management by phone

**Files:**
- Create: `lib/core/repositories/admin_repository.dart`, `lib/features/staff/presentation/admins_section.dart`
- Modify: `lib/core/repositories/staff_repository.dart` (upsert on `phone`, email optional), `lib/features/staff/presentation/widgets/add_edit_staff_sheet.dart` (phone required, validated with `normalizeIndianPhone`; email field removed; society required; `send_bills` toggle), `lib/features/staff/presentation/staff_settings_screen.dart`

**Interfaces:**
- Consumes: `normalizeIndianPhone`; table `admins`.
- Produces: `AdminRepository.watchAll(): Stream<List<AdminMember>>`, `add({required String name, required String phone})`, `remove(String id)`; `AdminMember {id, name, phone, isDeveloper}`.

- [ ] **Step 1: Write a failing widget test** in `test/features/staff/add_edit_staff_sheet_test.dart`. Entering phone `12345` and tapping Save shows "Enter a 10-digit mobile number" and does not call the repository (fake via provider override). Saving with no society selected shows "Choose a society".

- [ ] **Step 2: Run.** Expected: FAIL.

- [ ] **Step 3: Implement.** The admins section is visible to every `AdminRole`. Developer rows are shown read-only and can't be removed, matching the RLS from Task 1.

- [ ] **Step 4: Run** `flutter test` and `flutter analyze`. Expected: PASS.

- [ ] **Step 5: Commit** `feat(app): manage staff and admins by phone number`.

---

### Task 7: Ledger list (totals, filter, sort, labels) and stop auto-messages

**Files:**
- Create: `lib/features/home/ledger_view.dart`, `test/features/home/ledger_view_test.dart`
- Modify: `lib/core/repositories/customer_repository.dart` (`watchAllWithBalance` reads `customer_balances` once per table event instead of three full-table queries), `lib/core/models/customer.dart` (`CustomerWithBalance` gains `lastActivity`, `createdByName`), `lib/features/home/presentation/home_screen.dart`, `lib/features/home/presentation/widgets/customer_card.dart`, `lib/features/add_entry/presentation/add_items_sheet.dart`, `lib/features/payment/presentation/record_payment_screen.dart`
- Delete: `lib/shared/services/whatsapp_notification_service.dart`

**Interfaces:**
- Produces:
  - `enum LedgerFilter { all, youllGive, youllGet, settled }`
  - `enum LedgerSort { recent, highest, least, name, oldest }`
  - `List<CustomerWithBalance> applyLedgerView(List<CustomerWithBalance> rows, {required LedgerFilter filter, required LedgerSort sort, String query = ''})`
  - `({int youllGet, int youllGive}) ledgerTotals(List<CustomerWithBalance> rows)`
  - `String balanceLabel(int balance)` → `"You'll Get"` / `"You'll Give"` / `"Settled"`

- [x] **Step 1: Write the failing tests.** Use rows with balances 600, −100, 0 and 250; names Zed, Amy, Bob and Cy; last activity on days 3, 1, 2 and 4.
  - `ledgerTotals` = `(youllGet: 850, youllGive: 100)`.
  - Filter `youllGive` → only the −100 row; `settled` → only 0; `youllGet` → 600 and 250.
  - Sort `highest` → 600, 250, 0, −100.
  - Sort `least` → reverse of that.
  - Sort `name` → Amy, Bob, Cy, Zed (case-insensitive).
  - Sort `recent` → day 4 first.
  - Sort `oldest` → day 1 first; rows with no activity go last in both.
  - Query `"b-2"` matches on flat, case-insensitive.
  - `balanceLabel(-100)` = `"You'll Give"`.

- [x] **Step 2: Run.** Expected: FAIL.

- [x] **Step 3: Implement the UI.**
  - The summary card shows You'll Get (red, `#C0392B`) and You'll Give (green, `#16A34A`).
  - Filter chips (`HKChip`) and a sort menu sit under the search box.
  - The customer card shows `balanceLabel` and a second line `Added by <name>`.
  - Remove the `notify-transaction` calls and their imports from the entry and payment screens.
  - Keep the note field a single-line `TextField` with `TextInputType.text` and autofocus after the amount, so "19+1" is two taps.

- [x] **Step 4: Run** `flutter test` and `flutter analyze`. Expected: PASS.

- [x] **Step 5: Commit** `feat(app): ledger totals, filters, sort, You'll Give label; stop auto WhatsApp`.

---

### Task 8: Report across residents

**Files:**
- Create: `lib/core/repositories/report_repository.dart`, `lib/features/report/report_summary.dart`, `lib/features/report/presentation/report_screen.dart`, `test/features/report/report_summary_test.dart`
- Modify: `lib/core/router/app_router.dart` (route `/report`, reachable from the home menu), `lib/core/utils/csv_exporter.dart`, `lib/core/utils/pdf_invoice_helper.dart` (add `buildLedgerReportPdf`)

**Interfaces:**
- Consumes: RPC `ledger_report(p_from, p_to, p_society)`.
- Produces:
  - `ReportRow {kind: 'entry'|'payment', name, flatNumber, societyName, amount, onDate, note}`
  - `ReportRepository.fetch(DateTime from, DateTime to, String? societyId): Future<List<ReportRow>>`
  - `({int gave, int got, int net}) summarizeReport(List<ReportRow>)`
  - `String reportToCsv(List<ReportRow>)` with header `Date,Society,Flat,Name,Type,Amount,Note`, dates `yyyy-MM-dd`, and a UTF-8 BOM so Excel shows ₹ correctly
  - `Future<Uint8List> buildLedgerReportPdf(List<ReportRow>, {required DateTimeRange range, String? societyName})`

- [ ] **Step 1: Write the failing tests.**
  - `summarizeReport` of an entry of 500, an entry of 300 and a payment of 200 → `(gave: 800, got: 200, net: 600)`.
  - `reportToCsv` starts with `'﻿Date,Society,Flat,Name,Type,Amount,Note'`.
  - A note containing a comma is quoted.

- [ ] **Step 2: Run.** Expected: FAIL.

- [ ] **Step 3: Implement the report screen.**
  - The date range defaults to the 1st of this month through today.
  - The society dropdown shows "All" plus societies for admins. It is fixed to their society for staff.
  - Show the totals card, then the list.
  - Two buttons: Export PDF and Export CSV, both through `share_plus`.

- [ ] **Step 4: Run** `flutter test` and `flutter analyze`. Expected: PASS.

- [ ] **Step 5: Commit** `feat(app): report across residents with PDF and CSV export`.

---

### Task 9: Bulk add residents with opening balances

**Files:**
- Create: `supabase/migrations/20261211000004_import.sql`, `supabase/tests/05_import.test.sql`, `lib/features/import/import_parser.dart`, `lib/features/import/import_plan.dart`, `lib/features/import/presentation/import_screen.dart`, `test/features/import/import_parser_test.dart`, `test/features/import/import_plan_test.dart`, `test/fixtures/import_sample.csv`
- Modify: `pubspec.yaml` (add `file_picker`, `excel`), `lib/core/router/app_router.dart` (`/import`, admins only, linked from Settings)

**Interfaces:**
- Produces:
  - `List<Map<String,String>> parseImportFile(Uint8List bytes, String fileName)`. It handles `.csv` and `.xlsx` (first sheet), matches headers case-insensitively and trims them, and throws `ImportFormatException(message)` when Society or Flat is missing.
  - `ImportRow {societyId, societyName, flat, name, phone?, balance}`
  - `SkippedRow {line, reason}`
  - `ImportPlan {List<ImportRow> toAdd, List<SkippedRow> skipped, Set<String> unknownSocieties, int totalToGet, int totalToGive}`
  - `ImportPlan buildImportPlan(List<Map<String,String>> rows, {required Map<String,String> societyIdsByLowerName, required Set<String> existingKeys})`. Keys are `'$societyId|${flat.trim().toLowerCase()}'`.
  - RPC `public.import_residents(p_rows jsonb) returns table(added int, skipped int)`: SECURITY DEFINER, raises unless `is_owner()`, runs in one transaction, `INSERT ... ON CONFLICT ON CONSTRAINT/INDEX customers_society_flat_uniq DO NOTHING`, and adds an opening entry (`is_opening`, `description 'Opening balance'`) or opening payment (`source 'opening'`, `is_opening`, mode `cash`) only for newly inserted customers.

- [ ] **Step 1: Write the failing Dart tests** against the fixture (header `Society,Flat,Name,Phone,Balance`).
  - An unknown society goes to `unknownSocieties` and its row is skipped with reason "Unknown society 'X'".
  - An empty flat is skipped with reason "Flat is missing".
  - An empty name defaults to the flat.
  - Phone `98765 43210` becomes `919876543210`; phone `123` is skipped with reason "Phone '123' is not an Indian mobile".
  - Balance `1,250` becomes 1250; `-300` becomes −300; empty becomes 0; `12.5` is skipped with "Balance must be whole rupees".
  - A row whose key is in `existingKeys` is skipped with "Already exists".
  - The same flat twice in the file: the second is skipped with "Duplicate in file".
  - `totalToGet` and `totalToGive` sum the positive balances and the absolute negative balances of `toAdd`.

- [ ] **Step 2: Write the failing pgTAP tests.**
  - Importing 2 rows (balance 500, −200) → added 2. Balances are 500 and −200, and `ledger_report` excludes both.
  - Importing the same rows again → added 0, skipped 2, and the opening rows are not duplicated.
  - Staff calling it → throws.

- [ ] **Step 3: Run** both suites. Expected: FAIL.

- [ ] **Step 4: Implement the import screen.**
  - Pick a file, then show the preview: counts, totals, skipped rows with reasons, and unknown societies with an "Add society" action.
  - **Import N residents** is disabled while unknown societies remain.
  - After import, show "Added N, skipped M".
  - The button is disabled while running, so a double tap can't fire twice; the RPC is idempotent anyway.

- [ ] **Step 5: Run** all tests and `flutter analyze`. Expected: PASS.

- [ ] **Step 6: Commit** `feat: bulk import residents with opening balances`.

---

### Task 10: Billing schema and the idempotent start

**Files:**
- Create: `supabase/migrations/20261211000005_billing.sql`, `supabase/tests/06_billing.test.sql`

**Interfaces:**
- Produces:
  - `bill_batches(id uuid pk, client_request_id uuid unique not null, created_by uuid, society_id uuid null, threshold int, created_at)`
  - `bills`:
    - Identity and link: `id uuid pk`, `batch_id uuid null`, `customer_id uuid not null`, `amount int not null check (> 0)`, `reference text unique not null`, `token text unique not null default encode(gen_random_bytes(24),'hex')`
    - `status text not null check in ('queued','sending','sent_whatsapp','sent_sms','failed','skipped')`, `failure_reason text`
    - `link_status text not null default 'none' check in ('none','open','cancel_requested','cancelled','paid')`, `zoho_link_id text`, `link_url text`
    - `pdf_path text`, `pdf_url text`, `pdf_url_expires_at timestamptz`
    - `wa_message_id text unique`, `sms_sent_at timestamptz`
    - `attempts int not null default 0`, `created_at`, `updated_at`
  - `public.start_bill_batch(p_client_request_id uuid, p_society uuid default null, p_customer uuid default null) returns uuid`:
    - SECURITY DEFINER, idempotent: the same `p_client_request_id` returns the existing batch.
    - Caller must be admin, or staff with `send_bills` whose society equals `p_society`, or who owns the single `p_customer`.
    - Inserts one `queued` bill per active customer with `customer_balance >= threshold` (single-customer mode: balance > 0), a phone, and no bill created in the last 24 h.
    - Customers without a phone become `skipped` "No phone number"; those billed within 24 h become `skipped` "Billed in the last 24 hours".
    - Fires `net.http_post` to `send-bills`.
  - `public.retry_failed_bills(p_batch uuid) returns int`: sets `failed` → `queued`, same caller checks.
  - `public.claim_bills(p_limit int) returns setof bills`: service_role only. `UPDATE ... SET status='sending', attempts=attempts+1 WHERE id IN (SELECT id FROM bills WHERE status='queued' ORDER BY created_at LIMIT p_limit FOR UPDATE SKIP LOCKED) RETURNING *`. It also re-queues `sending` rows older than 10 min with fewer than 3 attempts.
  - `public.bill_batch_summary(p_batch uuid) returns table(status text, count int, total int)`
  - `public.mark_sms_sent(p_bill uuid) returns boolean`: `UPDATE bills SET sms_sent_at = now() WHERE id = p_bill AND sms_sent_at IS NULL RETURNING true`, false when there's no row. Service_role only. This is the once-only SMS guard shared by Tasks 11 and 12.
  - Trigger on `payments` AFTER INSERT when `mode='cash'`: sets `link_status='cancel_requested'` on that customer's bills with `link_status='open'`.
  - Private storage bucket `bills`.
  - `cron.schedule('send-bills','* * * * *', net.http_post to send-bills)`, with the URL and service key read from `vault.decrypted_secrets` (names `project_url`, `service_role_key`).
  - RLS on `bills` and `bill_batches`: admin reads all; staff read their society's rows. No direct writes from clients.

- [ ] **Step 1: Write the failing tests.** Use threshold 200 and society-1 customers with balances 600, 150, 300 (no phone) and 400 (billed 2 h ago).
  - `start_bill_batch(uuid1, society1)` creates 1 queued bill of 600, a skipped "No phone number" bill and a skipped "Billed in the last 24 hours" bill.
  - Calling again with `uuid1` returns the same id and creates no new rows.
  - Staff A without `send_bills` → throws.
  - Staff A with `send_bills` for society 2 → throws.
  - `claim_bills(1)` returns 1 row with status `sending`; a second `claim_bills(1)` returns 0.
  - A cash payment for the billed customer flips `link_status` open → cancel_requested.
  - `mark_sms_sent` is true the first time and false the second.

- [ ] **Step 2: Run.** Expected: FAIL.

- [ ] **Step 3: Write the migration.**

- [ ] **Step 4: Run.** Expected: PASS.

- [ ] **Step 5: Commit** `feat(db): bills, idempotent batch start, claim queue, cash cancels link`.

---

### Task 11: The send-bills worker

**Files:**
- Create: `supabase/functions/_shared/zoho.ts`, `supabase/functions/_shared/bill_pdf.ts`, `supabase/functions/send-bills/index.ts`, `supabase/functions/tests/send_bills.test.ts`

**Interfaces:**
- Consumes: `claim_bills`, `customer_balance`, `sendTemplate`, `sendSms`.
- Produces:
  - `_shared/zoho.ts`:
    - `createPaymentLink({amountRupees, reference, description, phone}): Promise<{id: string; url: string}>`
    - `cancelPaymentLink(id: string): Promise<void>`
    - OAuth refresh-token flow (`ZOHO_CLIENT_ID`, `ZOHO_CLIENT_SECRET`, `ZOHO_REFRESH_TOKEN`, `ZOHO_ACCOUNT_ID`, base `https://payments.zoho.in/api/v1`)
    - Confirm the exact endpoints and field names in Zoho Payments' API docs before coding, and record the doc URL in a comment.
  - `_shared/bill_pdf.ts`: `buildBillPdf(input: {business: string; society: string; flat: string; name: string; rows: {date: string; note: string | null; gave: number; got: number; running: number}[]; amountDue: number}): Promise<Uint8Array>` using `npm:pdf-lib`.
  - `billRows(entries, payments): rows`: the entries since the balance was last zero or below, with a running balance. It's pure; see the algorithm below.
  - `processBill(bill, deps): Promise<BillOutcome>`, where `deps` is `{db, zoho, meta, sms, storage, now}` (all injectable). The steps:
    1. Re-read `customer_balance`. If it's ≤ 0 → `skipped` "Nothing due". Use the fresh balance as the amount and update `bills.amount` if it changed.
    2. Cancel this customer's other bills with `link_status in ('open','cancel_requested')` via Zoho, and set them to `cancelled`.
    3. Create the link with `reference = bill.reference` and set `link_status='open'`.
    4. Build the PDF, upload it to `bills/<customer>/<bill>.pdf`, and create a 30-day signed URL.
    5. Send Meta template `META_BILL_TEMPLATE` with a document header (signed URL) and body params `[name, amount, link_url]`. On ok → `sent_whatsapp` and `wa_message_id`. On a rejection → SMS (step 6).
    6. Do the SMS through `mark_sms_sent` from Task 10 (send only if it returns true). It sends `MSG91_BILL_TEMPLATE_ID` with vars `{amount, url: BILL_PAGE_BASE + '?' + token}` (DLT rule: the dynamic part after `?`). On ok → `sent_sms`, else `failed` with reason `'WhatsApp: X; SMS: Y'`.
    7. Any thrown error → `queued` again if attempts < 3, else `failed` with the message.
  - The worker handler also processes up to 20 bills with `link_status='cancel_requested'` via `cancelPaymentLink`.
  - The handler only accepts requests whose bearer is the service-role key. It claims `CLAIM_LIMIT = 20` bills per call and processes them sequentially. When 20 were claimed, it calls itself again via `fetch` without awaiting, so the queue drains.

`billRows` algorithm: merge entries and payments sorted by (date, created_at). Walk forward keeping a running balance and remember the index after the last point where it was ≤ 0. Return the rows from that index. If the balance never dropped to zero or below, return all rows.

- [ ] **Step 1: Write the failing tests** with fakes.
  - `billRows`: E500 (d1), P500 (d2), E300 (d3), E100 (d4) → 2 rows, running 300 and 400.
  - Balance 0 at processing → skipped "Nothing due", and Zoho is not called.
  - Meta ok → `sent_whatsapp`, one Zoho create, and the PDF was uploaded.
  - Meta rejects → MSG91 called once with a url ending `?<token>` → `sent_sms`.
  - Meta and MSG91 both fail → `failed` with both reasons.
  - Zoho throws on attempt 1 → status `queued`; on attempt 3 → `failed`.
  - An older open bill for the same customer is cancelled before the new link is created (call order asserted).
  - The handler rejects a request without the service key (401).
  - A claim of 20 triggers the self-invoke; a claim of 5 doesn't.

- [ ] **Step 2: Run** `deno test supabase/functions/tests`. Expected: FAIL.

- [ ] **Step 3: Implement.**

- [ ] **Step 4: Run.** Expected: PASS.

- [ ] **Step 5: Manual check** with Zoho test mode and a Meta test number. Run `supabase functions serve` and `select start_bill_batch(gen_random_uuid(), '<society1>');`. Within a minute the test phone gets the PDF and the link.

- [ ] **Step 6: Commit** `feat(billing): send-bills worker with Zoho link, PDF, WhatsApp and SMS fallback`.

---

### Task 12: Meta status webhook → SMS backup once

**Files:**
- Create: `supabase/functions/whatsapp-webhook/index.ts`, `supabase/functions/tests/whatsapp_webhook.test.ts`

**Interfaces:**
- Consumes: `mark_sms_sent` (Task 10), `verifyMetaSignature`, `sendSms`.
- Produces:
  - Webhook: GET answers `hub.challenge` when `hub.verify_token == META_VERIFY_TOKEN`. POST verifies `X-Hub-Signature-256` with `META_APP_SECRET`, then for each `statuses[]` with `status == 'failed'` looks up the bill by `wa_message_id`. If it's `sent_whatsapp` and `mark_sms_sent` returns true, it sends the SMS and sets `sent_sms` or `failed`. `delivered` and `read` are ignored. It always answers 200 after a valid signature, so Meta stops retrying.

- [ ] **Step 1: Write the failing Deno tests.**
    - A bad signature → 401 and no DB call.
    - A `failed` status → one SMS.
    - The same payload delivered twice → still one SMS (the fake DB implements `mark_sms_sent` semantics).
    - A `delivered` status → no SMS.
    - An unknown message id → 200, no SMS.

- [ ] **Step 2: Run.** Expected: FAIL.

- [ ] **Step 3: Implement.** The webhook and `processBill` share the SMS send through `mark_sms_sent`. Extract a `sendBillSms(bill, deps)` helper in `_shared/` if Task 11 inlined it.

- [ ] **Step 4: Run.** Expected: PASS.

- [ ] **Step 5: Commit** `feat(billing): WhatsApp failure webhook sends one SMS backup`.

---

### Task 13: Zoho payment webhook

**Files:**
- Create: `supabase/functions/zoho-webhook/index.ts`, `supabase/functions/tests/zoho_webhook.test.ts`, `supabase/tests/07_gateway.test.sql`
- Modify: billing migration (add `record_gateway_payment`)

**Interfaces:**
- Produces:
  - `public.record_gateway_payment(p_reference text, p_gateway_payment_id text, p_amount int, p_paid_on date) returns text`. It returns `'recorded' | 'duplicate' | 'unknown_reference'`, is service_role only, and runs in one statement:
    - Find the bill by reference.
    - `INSERT INTO payments (customer_id, amount, mode, source, gateway_payment_id, payment_date, created_by) VALUES (..., 'online', 'gateway', ..., NULL) ON CONFLICT (gateway_payment_id) DO NOTHING`.
    - On insert, set `bills.link_status='paid'`.
    - It records even if the bill's link was `cancelled`.
  - Webhook: verify Zoho's signature (header and algorithm from Zoho Payments' webhook docs; put that doc URL in a comment) with `ZOHO_WEBHOOK_SECRET`. Handle only payment-success events. Convert paise to rupees: reject non-integer rupee amounts as `400`, logged. Answer 200 for `recorded` and `duplicate`, and 200 with a logged warning for `unknown_reference`.

- [ ] **Step 1: Write the failing tests.**
  - pgTAP:
    - The same `gateway_payment_id` twice → `'recorded'` then `'duplicate'`, and exactly 1 payment row.
    - A payment against a bill with `link_status='cancelled'` → recorded, and the balance goes negative when cash was already taken.
    - An unknown reference → `'unknown_reference'`, no row.
    - The new payment has `created_by` NULL and `source` 'gateway'.
  - Deno:
    - A bad signature → 401.
    - A valid success payload → `record_gateway_payment` called with rupees (`amount 60000` → `600`).
    - A non-success event → 200, no call.

- [ ] **Step 2: Run.** Expected: FAIL.

- [ ] **Step 3: Implement.**

- [ ] **Step 4: Run.** Expected: PASS.

- [ ] **Step 5: Commit** `feat(billing): Zoho webhook records each gateway payment once`.

---

### Task 14: Billing in the app

**Files:**
- Create: `lib/core/repositories/billing_repository.dart`, `lib/features/reminders/presentation/bill_results_sheet.dart`, `test/features/reminders/billing_preview_test.dart`
- Modify: `lib/features/reminders/presentation/overdue_reminders_screen.dart`, `lib/features/reminders/providers/reminder_providers.dart`, `lib/features/customer_detail/presentation/customer_detail_screen.dart` (per-resident **Send bill**), `lib/features/settings/presentation/settings_screen.dart` (minimum due edits `threshold_amount`)

**Interfaces:**
- Consumes: `start_bill_batch`, `retry_failed_bills`, `bill_batch_summary`, table `bills` (stream).
- Produces:
  - `BillingPreview {int count, int total, int noPhone}`
  - `BillingPreview billingPreview(List<CustomerWithBalance> overdue)`
  - `BillingRepository.start({String? societyId, String? customerId}) → Future<String batchId>`. It generates a `client_request_id` once per confirm dialog, so a retry after a network error reuses it.
  - `watchBatch(String batchId) → Stream<List<BillStatusRow>>`
  - `retryFailed(String batchId)`

- [ ] **Step 1: Write the failing tests.**
  - `billingPreview` over balances 600 (phone), 300 (no phone) and 250 (phone) → `count 2, total 850, noPhone 1`.
  - Widget test: tapping **Send bill + payment link to 2**, then Confirm, then Confirm again quickly calls `start` once (fake repo counts calls).

- [ ] **Step 2: Run.** Expected: FAIL.

- [ ] **Step 3: Implement the screen.**
  - The header matches the spec's mock-up: "Overdue · minimum due ₹200", the count and total, "N have no phone number (skipped)", and the button.
  - The confirm dialog shows the count and total.
  - The results sheet streams counts for sent by WhatsApp, sent by SMS, failed (each with its reason) and skipped. It has a **Retry failed** button.
  - Staff without `send_bills` don't see the button. Staff with it get their society pre-selected and can't change it.
  - Remove the old `WhatsAppHelper.sendReminder` bulk path.

- [ ] **Step 4: Run** `flutter test` and `flutter analyze`. Expected: PASS.

- [ ] **Step 5: Commit** `feat(app): one-tap billing with results and retry`.

---

### Task 15: Public bill page and Razorpay removal

**Files:**
- Create: `web/src/app/b/[token]/page.tsx`, `web/src/app/b/[token]/not-found.tsx`
- Modify: the billing migration (add `get_bill_by_token`), `web/src/proxy.ts` (let `/b/*` through without auth), `supabase/tests/06_billing.test.sql`
- Delete: `web/src/app/api/webhooks/razorpay/route.ts`, `supabase/functions/notify-transaction/`

**Interfaces:**
- Produces: `public.get_bill_by_token(p_token text) returns json`, SECURITY DEFINER and granted to `anon`.
  - It returns `{business, society, flat, name, amount, rows:[{date, note, gave, got, running}], pdf_url, pay_url}` for that one bill, or NULL.
  - `pay_url` is NULL unless `link_status = 'open'`.
  - `pdf_url` is regenerated by the worker only, never by the page. When it has expired, the page shows the rows without a download button.
  - The page reads it with the anon key server-side, sets `export const dynamic = 'force-dynamic'`, and adds a `noindex` meta tag.

- [ ] **Step 1: Write the failing pgTAP tests.**
  - The right token returns the bill with `pay_url`.
  - The same bill after `link_status='paid'` → `pay_url` NULL.
  - A wrong token → NULL.
  - As `anon`, `select * from bills` returns 0 rows.

- [ ] **Step 2: Run.** Expected: FAIL.

- [ ] **Step 3: Implement the page and the function.**
  - The page shows the amount, the rows table, **Download PDF** and **Pay ₹N**.
  - When there's no pay link, it shows "This bill is paid or replaced. Contact Santhe Fresh."

- [ ] **Step 4: Run** `supabase test db`, then `cd web && npm run build`. Expected: PASS, and the build succeeds.

- [ ] **Step 5: Manual check.** Open `http://localhost:3000/b/<token>` from a seeded bill.

- [ ] **Step 6: Commit** `feat(web): public bill page; remove Razorpay and notify-transaction`.

---

### Task 16: Release build and deployment

**Files:**
- Modify: `android/app/src/main/AndroidManifest.xml` (add `<uses-permission android:name="android.permission.INTERNET"/>`), `android/app/build.gradle.kts` (release `signingConfig` from `android/key.properties`), `.gitignore` (`android/key.properties`, `*.jks`), `README.md` (env, secrets, deploy steps), `supabase/functions/.env.example` (list every secret name used above)

**Interfaces:**
- Consumes: everything above.

- [ ] **Step 1: Restore the Supabase project.** Do it in the dashboard (or create a new one in Mumbai and update `.env`), then `supabase link --project-ref <ref>`. Expected: `supabase migration list` shows the remote state.

- [ ] **Step 2: Create the upload key.** `keytool -genkey -v -keystore ~/santhe-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias santhe`. Write `android/key.properties`. Back up the `.jks` and its passwords outside the laptop, and tell the user where.

- [ ] **Step 3: Build.** Run `flutter build apk --release`. Expected: it builds. `aapt dump permissions build/app/outputs/flutter-apk/app-release.apk` lists `INTERNET`, and `apksigner verify --print-certs` shows the santhe certificate, not the debug one.

- [ ] **Step 4: Deploy to remote.**
  - `supabase db push`
  - `supabase secrets set` for every name in `.env.example`
  - `supabase functions deploy send-sms-hook send-bills whatsapp-webhook zoho-webhook --no-verify-jwt`. The hooks and webhooks verify their own signatures; `send-bills` checks the service key.
  - In the dashboard: enable the phone provider, set the Send SMS hook to the function URL with its secret, add test numbers, and set the vault secrets `project_url` and `service_role_key`.
  - In Meta: set the webhook URL and verify token.
  - In Zoho: set the webhook URL and secret.

- [ ] **Step 5: Smoke test end to end.**
  - Sign in on a device by WhatsApp code and by SMS code.
  - Add an entry.
  - Bill one test resident.
  - Pay with Zoho test mode.
  - The balance updates by itself.
  - A failed WhatsApp produces exactly one SMS.

- [ ] **Step 6: Commit** `chore(release): internet permission, release signing, deploy docs`.

---

## After the plan (operations, not code)

Switch-over follows the spec's four steps. Run `supabase test db`, `deno test` and `flutter test` before the switch-over day. The developer prepares the import file from Khatabook's export once its contents are known (STATUS "Not verified").
