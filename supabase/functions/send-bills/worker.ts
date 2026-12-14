// Send-bills worker logic. All I/O is injected (see index.ts) so it can be tested with fakes.
import type { MetaResult } from "../_shared/meta.ts";
import type { SmsResult } from "../_shared/msg91.ts";
import { sendBillSms } from "../_shared/bill_sms.ts";
import { safeEqual } from "../_shared/verify.ts";
import type { BillPdfInput, BillPdfRow } from "../_shared/bill_pdf.ts";

export const CLAIM_LIMIT = 20;
export const MAX_ATTEMPTS = 3;
export const MAX_CANCEL_ATTEMPTS = 5;
// Stop starting new bills after this long; the rest go back to the queue (edge functions get ~150 s).
export const TIME_BUDGET_MS = 90_000;
const PDF_URL_SECONDS = 30 * 24 * 60 * 60;

export interface Bill {
  id: string;
  customer_id: string;
  amount: number;
  reference: string;
  token: string;
  attempts: number;
  link_status: string;
  zoho_link_id: string | null;
  link_url: string | null;
  wa_message_id: string | null;
}

export interface LedgerItem {
  date: string; // yyyy-mm-dd
  created_at: string;
  note: string | null;
  amount: number;
}

export interface Customer {
  name: string;
  flat: string;
  society: string;
  phone: string | null;
}

export interface LinkState {
  link_status: string;
  zoho_link_id: string | null;
  link_url: string | null;
}

export interface LinkToCancel {
  id: string;
  zoho_link_id: string | null;
  cancel_attempts: number;
  link_status?: string;
}

export type BillOutcome = "sent_whatsapp" | "sent_sms" | "failed" | "skipped" | "queued";

export interface WorkerDeps {
  serviceKey: string;
  businessName?(): Promise<string>;
  config: { business: string; metaTemplate: string; smsEnabled: boolean; smsTemplateId: string; billPageBase: string };
  db: {
    balance(customerId: string): Promise<number>;
    customer(customerId: string): Promise<Customer>;
    ledger(customerId: string): Promise<{ entries: LedgerItem[]; payments: LedgerItem[] }>;
    updateBill(billId: string, fields: Record<string, unknown>, expectedLink?: string | null): Promise<void>;
    linkState(billId: string): Promise<LinkState>;
    // Sets link_status 'open' only while it is 'none' or 'cancelled'; false when cash flagged it meanwhile.
    reserveLink(id: string, expiry: string): Promise<boolean>;
    setLinkOpen(billId: string, linkId: string, url: string): Promise<boolean>;
    // Flags an 'open' link for the cancel sweep; no-op otherwise.
    requestCancel(billId: string): Promise<void>;
    otherOpenLinks(customerId: string, billId: string): Promise<LinkToCancel[]>;
    markWaAttempted(billId: string): Promise<boolean>;
    markSmsSent(billId: string): Promise<boolean>;
    claim(limit: number): Promise<Bill[]>;
    // Oldest-touched first, so links that keep failing don't starve the rest.
    cancelRequested(limit: number): Promise<LinkToCancel[]>;
  };
  zoho: {
    create(input: { expiry: string; amountRupees: number; reference: string; description: string; phone: string }): Promise<{ id: string; url: string }>;
    cancel(linkId: string): Promise<void>;
  };
  meta(to: string, template: string, components: unknown[]): Promise<MetaResult>;
  sms(to: string, templateId: string, vars: Record<string, string>): Promise<SmsResult>;
  storage: {
    upload(path: string, bytes: Uint8Array): Promise<void>;
    signedUrl(path: string, seconds: number): Promise<string>;
  };
  buildPdf(input: BillPdfInput): Promise<Uint8Array>;
  selfInvoke(): void;
  now(): Date;
}

// Rows since the balance was last zero or below, with a running balance.
export function billRows(entries: LedgerItem[], payments: LedgerItem[]): BillPdfRow[] {
  const all = [
    ...entries.map((e) => ({ ...e, gave: e.amount, got: 0 })),
    ...payments.map((p) => ({ ...p, gave: 0, got: p.amount })),
  ].sort((a, b) => a.date.localeCompare(b.date) || a.created_at.localeCompare(b.created_at));

  let running = 0;
  let start = 0;
  const rows = all.map((r, i) => {
    running += r.gave - r.got;
    if (running <= 0) start = i + 1;
    return { date: r.date, note: r.note, gave: r.gave, got: r.got, running };
  });
  return rows.slice(start);
}

const message = (e: unknown) => (e instanceof Error ? e.message : String(e));

// Cancels one link. On failure it stays 'cancel_requested' for the sweep, until the cap marks it
// 'cancel_failed' (paid or expired links can't be cancelled; Task 13 marks paid ones 'paid').
async function cancelLink(b: LinkToCancel, deps: WorkerDeps): Promise<boolean> {
  if (b.link_status === "cancel_failed") return false;
  try {
    if (b.zoho_link_id) await deps.zoho.cancel(b.zoho_link_id);
    await deps.db.updateBill(b.id, { link_status: "cancelled" }, b.zoho_link_id);
    return true;
  } catch (e) {
    const tries = b.cancel_attempts + 1;
    console.error("cancel link failed", b.id, tries, message(e));
    await deps.db.updateBill(b.id, {
      link_status: tries >= MAX_CANCEL_ATTEMPTS ? "cancel_failed" : "cancel_requested",
      cancel_attempts: tries,
    }, b.zoho_link_id);
    return false;
  }
}

