# Status

Updated 2026-12-11 11:52 IST. Goal: launch the MVP ledger app for Santhe Fresh.

## Now

- Tasks 1–11 of the [MVP ledger plan](docs/superpowers/plans/2026-12-11-mvp-ledger.md)
  are committed on local branch `feat/mvp-ledger` (not pushed). The latest are the
  billing schema (Task 10, reviewed and fixed) and the `send-bills` worker (Task 11).
- Task 11 review findings are fixed (see Bugs, first group, for what is left).
- Local checks: 111 pgTAP tests and 41 Deno function tests pass; 48 Flutter tests and
  `flutter analyze` were clean at Task 9 (no Dart changed since).
- The remote Supabase project `hodydebjtjejmhnctjlv` was last recorded as paused.

## Next

1. Tasks 14–16 (billing in the app, public bill page, signed Android release).
2. Restore Supabase or create a Mumbai project. Before pushing migrations, check
   existing resident flats and staff phone numbers for duplicates. Create vault
   secrets `project_url` and `service_role_key` (the same key as the function's
   `SUPABASE_SERVICE_ROLE_KEY`) or billing never runs.
3. Client setup: Meta business verification and WhatsApp number, MSG91 DLT
   registration, Zoho Payments verification, bill-page domain, and the resident
   list as CSV/xlsx (Society, Flat, Name, Phone, Balance) for the import.
4. Test with sample residents and Zoho test mode, then reconcile opening balances
   against Khatabook.

## Bugs and requests

Task 11 review: fixed, with these limits left open:
- A Zoho link made just before a crash is never sent and never cancelled; the Task 13 webhook
  credits it by reference. Link expiry not set.
- Links that fail to cancel 5 times become `cancel_failed`; Task 14 should show them to the owner.

Task 13 review, left open:
- A Zoho payment with no matching bill reference, or an amount with paise, is only logged
  (function logs), not stored. Our links are whole rupees with our reference, so neither is
  expected; add an unmatched-payments table if one ever shows up.
- `04_login` pgTAP fails locally only because emulator logins left rows in
  `login_code_requests`; `supabase db reset` clears it.

Other:
- Android release manifest lacks INTERNET permission and uses debug signing.
- The web panel still uses Google OAuth and needs an update for phone login.
- The legacy payment link and webhook flow is slated for replacement by Zoho.
- Import: skipped-row line numbers drift after a quoted CSV field that spans lines.
- `excel` pins `archive` 3.x (downgraded from 4.0.9); revisit when `excel` moves to archive 4.
- Task 9 was self-reviewed only.
- MSG91 bill variables (`amount`, `url`) and the Meta bill template order (name,
  amount, link) are guesses until the templates are approved.
- Bill PDF uses built-in fonts: Hindi text and ₹ print as "?" / "Rs".

## Not verified

- Tasks 11–13 against real Zoho, Meta and MSG91 (plan Step 5); only run locally without
  credentials.
- Android device flow, realtime ledger refresh on device, and live WhatsApp/SMS delivery.
- Report PDF/CSV share sheet and the import file picker on an Android device.
- Remote Supabase availability, the existing data duplicate check, and `pg_cron` on remote.
- Khatabook export contents, provider rates in writing, and applicable UPI charges.
