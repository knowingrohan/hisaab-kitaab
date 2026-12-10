# Hisaab Kitaab MVP — ledger app for Santhe Fresh

Date: 2026-12-11. Status: approved 2026-12-11. Plan: `docs/superpowers/plans/2026-12-11-mvp-ledger.md`.
Items marked **(my call)** were not discussed; change any of them.

## Why

Santhe Fresh keeps its laundry accounts in Khatabook (99+ residents named by flat,hundreds of entries a month).
The client asked for their own **mobile app** to keep that ledger and collect dues:
bill everyone above a minimum amount in one tap, with an invoice and a payment link.

## Goals

1. Admin and staff keep the ledger in the Android app.
2. One tap sends invoice PDF + payment link to every resident at or above the minimum due,
   by WhatsApp, with SMS as the backup.
3. Paid links update balances by themselves.
4. Switch from Khatabook starting with each resident's current balance.
5. Everything the admin needs is in the app.

## Not in this release

- Resident login, registration, pickup requests (Phase 2). Existing code is hidden, not deleted.
- Web panel work. It is secondary. The one exception is the public bill page for SMS.
- Old Khatabook history, cashbook, expenses, suppliers, bills, inventory.
- Due dates per resident, recycle bin, iOS.
- Offline entry (Phase 2): the app needs a network. Planned approach: an offline queue
  for new entries and payments only, with an ID made on the phone that the database
  refuses to store twice, and a "pending" mark until the upload.

## Must not happen

- A payment recorded twice, or an opening balance imported twice.
- A resident billed a wrong amount, or billed twice by a double tap.
- Staff reading or changing another society's data.

## Approaches considered

| Approach | Trade-off | Verdict |
|---|---|---|
| Extend the current Flutter + Supabase app | Ledger already exists; login and billing need rework | **Chosen** |
| Rebuild from scratch | Discards a working ledger | Rejected |
| Login: WhatsApp code via Supabase phone auth | Keeps user IDs and access rules; needs Meta approval first | **Chosen** |
| Login: Firebase SMS (as in SociIndex) | Per-SMS cost, paid plan, rewires user identity | Rejected |
| WhatsApp: Meta Cloud API directly | No middleman fee; setup in Meta's screens | **Chosen** |
| WhatsApp: AiSensy | Easier dashboard, extra subscription | Rejected; replace its code |
| SMS: backup when WhatsApp fails (MSG91) | Pays for SMS only when needed; needs DLT registration | **Chosen** |
| SMS: every bill on both channels | More certain to be seen; SMS cost on every bill | Rejected |
| SMS: gateway sends the link itself | No registration; its wording, no login codes | Rejected |
| SMS provider: Fast2SMS | Smaller minimum recharge | Fallback if MSG91 onboarding stalls |
| SMS provider: Twilio | About 30 times the per-SMS price | Rejected |
| Gateway: Zoho Payments | UPI from 0.5% + GST, cards 2% | **Chosen** |
| Gateway: Razorpay | 2% + GST on everything; current code uses it | Rejected; replace its code |
| Gateway: Cashfree | Free up to ₹20 lakh until 31 Mar 2027, then 1.95% | Rejected |
| Gateway: PhonePe, PayU | About 2% | Rejected |
| Gateway: JusPay | Routes between gateways; fees still apply | Rejected |
| Plain UPI link, no gateway | No fee; staff mark every payment by hand | Rejected |

## Roles

| Role | Sees | Can |
|---|---|---|
| Developer | Everything | Everything |
| Admin (Santhe Fresh owner) | All societies | Add societies, staff and admins; import residents; bill; reports; settings |
| Staff | Their assigned society only | Record entries and payments; add residents and bill if permitted |

- People are identified by phone number, replacing email in role matching.
- Developer and first admin are set up in the database. Remove the "first signed-in
  user becomes owner" rule **(my call)**.
- Staff with no society assigned see nothing **(my call)**.
- Society limits are enforced by database access rules, not only on screen.
- A signed-in number with no role sees "Ask Santhe Fresh to add you".
- The app must recognise the developer role (today it does not).

## Login

Supabase phone login with the Send SMS hook: an Edge Function verifies the hook
signature and sends the code with a Meta authentication template. The login screen also
has **Send code by SMS** (MSG91). The builder must confirm how the hook learns which
button was tapped. Codes go only to numbers that have a role, with a resend limit, so
strangers cannot run up message costs **(my call)**.
Add a test number with a fixed code for development **(my call)**.

## Ledger

- Existing: residents, You Gave, You Got (cash/online), note, date, balance, society tabs, search.
- Totals **You'll Get** and **You'll Give**. A negative balance shows as "You'll Give",
  not "Settled".
- Filter: All, You'll Give, You'll Get, Settled.
- Sort: Most recent, Highest amount, Least amount, Name, Oldest.
- Resident rows show who added them **(my call)**.
- The note field is quick to use: staff write piece counts like "19+1".
- Stop the automatic WhatsApp message after every entry and payment.

## Report across residents

