# Status

Updated 2026-12-11 11:52 IST. Goal: launch the MVP ledger app for Santhe Fresh.

## Now

- Tasks 1–11 of the [MVP ledger plan](docs/superpowers/plans/2026-12-11-mvp-ledger.md)
  are committed on local branch `feat/mvp-ledger` (not pushed). The latest are the
  billing schema (Task 10, reviewed and fixed) and the `send-bills` worker (Task 11).
- Task 11 has been reviewed but its fixes are not done (see Bugs, first group).
- Local checks: 107 pgTAP tests and 31 Deno function tests pass; 48 Flutter tests and
  `flutter analyze` were clean at Task 9 (no Dart changed since).
- The remote Supabase project `hodydebjtjejmhnctjlv` was last recorded as paused.

## Next

1. Fix the Task 11 review findings below, then Tasks 12–16 (Meta status webhook with
   SMS backup, Zoho payment webhook, billing in the app, public bill page, signed
   Android release).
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

Task 11 review (send-bills worker), to fix next:
- High: WhatsApp can be sent twice if the function dies after Meta accepts but before
  `wa_message_id` is saved. Add a once-only WhatsApp guard like `mark_sms_sent`.
- High: the cancel sweep retries a link Zoho can't cancel (paid, expired) every minute
  forever and can starve other cancellations. Check the link status, rotate, cap.
- High: a created Zoho link can be orphaned (crash before save, or cancel failing after
  the cash race). Save the link id before cancelling; consider a per-attempt reference.
- Medium: `ensureLink` uses the claim-time link state; re-read it from the DB.
- Medium: an SMS rejected by MSG91 is never retried (`sms_sent_at` stays set).
- Medium: a "Nothing due" skip can leave an open link live (non-cash causes).
- Medium: no fetch timeouts or time budget for 20 sequential bills; one loop error
  leaves the rest stuck 10 minutes; top-level business-name read can break cold start.
- Low: ledger reads cap at 1000 rows per table.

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

- Task 11 against real Zoho, Meta and MSG91 (plan Step 5); only run locally without
  credentials.
- Android device flow, realtime ledger refresh on device, and live WhatsApp/SMS delivery.
- Report PDF/CSV share sheet and the import file picker on an Android device.
- Remote Supabase availability, the existing data duplicate check, and `pg_cron` on remote.
- Khatabook export contents, provider rates in writing, and applicable UPI charges.
