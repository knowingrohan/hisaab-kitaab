# Status

Updated 2026-12-16 01:17 IST. Goal is to launch Santhe Ledger for Santhe Fresh.

## Handoff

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

Edge Functions not redeployed (hosted has only send-sms-hook v3). Redeploy them before any billing.
Reissue legacy bills without snapshots. Staff billing requires both `view_entries` and `send_bills`.
Meta: AiSensy delinked; the Santhe Ledger number ending 7778 still needs a fresh SMS code from the client.
Only Test Messaging Account exists. Callback URL blank. See [production checklist](docs/production-checklist.md).
CLI default DB image 17.6.1.106 crashed in pgTAP; use 17.6.1.121.

Zoho needs ZohoPay.payments.READ, CREATE and UPDATE. Keep ZOHO_TEST_MODE false in production.
Links expire after 30 days. The dashboard flags failed cancellations and unconfirmed creates after ten minutes.
Check each reference in Zoho. Reconcile any payment first. For an active orphan, cancel in Zoho and
confirm closure. Only after verifying no payable link remains, have a service operator clear
`link_pending_since` and set `link_status` to cancelled on the affected unpaid bill before retry.
Never clear an uncertain reservation just because it timed out.

## Now

- On `feat/mvp-ledger`. Waiting on Google review and the client's SMS code.
- Meta verified Santhe Fresh (portfolio 1525141282808860, app 3368502143342586).
  Test account 1198249482858913 has active login_code and monthly_bill templates.
- Flutter `.env` points at local Supabase; web and release builds point at hosted.
  Never push local Supabase auth config to hosted. Back up .env and skills-lock.json before switching to main.
- Untracked `brand/` and `docs/header/` are intentionally excluded.

## Next

1. After approval, install from the testing link and check login, ledger, biometrics and imports.
2. Collect 12 testers opted in for 14 days if the account falls under Google's rule (not checked).
3. With the client, verify the WhatsApp number, add billing and submit both production templates. Bill body is
   "Hello {{1}}, your bill is ₹{{2}}. View and pay here: {{3}} Thank you for using Santhe Ledger."
4. With approval, permanent credentials and README deployment steps for Meta, Zoho, Vault, cron and webhooks.
5. Test payments, reconcile Khatabook, clean out test data before go-live.

## Bugs and requests

- Gateway exceptions need service-side review. Uncertain Zoho creates require manual reconciliation by reference.
- CSV multiline skipped-row numbering, Hindi PDF fonts, obsolete reminder setting, legacy role docs and archive dependency remain.
- Store screenshots are only two (sign-in, settings); the others show a real name as sample data.

## Not verified

Google review result, the Play-installed build, dashboard sign-in on santhefresh.com, live Zoho/Meta/MSG91,
hosted cron, device lock and migration, outdoor home interactions, Android splash, bill sharing and imports,
real accounts, provider rates.