async function cancelOtherLinks(bill: Bill, deps: WorkerDeps): Promise<void> {
  for (const other of await deps.db.otherOpenLinks(bill.customer_id, bill.id)) {
    if (!await cancelLink(other, deps)) throw new Error("Earlier payment link could not be cancelled");
  }
}

// Returns the link URL, or null when cash was recorded while sending (link cancelled, bill re-queued).
async function ensureLink(bill: Bill, amount: number, customer: Customer, deps: WorkerDeps): Promise<string | null> {
  const link0 = await deps.db.linkState(bill.id); // fresh: cash may have flagged it since the claim
  if (link0.link_status === "paid") throw new Error("Already paid online");
  if (link0.link_status === "cancel_failed") throw new Error("Earlier payment link could not be cancelled");
  // bill.amount is what the existing link was made for.
  if (link0.link_status === "open" && link0.zoho_link_id && link0.link_url && amount === bill.amount) {
    return link0.link_url;
  }
  if (link0.zoho_link_id && ["open", "cancel_requested"].includes(link0.link_status)) {
    await deps.zoho.cancel(link0.zoho_link_id); // stale amount or cash; throws -> bill retried later
    await deps.db.updateBill(bill.id, { link_status: "cancelled" }, link0.zoho_link_id);
  } else if (link0.link_status === "cancel_requested") {
    // Cash came in before any link existed; the fresh balance already accounts for it.
    await deps.db.updateBill(bill.id, { link_status: "none" });
  }
  if (amount !== bill.amount) await deps.db.updateBill(bill.id, { amount });
  const expiry = new Date(deps.now().getTime() + (30 * 24 + 5.5) * 3600000).toISOString().slice(0, 10);
  if (!await deps.db.reserveLink(bill.id, expiry)) {
    throw new Error("Check payment link in Zoho before retrying: " + bill.reference);
  }
  const link = await deps.zoho.create({
    expiry,
    amountRupees: amount,
    reference: bill.reference,
    description: `${deps.config.business} bill ${customer.flat}`,
    phone: customer.phone ?? "",
  });
  if (await deps.db.setLinkOpen(bill.id, link.id, link.url)) return link.url;
  // Cash flagged the bill mid-send: record the new link first so its cancel can't be lost.
  await deps.db.updateBill(bill.id, { status: "queued", link_status: "cancel_requested", link_pending_since: null, zoho_link_id: link.id, link_url: null });
  await cancelLink({ id: bill.id, zoho_link_id: link.id, cancel_attempts: 0 }, deps);
  return null;
}

async function uploadPdf(bill: Bill, amount: number, customer: Customer, deps: WorkerDeps): Promise<void> {
  const { entries, payments } = await deps.db.ledger(bill.customer_id);
  const rows = billRows(entries, payments);
  if (rows.at(-1)?.running !== amount) throw new Error("Balance changed during billing");
  const bytes = await deps.buildPdf({
    business: deps.config.business, society: customer.society, flat: customer.flat,
    name: customer.name, rows, amountDue: amount,
  });
  const path = `${bill.customer_id}/${bill.id}.pdf`;
  await deps.storage.upload(path, bytes);
  const url = await deps.storage.signedUrl(path, PDF_URL_SECONDS);
  const expires = new Date(deps.now().getTime() + PDF_URL_SECONDS * 1000).toISOString();
  await deps.db.updateBill(bill.id, { pdf_path: path, pdf_url: url, pdf_url_expires_at: expires,
    recipient_phone: customer.phone,
    bill_snapshot: { business: deps.config.business, society: customer.society, flat: customer.flat, name: customer.name, rows },
  });
}

async function sendSmsOnce(bill: Bill, amount: number, phone: string, waReason: string, deps: WorkerDeps): Promise<BillOutcome> {
  const outcome = await sendBillSms(bill, amount, phone, waReason, deps);
  if (outcome) return outcome;
  await deps.db.updateBill(bill.id, { status: "failed", failure_reason: `WhatsApp: ${waReason}; SMS: already attempted` });
  return "failed";
}

async function skip(bill: Bill, reason: string, deps: WorkerDeps): Promise<BillOutcome> {
  await deps.db.requestCancel(bill.id); // don't leave a payment link live on a bill we're not sending
  await deps.db.updateBill(bill.id, { status: "skipped", failure_reason: reason });
  return "skipped";
}

