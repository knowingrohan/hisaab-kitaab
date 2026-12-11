# Status

Updated 2026-12-11 10:22 IST. Goal: launch the MVP ledger app for Santhe Fresh.

## Now

- Tasks 1–9 of the [MVP ledger plan](docs/superpowers/plans/2026-12-11-mvp-ledger.md)
  are committed on local branch `feat/mvp-ledger` (not pushed). The latest two are
  the report across residents with PDF/CSV export (Task 8) and bulk resident import
  with opening balances (Task 9).
- Local checks: 48 Flutter tests and 80 pgTAP tests pass; `flutter analyze` is clean.
- The remote Supabase project `hodydebjtjejmhnctjlv` was last recorded as paused.
- Tasks 10–13 can be built and tested locally; live sends wait on the client setup in Next, item 3.

## Next

1. Task 10: billing schema and the idempotent start, then Tasks 11–16 (send-bills
   worker, Meta status webhook with SMS backup, Zoho payment webhook, billing in the
   app, public bill page, signed Android release).
2. Restore Supabase or create a Mumbai project. Before pushing migrations,
   check existing resident flats and staff phone numbers for duplicates.
3. Client setup: Meta business verification and WhatsApp number, MSG91 DLT
   registration, Zoho Payments verification, bill-page domain, and the resident
   list as CSV/xlsx (Society, Flat, Name, Phone, Balance) for the import.
4. Test with sample residents, then reconcile opening balances against Khatabook.

## Bugs and requests

- Android release manifest lacks INTERNET permission and uses debug signing.
- The web panel still uses Google OAuth and needs an update for phone login.
- The legacy payment link and webhook flow is slated for replacement by Zoho.
  It has gaps in reference uniqueness, duplicate payment protection, link
  cancellation, and the `notify-transaction` caller check.
- Import: skipped-row line numbers drift after a quoted CSV field that spans lines.
- `excel` pins `archive` 3.x (downgraded from 4.0.9); revisit when `excel` moves to archive 4.
- Task 9 was self-reviewed only; no separate code review yet.

## Not verified

- Android device flow, realtime ledger refresh on device, and live WhatsApp/SMS delivery.
- Report PDF/CSV share sheet and the import file picker on an Android device.
- Remote Supabase availability and the existing data duplicate check.
- Khatabook export contents, provider rates in writing, and applicable UPI charges.
