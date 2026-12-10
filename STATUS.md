# Status

Updated 2026-12-11 04:48 IST. Goal: launch the MVP ledger app for Santhe Fresh.

## Now

- The MVP design is approved. Offline entry and resident access are in Phase 2.
- Tasks 1–7 of the [MVP ledger plan](docs/superpowers/plans/2026-12-11-mvp-ledger.md)
  are implemented on local branch `feat/mvp-ledger`. This includes phone login,
  developer/admin/staff roles, staff society rules, people management, and the
  ledger totals, filters, sorting and resident creator names. Entry and payment
  saves no longer send automatic WhatsApp messages.
- The remote Supabase project `hodydebjtjejmhnctjlv` was last recorded as paused.
  The local stack passed 69 database tests during Task 7.

## Next

1. Task 8: build the report across residents with PDF and CSV export.
2. Complete bulk resident import, billing and reminders, the public bill page,
   and the signed Android release.
3. Restore Supabase or create a Mumbai project. Before pushing migrations,
   check existing resident flats and staff phone numbers for duplicates.
4. Client setup: Meta business verification and WhatsApp number, MSG91 DLT
   registration, Zoho Payments verification, bill-page domain, and resident
   phone numbers.
5. Test with sample residents, then reconcile opening balances against Khatabook.

## Bugs and requests

- Android release manifest lacks INTERNET permission and uses debug signing.
- The web panel still uses Google OAuth and needs an update for phone login.
- The legacy payment link and webhook flow is slated for replacement by Zoho.
  It has gaps in reference uniqueness, duplicate payment protection, link
  cancellation, and the `notify-transaction` caller check.

## Not verified

- Android device flow, realtime ledger refresh on device, and live WhatsApp/SMS delivery.
- Remote Supabase availability and the existing data duplicate check.
- Khatabook export contents, provider rates in writing, and applicable UPI charges.
