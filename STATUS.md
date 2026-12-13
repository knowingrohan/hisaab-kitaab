# Status

Updated 2026-12-13 07:19 IST. Goal: launch the MVP ledger app for Santhe Fresh.

## Handoff

This session added a `.validate` debug build (`2f044d4`) and redesigned the home header and filter
bar (`592ebf1`). Nothing is half done. The `.validate` app is on the user's phone, signed in as admin
with demo data; it needs USB, the local Supabase and `adb reverse tcp:54321 tcp:54321`.
`docs/header/` holds earlier mock images and is deliberately not committed.

**Next step** Recheck the templates on account `1198249482858913`. `login_code` and `monthly_bill`
were still PENDING on 2026-12-13 06:06. Until `login_code` is approved nobody can sign in to the
new dashboard, so do not deploy it. Once approved, follow Next 1 and test with real accounts:
admins and developers can enter, only developers can open /dashboard/admin, staff are denied.

While waiting: get the user's feedback on the new home screen outdoors, and check the app fixes on
a device.

Do not run `supabase config push` on the hosted project: `config.toml` has test numbers that accept
123456 and placeholder Twilio values. `main` still tracks `.env` and `skills-lock.json`, so back
them up before switching to it.

State outside git:
- Meta: portfolio Santhe Fresh `1525141282808860` (unverified, profile incomplete, the user is
  the only admin); app Santhe Ledger `3368502143342586` (unpublished); test number
  +1 555 636 9048, phone number ID `1530330596825980`.
- Both templates are on the **test** account and must be submitted again on the real one.
- The client changed the `monthly_bill` wording on 2026-12-12. Meta refuses edits while it is in
  review, so the test copy still has the old text. Use this on both accounts:
  `Hello {{1}}, your bill is ₹{{2}}. View and pay here: {{3}} Thank you for using Santhe Ledger.`
- Branding: Santhe Ledger is the app that sends bills, Santhe Fresh is the parent brand. Bills can
  be for anything. The app, bills and dashboard must say only "Santhe Ledger"; the public site
  stays Santhe Fresh. Request "Santhe Ledger" as the WhatsApp sender name, and set the business
  name to it in Settings at go-live, since bills show that value.
- The WhatsApp MCP server is in the user's local Claude config, not the repo.
- Hosted Supabase `hodydebjtjejmhnctjlv` restored and verified 2026-12-12. All 19 migrations verified. One developer and one admin registered; the admin also matches active test staff, and admin takes precedence.
- Flutter `.env` points at the emulator's local Supabase; `web/.env.local` at the hosted
  project. `knowingrohans-projects/web` has no production Vercel env vars.
- `.env` and `skills-lock.json` are gitignored and exist only on this machine. The Play upload key and `android/key.properties` are pending.

## Now

- Task 16 deployment and smoke testing are pending on `feat/mvp-ledger`.
- Waiting on Meta: review of the two templates.
- Waiting on the client: legal name, GST or Udyam certificate, registered address, business
  phone, a new SIM for WhatsApp, a payment card, the owner's Facebook email, and whether the
  laundry is the same legal business as the fruit and vegetable shop.

## Next

1. Hosted phone login and the signed send-sms-hook are enabled with the Meta test sender and login_code (en). Set META_ACCESS_TOKEN and verify template approval and test recipients before testing delivery. Developer, admin and staff-only records exist, each without a matching phone Auth user at last check.
2. When the `monthly_bill` review ends, update it to the client's new wording (see Handoff).
   Once that is approved, send a sample to a phone.
3. With the client's details: complete the Meta profile, verify the business, add the real
   number and payment method, and submit both templates again.
4. With the user's OK, create the permanent token. Set the Supabase secrets
   (`META_LOGIN_TEMPLATE=login_code`, `META_BILL_TEMPLATE=monthly_bill`,
   `META_TEMPLATE_LANG=en`) and the `whatsapp-webhook` URL.
5. Configure Vercel, Zoho, the phone provider, hooks and Vault
   ([deployment steps](README.md#deploying-the-backend)). Confirm the Play upload key; the
   client still has to finish Play Console identity verification.
6. Smoke test login, billing and payments before reconciling Khatabook balances.

## Bugs and requests

- Links that fail to cancel 5 times become `cancel_failed`; the app does not show them
  to the owner yet.
- A Zoho link made just before a worker crash is never sent or cancelled (the webhook
  still credits it). Link expiry not set.
- A Zoho payment with an unknown reference or paise amount is only logged, not stored.
- The "WhatsApp reminder template" setting no longer affects any message; remove it?
- `CLAUDE.md` still describes the old owner/staff/customer roles.
- Import: skipped-row line numbers drift after a quoted CSV field that spans lines.
- `excel` pins `archive` 3.x; revisit when `excel` moves to archive 4.
- MSG91 bill variables and the Meta bill template order are guesses until approved.
- Bill PDF uses built-in fonts: Hindi text and ₹ print as "?" / "Rs".
- Record Payment: a report that "Online" needed two taps did not reproduce in a widget test.
  Recheck on a device.

## Not verified

- New home screen interactions on a device: search widening, society menu, avatar menu, overdue
  banner, keyboard open and landscape. Only the initial screen was viewed.
- The 2026-12-13 app fixes on a device: amount fields, history dates, phone format, "Added by" line.
- Splash handoff on Android 11 and earlier, and with a live signed-in session.
- Start screen OTP step, resend timer and role routing after sign-in on a device.
- Bill page on a real phone from a real SMS link, and with a real Zoho link and PDF.
- Task 14 billing UI on a device: confirm dialog, live results via realtime, Retry failed,
  staff society scoping.
- Tasks 11–13 against real Zoho, Meta and MSG91; only run locally without credentials.
- Android device flow, realtime ledger refresh on device, live WhatsApp/SMS delivery.
- Report PDF/CSV share sheet and the import file picker on an Android device.
- Hosted `pg_cron` configuration.
- Khatabook export contents, provider rates in writing, and applicable UPI charges.
- WhatsApp bill buttons and the SMS-off login screen on a device.
- The Santhe Ledger wording on a device, and pgTAP after the fallback name changed in
  `20261211000008_bill_page.sql` (needs `supabase db reset` locally). Play screenshots that show
  the old wording need retaking.
- `monthly_bill` and `login_code` sends; only Meta's `hello_world` sample has been received.
