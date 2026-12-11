// Send-bills worker logic. All I/O is injected (see index.ts) so it can be tested with fakes.
import type { MetaResult } from "../_shared/meta.ts";
import { safeEqual } from "../_shared/verify.ts";
import type { BillPdfInput, BillPdfRow } from "../_shared/bill_pdf.ts";

export const CLAIM_LIMIT = 20;
export const MAX_ATTEMPTS = 3;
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

export type BillOutcome = "sent_whatsapp" | "sent_sms" | "failed" | "skipped" | "queued";
type SendResult = { ok: boolean; reason?: string };

export interface WorkerDeps {
  serviceKey: string;
  config: { business: string; metaTemplate: string; smsTemplateId: string; billPageBase: string };
  db: {
    balance(customerId: string): Promise<number>;
    customer(customerId: string): Promise<Customer>;
    ledger(customerId: string): Promise<{ entries: LedgerItem[]; payments: LedgerItem[] }>;
    updateBill(billId: string, fields: Record<string, unknown>): Promise<void>;
    // Sets link_status 'open' only while it is 'none' or 'cancelled'; false when cash flagged it meanwhile.
    setLinkOpen(billId: string, linkId: string, url: string): Promise<boolean>;
    otherOpenLinks(customerId: string, billId: string): Promise<{ id: string; zoho_link_id: string | null }[]>;
    markSmsSent(billId: string): Promise<boolean>;
    claim(limit: number): Promise<Bill[]>;
    cancelRequested(limit: number): Promise<{ id: string; zoho_link_id: string }[]>;
  };
  zoho: {
    create(input: { amountRupees: number; reference: string; description: string; phone: string }): Promise<{ id: string; url: string }>;
    cancel(linkId: string): Promise<void>;
  };
  meta(to: string, template: string, components: unknown[]): Promise<MetaResult>;
  sms(to: string, templateId: string, vars: Record<string, string>): Promise<SendResult>;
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

async function cancelOtherLinks(bill: Bill, deps: WorkerDeps): Promise<void> {
  for (const other of await deps.db.otherOpenLinks(bill.customer_id, bill.id)) {
    try {
      if (other.zoho_link_id) await deps.zoho.cancel(other.zoho_link_id);
      await deps.db.updateBill(other.id, { link_status: "cancelled" });
    } catch (e) {
      // ponytail: left cancel_requested so the sweep retries; a paid link can't be cancelled and Task 13 marks it paid.
      console.error("cancel old link failed", other.id, message(e));
    }
  }
}

// Returns the link URL, or null when cash was recorded while sending (link cancelled, bill re-queued).
async function ensureLink(bill: Bill, amount: number, customer: Customer, deps: WorkerDeps): Promise<string | null> {
  if (bill.link_status === "cancel_requested" && !bill.zoho_link_id) {
    // Cash came in before any link existed; the fresh balance already accounts for it.
    await deps.db.updateBill(bill.id, { link_status: "none" });
  }
  if (bill.link_status === "open" && bill.zoho_link_id && bill.link_url && amount === bill.amount) {
    return bill.link_url;
  }
  if (bill.link_status === "open" && bill.zoho_link_id) {
    await deps.zoho.cancel(bill.zoho_link_id); // amount changed since the earlier run
    await deps.db.updateBill(bill.id, { link_status: "none", zoho_link_id: null, link_url: null });
  }
  const link = await deps.zoho.create({
    amountRupees: amount,
    reference: bill.reference,
    description: `${deps.config.business} bill ${customer.flat}`,
    phone: customer.phone ?? "",
  });
  if (await deps.db.setLinkOpen(bill.id, link.id, link.url)) return link.url;
  await deps.zoho.cancel(link.id);
  await deps.db.updateBill(bill.id, { status: "queued", link_status: "none" });
  return null;
}

async function uploadPdf(bill: Bill, amount: number, customer: Customer, deps: WorkerDeps): Promise<string> {
  const { entries, payments } = await deps.db.ledger(bill.customer_id);
  const bytes = await deps.buildPdf({
    business: deps.config.business, society: customer.society, flat: customer.flat,
    name: customer.name, rows: billRows(entries, payments), amountDue: amount,
  });
  const path = `${bill.customer_id}/${bill.id}.pdf`;
  await deps.storage.upload(path, bytes);
  const url = await deps.storage.signedUrl(path, PDF_URL_SECONDS);
  const expires = new Date(deps.now().getTime() + PDF_URL_SECONDS * 1000).toISOString();
  await deps.db.updateBill(bill.id, { pdf_path: path, pdf_url: url, pdf_url_expires_at: expires });
  return url;
}

async function sendSmsOnce(bill: Bill, amount: number, phone: string, waReason: string, deps: WorkerDeps): Promise<BillOutcome> {
  if (!(await deps.db.markSmsSent(bill.id))) {
    await deps.db.updateBill(bill.id, { status: "failed", failure_reason: `WhatsApp: ${waReason}; SMS: already attempted` });
    return "failed";
  }
  const sms = await deps.sms(phone, deps.config.smsTemplateId, {
    amount: String(amount),
    url: `${deps.config.billPageBase}?${bill.token}`, // DLT: the dynamic part goes after '?'
  });
  if (sms.ok) {
    await deps.db.updateBill(bill.id, { status: "sent_sms", failure_reason: null });
    return "sent_sms";
  }
  await deps.db.updateBill(bill.id, { status: "failed", failure_reason: `WhatsApp: ${waReason}; SMS: ${sms.reason}` });
  return "failed";
}

async function sendBill(bill: Bill, deps: WorkerDeps): Promise<BillOutcome> {
  const amount = await deps.db.balance(bill.customer_id);
  if (amount <= 0) {
    await deps.db.updateBill(bill.id, { status: "skipped", failure_reason: "Nothing due" });
    return "skipped";
  }
  if (amount !== bill.amount) await deps.db.updateBill(bill.id, { amount });
  if (bill.wa_message_id) {
    await deps.db.updateBill(bill.id, { status: "sent_whatsapp" }); // an earlier run already sent it
    return "sent_whatsapp";
  }
  const customer = await deps.db.customer(bill.customer_id);
  if (!customer.phone) {
    await deps.db.updateBill(bill.id, { status: "skipped", failure_reason: "No phone number" });
    return "skipped";
  }

  await cancelOtherLinks(bill, deps);
  const linkUrl = await ensureLink(bill, amount, customer, deps);
  if (!linkUrl) return "queued";
  const pdfUrl = await uploadPdf(bill, amount, customer, deps);

  const wa = await deps.meta(customer.phone, deps.config.metaTemplate, [
    { type: "header", parameters: [{ type: "document", document: { link: pdfUrl, filename: "Bill.pdf" } }] },
    { type: "body", parameters: [customer.name, String(amount), linkUrl].map((text) => ({ type: "text", text })) },
  ]);
  if (wa.ok) {
    await deps.db.updateBill(bill.id, { status: "sent_whatsapp", wa_message_id: wa.messageId, failure_reason: null });
    return "sent_whatsapp";
  }
  return await sendSmsOnce(bill, amount, customer.phone, wa.reason, deps);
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
  for (const b of await deps.db.cancelRequested(CLAIM_LIMIT)) {
    try {
      await deps.zoho.cancel(b.zoho_link_id);
      await deps.db.updateBill(b.id, { link_status: "cancelled" });
    } catch (e) {
      console.error("cancel link failed", b.id, message(e));
    }
  }
}

export async function handleSendBills(req: Request, deps: WorkerDeps): Promise<Response> {
  const auth = req.headers.get("Authorization") ?? "";
  if (!deps.serviceKey || !safeEqual(auth, `Bearer ${deps.serviceKey}`)) {
    return Response.json({ error: "Unauthorized" }, { status: 401 });
  }
  await sweepCancellations(deps);
  const bills = await deps.db.claim(CLAIM_LIMIT);
  const outcomes: Record<string, number> = {};
  for (const bill of bills) {
    const outcome = await processBill(bill, deps);
    outcomes[outcome] = (outcomes[outcome] ?? 0) + 1;
  }
  if (bills.length === CLAIM_LIMIT) deps.selfInvoke(); // more may be waiting
  return Response.json({ claimed: bills.length, outcomes });
}