Date range (default this month), optional society. Shows total gave, total got, net,
and each entry. Export PDF and CSV (opens in Excel) **(my call: CSV, not .xlsx)**.
Opening-balance entries are left out of these totals. Staff see their society only.

## Admin console: bulk add

Admin picks an `.xlsx` or `.csv` file. Columns:

| Column | Rule |
|---|---|
| Society | Required; unknown names are listed for the admin to add or fix |
| Flat | Required |
| Name | Optional, defaults to the flat |
| Phone | Optional, Indian mobile |
| Balance | Whole rupees. Positive = they owe; negative = advance; empty = 0 |

- Preview first: rows to add, rows skipped and why, total to get and to give.
- A resident with the same society and flat is skipped, so re-importing is safe.
- Saved in one database transaction.
- A positive balance becomes an opening entry, a negative one an opening payment,
  both flagged as opening.
- The developer prepares the file from Khatabook. Check what Khatabook's export
  actually contains (balances, phone numbers) before relying on it.

## Billing

The minimum due is the existing setting (default ₹200). Residents with balance ≥ it
are listed on the Overdue screen.

```
Overdue · minimum due ₹[200]
  87 residents · ₹1,12,400
  3 have no phone number (skipped)
  [ Send bill + payment link to 84 ]
```

- Tap, confirm count and total, done. The server does the work; the phone may close.
- Also a send button on each resident.
- Admin can send to all societies; permitted staff to their own **(my call)**.
- Residents billed in the last 24 hours are skipped **(my call)**.
- Afterwards show sent by WhatsApp, sent by SMS, failed (with reason) and skipped.
  Retry resends failures only.

For each resident the server:

1. Works out the balance from the database, never from the app.
2. Cancels any earlier open payment link, then creates a Zoho Payments link for the
   **full balance** (no part payment, **my call**) with a unique reference.
3. Builds the invoice PDF: business, society, flat, entries since the balance was
   last zero or below with running balance, amount due **(my call)**.
4. Stores it privately and sends a Meta utility template with the PDF attached
   (time-limited URL) and the link.

The send function checks the caller's role and society. Rate limits must not
silently drop residents.

## SMS backup

- Used when WhatsApp rejects a bill, at once or later. Late failures arrive through
  Meta's message-status webhook (an Edge Function that verifies Meta's signature).
- A delivered but unread WhatsApp message does not trigger SMS **(my call)**.
- At most one SMS per resident per bill, even if the webhook repeats.
- SMS cannot carry the PDF. It carries the amount and one link to a **bill page** on a
  Santhe Fresh domain: amount, entries, PDF download and a Pay button (the Zoho Payments
  link) **(my call)**.
- The bill page is a small page in the existing Next.js app. It needs no login, uses a
  long random token, and shows that one bill only. It stops offering payment once the
  link is paid or cancelled.
- The link's fixed part is whitelisted on DLT (dynamic URLs must end in `?`). Operators
  block SMS with unregistered links or wording.

## Payment confirmation

- Zoho Payments webhook as a Supabase Edge Function, so payments do not depend on the
  web panel **(my call)**. It replaces the Razorpay route in Next.js and the Razorpay
  code in `notify-transaction`.
- Verify the signature; one gateway payment ID can create only one payment row.
- The payment is recorded as online with no staff author.
- When staff record a cash payment, cancel that resident's open link. A link paid
  anyway still records, leaving an advance ("You'll Give").

## Release

- Network permission in the release manifest; release signing key (back it up).
- Signed APK shared directly with admin and staff; Play Store later **(my call)**.
- Restore the paused Supabase project, or create a new one in Mumbai.
- Tests for balances, import, webhook repeats, SMS backup sending once, and society
  access rules.

## Switch-over

1. Test with a few made-up residents and Zoho Payments test mode.
2. On the chosen day, stop writing in Khatabook, export, import.
3. Check app totals equal Khatabook's You'll Get and You'll Give.
4. Keep Khatabook read-only for old history.

## Consequence for the web panel

It signs in with Google and matches roles by email, so after the phone-login change
it **will not work** until updated. Data transfer and bulk adding happen through the
app's import in the meantime **(my call)**.

## Needed from the business (start now; approvals take days)

- Meta business verification, and a phone number not currently used on WhatsApp.
- Approval of two templates: login code, and bill with PDF and link.
- Zoho Payments account verification (money goes to Santhe Fresh). Get the 0.5% UPI
  rate confirmed in writing for a laundry business, and ask whether the reported new
  0.4% UPI charge on payments above ₹2,000 is added on top.
- MSG91 account, and DLT registration on one operator portal: business documents, a
  yearly fee (about ₹5,900 per a provider's guide; check on the portal), a sender
  name, templates for login code and bill, and the link whitelisted.
- A domain for the bill page.
- Phone numbers for residents: anyone without one cannot be billed by WhatsApp.
- The list of societies and staff phone numbers.

## Left to the builder

Table and function layout, PDF and spreadsheet libraries, send batching, template
wording, screen details within the existing design system.
