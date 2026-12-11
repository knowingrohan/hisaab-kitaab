# Status

Updated 2026-12-11 20:20 IST. Goal: launch the MVP ledger app for Santhe Fresh.

## Handoff

This session finished the splash and the unified start screen (slides on top, phone and
OTP sign-in below; the separate login screen is gone). On the Medium_Phone emulator the
start screen and keyboard layout look right. The OTP step and post-sign-in routing were not
tried on a device because hosted Supabase is inactive. `site/` (static HTML pages) is
untracked and was left alone; ask the user whether it belongs in the repo. Release signing
still needs the Play upload key.

**Next step:** restore the hosted Supabase project `hodydebjtjejmhnctjlv`, then run
`supabase migration list --linked` and the [duplicate queries](README.md#pre-migration-duplicate-checks).
The CLI reports `INACTIVE` and the linked database connection failed.

State outside git:
- Flutter `.env` points at the emulator's local Supabase. `web/.env.local` points
  at the hosted project. `knowingrohans-projects/web` has no production Vercel env vars.
- Local edits in `.env`, `skills-lock.json`, and `supabase/config.toml` are outside
  the release commit. The Play upload key and `android/key.properties` are pending.

## Now

- Task 16 deployment and end-to-end smoke testing are pending on `feat/mvp-ledger`.
- Local checks passed: 131 pgTAP, 58 Deno tests, 59 Flutter tests, `flutter analyze`,
  Next.js production build, and duplicate queries against the seed data.

## Next

1. Restore Supabase and review the migration list and duplicates before pushing.
2. Confirm the Play upload key or secure backup destination for a new key. The client
   still needs to complete Play Console identity verification.
3. Configure Vercel and deploy the `/b?<token>` page. Configure the Supabase phone
   provider, hooks, Vault and Edge Function secrets, and Meta, MSG91 and Zoho accounts.
   See the [deployment steps](README.md#deploying-the-backend).
4. Build with hosted client settings and the Play upload key. Smoke test login,
   billing, test payments, and SMS fallback before reconciling Khatabook balances.

## Bugs and requests

- Links that fail to cancel 5 times become `cancel_failed`; the app does not show them
  to the owner yet.
- A Zoho link made just before a worker crash is never sent or cancelled (the webhook
  still credits it). Link expiry not set.
- A Zoho payment with an unknown reference or paise amount is only logged, not stored.
- Overdue card **Remind** button still uses the old manual WhatsApp + UPI message.
- The web panel still uses Google OAuth and needs an update for phone login.
- Import: skipped-row line numbers drift after a quoted CSV field that spans lines.
- `excel` pins `archive` 3.x; revisit when `excel` moves to archive 4.
- MSG91 bill variables and the Meta bill template order are guesses until approved.
- Bill PDF uses built-in fonts: Hindi text and ₹ print as "?" / "Rs".
- Found while capturing Play screenshots (2026-12-11, emulator):
  - Amount fields accept letters: "10 shirts, 5 pants" went into the Add Entry
    amount box. `entry_edit_sheet.dart:307`, `add_items_sheet.dart:254` and
    `record_payment_screen.dart:183` set a number keyboard only; add
    `FilteringTextInputFormatter.digitsOnly`.
  - The transaction history shows "12:00 AM" on every past row (`transaction_table.dart:268`
    formats `hh:mm a`). `entry_date` is a date with no time, so drop the time.
  - Phones show raw as "919876543210" on customer detail and Overdue; format as
    "+91 98765 43210".
  - Customer cards say "Added by Unknown" when `createdByName` is null
    (`customer_card.dart:119`); hide the line instead.
  - Record Payment: one tap on "Online" did not switch the mode away from Cash. Not
    confirmed; it may have been a tap timing issue.
  - Home header: the business name wraps to 2 lines next to 4 icon buttons, which looks
    crowded.

## Not verified

- Splash handoff on Android 11 and earlier, and with a live signed-in session.
- Start screen OTP step, resend timer and role routing after sign-in on a device.
- Bill page on a real phone from a real SMS link, and with a real Zoho link and PDF.
- Task 14 billing UI on a device: confirm dialog, live results via realtime, Retry failed,
  staff society scoping.
- Tasks 11–13 against real Zoho, Meta and MSG91; only run locally without credentials.
- Android device flow, realtime ledger refresh on device, live WhatsApp/SMS delivery.
- Report PDF/CSV share sheet and the import file picker on an Android device.
- Remote Supabase availability, the existing data duplicate check, `pg_cron` on remote.
- Khatabook export contents, provider rates in writing, and applicable UPI charges.
