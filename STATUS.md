# Status

Updated 2026-12-11 03:01 IST. Goal: launch the MVP ledger app for Santhe Fresh
(pending since May 2026).

## Now

- MVP design written, waiting for approval:
  `docs/superpowers/specs/2026-12-11-mvp-ledger-design.md`.
- Branch `docs/mvp-ledger-design` holds the design and tracking docs (6 commits, not
  pushed, not merged). `main` is 1 commit ahead of origin (`78308b8`), not pushed.
- Tracking files are now only `STATUS.md` and `DEVLOG.md` (`TODO.md` removed).
- `skills-lock.json` has an uncommitted change from installing the agent-browser skill.
- Decided: Android app first (web panel secondary); roles developer > admin > staff;
  residents' login and pickup requests in Phase 2; WhatsApp via Meta directly, SMS
  backup via MSG91; Zoho Payments gateway; opening balances from Khatabook;
  Excel/CSV bulk import; one-tap billing with invoice PDF and payment link.
- Nothing is live. Supabase project `hodydebjtjejmhnctjlv` is paused (INACTIVE).

## Next

1. Approve the design, then write the build plan (superpowers:writing-plans).
2. Client starts approvals now: Meta business verification + WhatsApp number,
   MSG91 account + DLT registration, Zoho Payments verification (confirm 0.5% UPI
   rate in writing), a domain for the bill page, residents' phone numbers.
3. Restore the Supabase project (or create a new one in Mumbai).
4. Build: phone login, society access rules, ledger filters/sort/"You'll Give",
   report, import, billing, SMS backup, Zoho webhook, release signing.
5. Test with made-up residents, then switch over from Khatabook and check totals.

## Bugs and requests

- Release manifest lacks the `INTERNET` permission (only debug/profile have it).
- Release build signed with debug keys.
- Staff can read every society's residents in the database; limited only on screen.
- Any signed-in user can claim owner while `app_config` is empty.
- App does not recognise the `super_admin` role (sends developer to registration).
- Negative balances show as "Settled", not "You'll Give".
- Payment code (to be replaced with Zoho): link reference not unique, webhook can
  record a payment twice, `notify-transaction` does not check the caller, old links stay active.
- Web panel will stop working after the switch to phone login until updated.

## Not verified

- No automated tests exist; the app has not been run on a device this session.
- Gateway and SMS prices are from provider websites on 2026-12-11, not quotes.
- Whether the reported 0.4% UPI charge on payments above ₹2,000 is in force.
- What Khatabook's export contains (balances, phone numbers).
