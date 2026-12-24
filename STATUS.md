# Status

Updated 2026-12-25 02:45 IST. Goal is to launch Santhe Ledger for Santhe Fresh.

## Handoff

Last session (2026-12-25) removed dead code and generated files, merged `feat/mvp-ledger` into `main` and pushed
both, then committed the Zoho sandbox support. **Next session: app regression testing, then changes from client
feedback.** The feedback list is not in the repo yet: ask Rohan for it first.

- **Hosted Supabase is on Zoho SANDBOX settings. Do not bill real customers until it is switched** (Next, step 5).
- Sandbox ₹100 test bill `HKF22B97C55D5F`: Rohan says payment "worked only once". Not clear if a second try on the
  same link failed (expected once paid) or if later payments failed: ask. The database was not checked, because
  `supabase db query --linked` was killed twice (exit 137).
- Pushing to GitHub does not deploy: Vercel project `web` has no repo connected. Deploys are by CLI only.

Play and hosted state, as of 2026-12-16 unless noted:

Closed testing 1 (1.0.0) is **in Google review** (India, trader, 3 testers) on the client's personal Play
account 8183237148266684393. App ID is now `com.santhefresh.ledger`. Next step: check Publishing overview.
After approval, testers join at https://play.google.com/apps/testing/com.santhefresh.ledger.

- The app and Google's reviewer use the **hosted** database with test phone OTPs. Codes and expiry
  (1 Jan 2027) are in `~/santhe-backups/test-logins.txt`, outside git. The code in use is guessable and the
  database holds named people: replace it and extend to about 31 Mar, updating Play's Sign-in details too.
  Remove test OTPs and the "Play Tester" admin before go-live.
- Hosted now has all 21 migrations. Pre-change backup is in `~/santhe-backups/`.
- Upload key `~/santhe-release.jks`, passwords in ignored `android/key.properties`. Back both up off this Mac.
- Web deployed to https://santhefresh.com (Vercel project `web`), with `/privacy`. `www` fails TLS.
- Release build needs `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...` for hosted.
- Old Play apps `com.santhefresh.khataapp` (published, cannot be deleted) and `com.appslelo.santhefreshapp`
  (draft) were left untouched.

Hosted has send-sms-hook, whatsapp-webhook, send-bills and zoho-webhook. send-bills uses its own `SEND_BILLS_KEY`,
stored in the vault as `service_role_key`.
Reissue legacy bills without snapshots. Staff billing requires both `view_entries` and `send_bills`.
Meta reports Santhe Ledger ending 7778 VERIFIED and CONNECTED. The production WhatsApp
webhook is deployed. Meta app published and messages subscribed. See [production checklist](docs/production-checklist.md).
CLI default DB image 17.6.1.106 crashed in pgTAP; use 17.6.1.121.

Zoho needs ZohoPay.payments.READ, CREATE and UPDATE. Keep ZOHO_TEST_MODE false in production.
Links expire after 30 days. The dashboard flags failed cancellations and unconfirmed creates after ten minutes.
Check each reference in Zoho. Reconcile any payment first. For an active orphan, cancel in Zoho and
confirm closure. Only after verifying no payable link remains, have a service operator clear
`link_pending_since` and set `link_status` to cancelled on the affected unpaid bill before retry.
Never clear an uncertain reservation just because it timed out.

## Now

- On `feat/mvp-ledger`. Waiting on Google review (last checked 2026-12-16) and on the client feedback list.
- Meta verified Santhe Fresh (portfolio 1525141282808860, app 3368502143342586).
  Production WABA 1210594911389377 has active login_code and monthly_bill templates.
  Phone ID 1562117136978072 is registered. The recipient confirmed the direct OTP test.
- Flutter `.env` points at local Supabase; web and release builds point at hosted.
  Never push local Supabase auth config to hosted. Back up .env and skills-lock.json before switching to main.
- Untracked `brand/` is intentionally excluded.

## Next

1. Regression test the app on a device: login, roles, add/edit entry, payment, report and CSV export, overdue and
   billing, import, staff, settings, app lock. Include staff and settings avatars (initials code changed).
2. Collect the client feedback, agree the list, then make the changes.
3. Sandbox payment: confirm ₹100 under "You Got", balance ₹0 and the bill marked paid. Then send a new bill and pay it.
4. After approval, install from the testing link and check login, ledger, biometrics and imports.
5. Zoho go-live, once the live account is approved: live OAuth client (soid `zohopay.`), remove `ZOHO_API_BASE`, set
   `ZOHO_TEST_MODE=false`, and create a live webhook with its own signing key.
6. Collect 12 testers opted in for 14 days if the account falls under Google's rule (not checked).
7. Verify end-to-end WhatsApp login through hosted Supabase Auth. Bill body is
   "Hello {{1}}, your bill is ₹{{2}}. View and pay here: {{3}} Thank you for using Santhe Ledger."
8. With approval, permanent credentials and README deployment steps for Meta, Zoho, Vault, cron and webhooks.
9. Test payments, reconcile Khatabook, clean out test data before go-live.

## Bugs and requests

- [ ] Client feedback changes: list to come from Rohan.
- [ ] Sandbox payment "worked only once": clarify and reproduce.
- [ ] **Later — WhatsApp customer replies.** Decide whether to add a staff inbox, an automatic reply, or both. The webhook currently acknowledges incoming messages without storing or displaying them or sending a reply.

- Gateway exceptions need service-side review. Uncertain Zoho creates require manual reconciliation by reference.
- CSV multiline skipped-row numbering, Hindi PDF fonts, obsolete reminder setting, legacy role docs and archive dependency remain.
- Store screenshots are only two (sign-in, settings); the others show a real name as sample data.

## Not verified

Sandbox payment in the database (webhook, balance, bill status). The cleaned-up app on a device (automated tests only).
Google review result, the Play-installed build, dashboard sign-in on santhefresh.com, live Zoho/Meta/MSG91,
hosted cron, device lock and migration, outdoor home interactions, Android splash, bill sharing and imports,
real accounts, provider rates.
