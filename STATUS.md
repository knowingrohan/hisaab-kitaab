# Status

Updated 2026-12-11 16:07 IST. Goal: launch the MVP ledger app for Santhe Fresh.

## Handoff

This session finished Task 15 (public bill page, Razorpay and `notify-transaction`
removed), commit `d66e691` on `feat/mvp-ledger` (not pushed). Nothing is mid-task.

**Next step:** start Task 16 (signed Android release and deployment) from the
[plan](docs/superpowers/plans/2026-12-11-mvp-ledger.md).

Things to know:
- The bill page is `/b?<token>`, not `/b/<token>`, because the SMS link puts the token after
  `?` (DLT rule). Set the `BILL_PAGE_BASE` secret to `https://<domain>/b`.
- `NEXT_PUBLIC_*` values are inlined at build time; `web/.env.local` points at the paused
  remote project, so a build from it shows "could not load" until Supabase is live.

State outside git:
- Local Supabase has migration 000008 applied; data is the seed only (test bill deleted).
- Uncommitted on purpose: `.env`, `skills-lock.json`, and a Twilio placeholder in
  `supabase/config.toml`. `web/.env.local.example` was edited but is gitignored.
- Client still owes the Play Console identity verification (photo ID re-upload) and the
  setup in Next step 3.
- Task 14 UI has not been opened on the emulator.

## Now

- Tasks 1–15 of the plan are committed on local branch `feat/mvp-ledger`, not pushed.
- Local checks: 131 pgTAP, 58 Deno function tests, 53 Flutter tests, `flutter analyze` clean,
  `web` builds.
- The remote Supabase project `hodydebjtjejmhnctjlv` was last recorded as paused.

## Next

1. Task 16 (signed Android release and deploy, including the bill page on Vercel).
2. Restore Supabase or create a Mumbai project. Before pushing migrations, check
   existing resident flats and staff phone numbers for duplicates. Create vault
   secrets `project_url` and `service_role_key` or billing never runs.
3. Client setup: Meta business verification and WhatsApp number, MSG91 DLT
   registration, Zoho Payments verification and webhook (`…/functions/v1/zoho-webhook`,
   event `payment_link.paid`, secret as `ZOHO_WEBHOOK_SECRET`), bill-page domain, and the
   resident list as CSV/xlsx (Society, Flat, Name, Phone, Balance).
4. Test with sample residents and Zoho test mode, then reconcile opening balances
   against Khatabook.

## Bugs and requests

- Links that fail to cancel 5 times become `cancel_failed`; the app does not show them
  to the owner yet.
- A Zoho link made just before a worker crash is never sent or cancelled (the webhook
  still credits it). Link expiry not set.
- A Zoho payment with an unknown reference or paise amount is only logged, not stored.
- Overdue card **Remind** button still uses the old manual WhatsApp + UPI message.
- Android release manifest lacks INTERNET permission and uses debug signing (Task 16).
- The web panel still uses Google OAuth and needs an update for phone login.
- Import: skipped-row line numbers drift after a quoted CSV field that spans lines.
- `excel` pins `archive` 3.x; revisit when `excel` moves to archive 4.
- MSG91 bill variables and the Meta bill template order are guesses until approved.
- Bill PDF uses built-in fonts: Hindi text and ₹ print as "?" / "Rs".

## Not verified

- Bill page on a real phone from a real SMS link, and with a real Zoho link and PDF.
- Task 14 billing UI on a device: confirm dialog, live results via realtime, Retry failed,
  staff society scoping.
- Tasks 11–13 against real Zoho, Meta and MSG91; only run locally without credentials.
- Android device flow, realtime ledger refresh on device, live WhatsApp/SMS delivery.
- Report PDF/CSV share sheet and the import file picker on an Android device.
- Remote Supabase availability, the existing data duplicate check, `pg_cron` on remote.
- Khatabook export contents, provider rates in writing, and applicable UPI charges.
