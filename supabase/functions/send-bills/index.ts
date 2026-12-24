import { serviceClient } from "../_shared/db.ts";
import { sendTemplate } from "../_shared/meta.ts";
import { sendSms } from "../_shared/msg91.ts";
import { cancelPaymentLink, createPaymentLink } from "../_shared/zoho.ts";
import { buildBillPdf } from "../_shared/bill_pdf.ts";
import { type Bill, handleSendBills, type LinkState, type LinkToCancel, type WorkerDeps } from "./worker.ts";

const db = serviceClient();
const BUCKET = "bills";
// Bearer key for cron (vault 'service_role_key') and self-invokes. Hosted Supabase's injected service key
// may not match the legacy key the CLI shows, so a dedicated SEND_BILLS_KEY in both places is preferred.
const SERVICE_KEY = Deno.env.get("SEND_BILLS_KEY") || Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const SELF_URL = `${Deno.env.get("SUPABASE_URL")}/functions/v1/send-bills`;
const PAGE = 1000; // PostgREST's default max rows per request
const DEFAULT_BUSINESS = "Santhe Ledger";

// deno-lint-ignore no-explicit-any
function must<T>(res: { data: T; error: any }, what: string): T {
  if (res.error) throw new Error(`${what}: ${res.error.message}`);
  return res.data;
}

// Read per request, so a failed read can't break the cold start; falls back to the default name.
async function businessName(): Promise<string> {
  try {
    const res = await db.from("app_config").select("business_name").limit(1).maybeSingle();
    return must(res, "app_config")?.business_name || DEFAULT_BUSINESS;
  } catch (e) {
    console.error("business name read failed", e);
    return DEFAULT_BUSINESS;
  }
}

// All of a customer's rows from one ledger table, a page at a time.
// deno-lint-ignore no-explicit-any
async function allRows(table: string, columns: string, customerId: string): Promise<any[]> {
  const rows = [];
  for (let from = 0; ; from += PAGE) {
    const page = must(
      await db.from(table).select(columns).eq("customer_id", customerId).order("id").range(from, from + PAGE - 1),
      table,
    ) ?? [];
    rows.push(...page);
    if (page.length < PAGE) return rows;
  }
}

const deps: WorkerDeps = {
  serviceKey: SERVICE_KEY,
  businessName,
  config: {
    business: DEFAULT_BUSINESS, // replaced per request
    metaTemplate: Deno.env.get("META_BILL_TEMPLATE") ?? "",
    smsEnabled: Deno.env.get("SMS_ENABLED") === "true",
    smsTemplateId: Deno.env.get("MSG91_BILL_TEMPLATE_ID") ?? "",
    billPageBase: Deno.env.get("BILL_PAGE_BASE") ?? "",
  },
  db: {
    balance: async (id) => must(await db.rpc("customer_balance", { p_customer: id }), "customer_balance") as number,
    customer: async (id) => {
      const c = must(
        await db.from("customers").select("name, flat_number, phone, is_active, societies(name)").eq("id", id).single(),
        "customer",
      ) as { name: string; flat_number: string; phone: string | null; is_active: boolean; societies: { name: string } | null };
      return { name: c.name, flat: c.flat_number, society: c.societies?.name ?? "", phone: c.is_active ? c.phone : null };
    },
    ledger: async (id) => {
      const e = await allRows("entries", "entry_date, created_at, description, total_amount", id);
      const p = await allRows("payments", "payment_date, created_at, notes, amount", id);
      return {
        entries: e.map((r) => ({ date: r.entry_date, created_at: r.created_at, note: r.description, amount: r.total_amount })),
        payments: p.map((r) => ({ date: r.payment_date, created_at: r.created_at, note: r.notes, amount: r.amount })),
      };
    },
    updateBill: async (id, fields, expectedLink) => {
      const query = db.from("bills").update(fields).eq("id", id);
      // Late cancellation responses must not overwrite a replacement link.
      if (expectedLink) query.eq("zoho_link_id", expectedLink).in("link_status", ["open", "cancel_requested"]);
      must(await query, "update bill");
    },
    linkState: async (id) =>
      must(await db.from("bills").select("link_status, zoho_link_id, link_url").eq("id", id).single(), "link state") as LinkState,
    reserveLink: async (id, expiry) =>
      must(await db.rpc("reserve_bill_link", { p_bill: id, p_expiry: expiry }), "reserve link") as boolean,
    setLinkOpen: async (id, linkId, url) => {
      const rows = must(
        await db.from("bills").update({ link_status: "open", link_pending_since: null, zoho_link_id: linkId, link_url: url, cancel_attempts: 0 })
          .eq("id", id).not("link_pending_since", "is", null).in("link_status", ["none", "cancelled"]).select("id"),
        "open link",
      );
      return (rows ?? []).length > 0;
    },
    requestCancel: async (id) => {
      must(await db.from("bills").update({ link_status: "cancel_requested" }).eq("id", id).eq("link_status", "open"), "request cancel");
    },
    otherOpenLinks: async (customerId, billId) =>
      (must(
        await db.from("bills").select("id, zoho_link_id, cancel_attempts, link_status").eq("customer_id", customerId).neq("id", billId)
          .in("link_status", ["open", "cancel_requested", "cancel_failed"]),
        "open links",
      ) ?? []) as LinkToCancel[],
    markWaAttempted: async (id) => must(await db.rpc("mark_wa_attempted", { p_bill: id }), "mark_wa_attempted") as boolean,
    markSmsSent: async (id) => must(await db.rpc("mark_sms_sent", { p_bill: id }), "mark_sms_sent") as boolean,
    claim: async (limit) => (must(await db.rpc("claim_bills", { p_limit: limit }), "claim_bills") ?? []) as Bill[],
    cancelRequested: async (limit) =>
      (must(
        await db.from("bills").select("id, zoho_link_id, cancel_attempts").eq("link_status", "cancel_requested")
          .not("zoho_link_id", "is", null).order("updated_at").limit(limit),
        "cancel requested",
      ) ?? []) as LinkToCancel[],
  },
  zoho: { create: createPaymentLink, cancel: cancelPaymentLink },
  meta: sendTemplate,
  sms: sendSms,
  storage: {
    upload: async (path, bytes) => {
      must(await db.storage.from(BUCKET).upload(path, bytes, { contentType: "application/pdf", upsert: true }), "upload");
    },
    signedUrl: async (path, seconds) =>
      must(await db.storage.from(BUCKET).createSignedUrl(path, seconds), "signed url")!.signedUrl,
  },
  buildPdf: buildBillPdf,
  selfInvoke: () => {
    const next = fetch(SELF_URL, { method: "POST", headers: { Authorization: `Bearer ${SERVICE_KEY}` } })
      .catch((e) => console.error("self-invoke failed", e));
    // Keep the request alive after the response is returned.
    (globalThis as { EdgeRuntime?: { waitUntil(p: Promise<unknown>): void } }).EdgeRuntime?.waitUntil(next);
  },
  now: () => new Date(),
};

Deno.serve((req) => handleSendBills(req, deps));
