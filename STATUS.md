# Status

Updated 2026-12-14 12:20 IST. Goal is to launch Santhe Ledger for Santhe Fresh.

## Handoff

Security and payment-link fixes are on `feat/mvp-ledger`. No deployment. Local SQL tests rolled back.
Stage both 20261214 migrations with the updated functions, web panel and Flutter app. Pause billing during rollout.
Older clients insert their own audit records and will be denied. Reissue legacy bills without snapshots.
Staff billing requires both `view_entries` and `send_bills`.

Zoho needs ZohoPay.payments.READ, CREATE and UPDATE. Keep ZOHO_TEST_MODE false in production.
Links expire after 30 days. The dashboard flags failed cancellations and unconfirmed creates after ten minutes.
Check each reference in Zoho. Reconcile any payment first. For an active orphan, cancel in Zoho and
confirm closure. Only after verifying no payable link remains, have a service operator clear
`link_pending_since` and set `link_status` to cancelled on the affected unpaid bill before retry.
Never clear an uncertain reservation just because it timed out.

## Now

- Meta verified Santhe Fresh (portfolio 1525141282808860, app 3368502143342586).
  Production registration paused for the client before CAPTCHA and phone verification.
  Test account 1198249482858913 has active login_code and revised monthly_bill last seen in review.
- Hosted Supabase hodydebjtjejmhnctjlv has the previous 19 migrations. Web points there, Flutter uses local Supabase.
  The earlier .validate phone build needs USB and adb reverse tcp:54321 tcp:54321.
  Never push local Supabase auth config to hosted. It contains test OTPs. Back up .env and skills-lock.json before switching to main.
- Untracked docs/header mockups are intentionally excluded.

## Next

1. Verify secure storage migration, biometrics, ledger and billing on Android. Test dashboard role boundaries and WhatsApp OTP before deployment.
2. With the client, register the dedicated SIM as Santhe Ledger, add billing, confirm legal coverage and owner Facebook email.
   Submit both production templates. Bill body is “Hello {{1}}, your bill is ₹{{2}}. View and pay here: {{3}} Thank you for using Santhe Ledger.”
3. With approval create permanent credentials. Follow README deployment steps for Meta, Vercel, Zoho, Vault, cron and webhooks.
4. Test payments and reconcile Khatabook before go-live. Finish Play identity verification, upload signing and screenshots.

## Bugs and requests

- Gateway exceptions need service-side review. Uncertain Zoho creates require manual reconciliation by reference.
- CSV multiline skipped-row numbering, Hindi PDF fonts, obsolete reminder setting, legacy role docs and archive dependency remain.

## Not verified

Live Zoho/Meta/MSG91, hosted cron, device lock and migration, outdoor home interactions, Android splash,
bill sharing and imports, real accounts, provider rates and production signing. Webpack passed, local Turbopack port binding failed.
