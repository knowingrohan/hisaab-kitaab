# Santhe Ledger launch checklist

## WhatsApp for Santhe Fresh

- [x] Meta verified the number ending 7778 and confirmed CONNECTED after Cloud API registration.
- [x] Confirmed production WABA 1210594911389377 and ₹1,000 funding.
- [x] Configured phone ID 1562117136978072 and verified the rotated production token via Graph API.
- [x] Both English templates are active. Confirm delivery and end-to-end login separately.
- [x] Meta confirmed publication of Santhe Ledger on Dec 17. Both WhatsApp scopes were selected for the system user.

### Production templates

| Name | Category | Content |
| --- | --- | --- |
| login_code | Authentication | Use Meta’s authentication preset with Copy code. The login hook sends the same code in body parameter 1 and button 0. |
| monthly_bill | Utility | Hello {{1}}, your bill is ₹{{2}}. View and pay here: {{3}} Thank you for using Santhe Ledger. |

Example bill parameters in order are Asha, 450 and https://example.com/b/demo. Use a working non-customer sample URL on the release domain for submission. The sender supplies whole rupees without a currency symbol and the full URL in the body.

## Backend rollout

- [ ] Pause billing. Back up hosted data and follow the [deployment steps](../README.md#deploying-the-backend) for both December 14 migrations and matching clients. Keep local auth settings off hosted Supabase.
- [ ] Check all names in supabase/functions/.env.example against the release environment. Store credentials outside Git. Confirm the owner can sign in before enabling real traffic.
- [ ] Deploy and verify send-sms-hook, send-bills, whatsapp-webhook and zoho-webhook. Check Vault and cron before resuming billing.
- [x] Verified the hosted whatsapp-webhook callback, subscribed messages and the production WABA, and passed Meta’s sample test. A simulated signed delivery status returned 200 and an invalid signature returned 401.
- [ ] Verify a live bill delivery status when billing is enabled.
- [ ] Set BILL_PAGE_BASE to the released web domain with /b. Confirm ZohoPay.payments.READ, CREATE and UPDATE, ZOHO_TEST_MODE=false and payment_link.paid delivery to https://hodydebjtjejmhnctjlv.supabase.co/functions/v1/zoho-webhook.
- [ ] With approval, test login, bill receipt, payment and duplicate webhook delivery. Verify one ledger credit and reconcile with Khatabook. Check uncertain links in Zoho before retrying.

## Android and Play

- [ ] Replace the emulator URL in the release environment. Verify secure storage upgrade, biometric unlock, role restrictions, imports, PDFs and sharing on a real device.
- [ ] Confirm signing and Play identity. Review docs/play-screenshots against the current build, confirm privacy policy and Data safety declarations, then validate a signed bundle on the internal track.

### Draft store listing

**Santhe Ledger**

Track customer entries, payments and outstanding balances.

Record an entry by customer and date, log cash or online payments, and see which balances are overdue. Find customers by society, review their transaction history and share a statement. Access depends on the role assigned by your business.