async function sendWhatsApp(bill: Bill, amount: number, customer: Customer & { phone: string }, billUrl: string, deps: WorkerDeps): Promise<BillOutcome> {
  if (!(await deps.db.markWaAttempted(bill.id))) {
    // An earlier run died mid-send, so it may have gone out; never send WhatsApp twice.
    return await sendSmsOnce(bill, amount, customer.phone, "earlier attempt's outcome unknown", deps);
  }
  const wa = await deps.meta(customer.phone, deps.config.metaTemplate, [
    { type: "body", parameters: [customer.name, String(amount), billUrl].map((text) => ({ type: "text", text })) },
  ]);
  if (wa.ok) {
    await deps.db.updateBill(bill.id, { status: "sent_whatsapp", wa_message_id: wa.messageId, failure_reason: null });
    return "sent_whatsapp";
  }
  if (!wa.unsure) await deps.db.updateBill(bill.id, { wa_attempted_at: null }); // definitely not sent
  return await sendSmsOnce(bill, amount, customer.phone, wa.reason, deps);
}

async function sendBill(bill: Bill, deps: WorkerDeps): Promise<BillOutcome> {
  const amount = await deps.db.balance(bill.customer_id);
  if (amount <= 0) return await skip(bill, "Nothing due", deps);
  if (bill.wa_message_id) {
    await deps.db.updateBill(bill.id, { status: "sent_whatsapp" }); // an earlier run already sent it
    return "sent_whatsapp";
  }
  const customer = await deps.db.customer(bill.customer_id);
  if (!customer.phone) return await skip(bill, "No phone number", deps);

  // A resident paid this bill's link (Zoho webhook) before it was re-sent: never make a new link.
  if ((await deps.db.linkState(bill.id)).link_status === "paid") return await skip(bill, "Already paid online", deps);
  const base = new URL(deps.config.billPageBase);
  if (base.protocol !== "https:" || base.search || base.hash || base.username || base.password) {
    throw new Error("Invalid BILL_PAGE_BASE");
  }
  await cancelOtherLinks(bill, deps);
  const linkUrl = await ensureLink(bill, amount, customer, deps);
  if (!linkUrl) return "queued";
  await uploadPdf(bill, amount, customer, deps);
  const current = await deps.db.linkState(bill.id);
  const recipient = await deps.db.customer(bill.customer_id);
  if (recipient.phone !== customer.phone || current.link_status !== "open" || current.link_url !== linkUrl || await deps.db.balance(bill.customer_id) !== amount) {
    await deps.db.requestCancel(bill.id);
    throw new Error("Payment link changed during billing");
  }
  return await sendWhatsApp(bill, amount, { ...customer, phone: customer.phone }, base.href + "?" + bill.token, deps);
}

export async function processBill(bill: Bill, deps: WorkerDeps): Promise<BillOutcome> {
  try {
    return await sendBill(bill, deps);
  } catch (e) {
    const retry = bill.attempts < MAX_ATTEMPTS;
    await deps.db.updateBill(bill.id, retry
      ? { status: "queued", failure_reason: message(e) }
      : { status: "failed", failure_reason: message(e) });
    return retry ? "queued" : "failed";
  }
}

async function sweepCancellations(deps: WorkerDeps): Promise<void> {
  for (const b of await deps.db.cancelRequested(CLAIM_LIMIT)) await cancelLink(b, deps);
}

// Hands unstarted bills back to the queue without using up an attempt.
async function release(bills: Bill[], deps: WorkerDeps): Promise<void> {
  for (const b of bills) {
    try {
      await deps.db.updateBill(b.id, { status: "queued", attempts: b.attempts - 1 });
    } catch (e) {
      console.error("release bill failed; claim_bills re-queues it after 10 minutes", b.id, message(e));
    }
  }
}

export async function handleSendBills(req: Request, deps: WorkerDeps): Promise<Response> {
  const auth = req.headers.get("Authorization") ?? "";
  if (!deps.serviceKey || !safeEqual(auth, `Bearer ${deps.serviceKey}`)) {
    return Response.json({ error: "Unauthorized" }, { status: 401 });
  }
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const started = deps.now().getTime();
  if (deps.businessName) {
    deps = { ...deps, config: { ...deps.config, business: await deps.businessName() } };
  }
  try {
    await sweepCancellations(deps);
  } catch (e) {
    console.error("cancel sweep failed", message(e)); // don't hold up sending
  }
  const bills = await deps.db.claim(CLAIM_LIMIT);
  const outcomes: Record<string, number> = {};
  let released = 0;
  for (const [i, bill] of bills.entries()) {
    if (deps.now().getTime() - started > TIME_BUDGET_MS) {
      released = bills.length - i;
      await release(bills.slice(i), deps);
      break;
    }
    let outcome: string;
    try {
      outcome = await processBill(bill, deps);
    } catch (e) {
      // processBill's own error write failed; claim_bills re-queues the bill after 10 minutes.
      console.error("bill errored", bill.id, message(e));
      outcome = "error";
    }
    outcomes[outcome] = (outcomes[outcome] ?? 0) + 1;
  }
  if (bills.length === CLAIM_LIMIT || released > 0) deps.selfInvoke(); // more may be waiting
  return Response.json({ claimed: bills.length, released, outcomes });
}
