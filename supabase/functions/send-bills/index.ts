import { serviceClient } from "../_shared/db.ts";
import { sendTemplate } from "../_shared/meta.ts";
import { sendSms } from "../_shared/msg91.ts";
import { cancelPaymentLink, createPaymentLink } from "../_shared/zoho.ts";
import { buildBillPdf } from "../_shared/bill_pdf.ts";
import { type Bill, handleSendBills, type WorkerDeps } from "./worker.ts";

const db = serviceClient();
const BUCKET = "bills";
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
const SELF_URL = `${Deno.env.get("SUPABASE_URL")}/functions/v1/send-bills`;

// deno-lint-ignore no-explicit-any
function must<T>(res: { data: T; error: any }, what: string): T {
  if (res.error) throw new Error(`${what}: ${res.error.message}`);
  return res.data;
}

async function businessName(): Promise<string> {
  const res = await db.from("app_config").select("business_name").limit(1).maybeSingle();
  return must(res, "app_config")?.business_name || "Santhe Fresh";
}

const deps: WorkerDeps = {
  serviceKey: SERVICE_KEY,
  config: {
    business: await businessName(),
    metaTemplate: Deno.env.get("META_BILL_TEMPLATE") ?? "",
    smsTemplateId: Deno.env.get("MSG91_BILL_TEMPLATE_ID") ?? "",
    billPageBase: Deno.env.get("BILL_PAGE_BASE") ?? "",
  },
  db: {
    balance: async (id) => must(await db.rpc("customer_balance", { p_customer: id }), "customer_balance") as number,
    customer: async (id) => {
      const c = must(
        await db.from("customers").select("name, flat_number, phone, societies(name)").eq("id", id).single(),
        "customer",
      ) as { name: string; flat_number: string; phone: string | null; societies: { name: string } | null };
      return { name: c.name, flat: c.flat_number, society: c.societies?.name ?? "", phone: c.phone };
    },
    ledger: async (id) => {
      const e = must(await db.from("entries").select("entry_date, created_at, description, total_amount")
        .eq("customer_id", id), "entries") ?? [];
      const p = must(await db.from("payments").select("payment_date, created_at, notes, amount")
        .eq("customer_id", id), "payments") ?? [];
      return {
        entries: e.map((r) => ({ date: r.entry_date, created_at: r.created_at, note: r.description, amount: r.total_amount })),
        payments: p.map((r) => ({ date: r.payment_date, created_at: r.created_at, note: r.notes, amount: r.amount })),
      };
    },
    updateBill: async (id, fields) => {
      must(await db.from("bills").update(fields).eq("id", id), "update bill");
    },
    setLinkOpen: async (id, linkId, url) => {
      const rows = must(
        await db.from("bills").update({ link_status: "open", zoho_link_id: linkId, link_url: url })
          .eq("id", id).in("link_status", ["none", "cancelled"]).select("id"),
        "open link",
      );
      return (rows ?? []).length > 0;
    },
    otherOpenLinks: async (customerId, billId) =>
      must(
        await db.from("bills").select("id, zoho_link_id").eq("customer_id", customerId).neq("id", billId)
          .in("link_status", ["open", "cancel_requested"]),
        "open links",
      ) ?? [],
    markSmsSent: async (id) => must(await db.rpc("mark_sms_sent", { p_bill: id }), "mark_sms_sent") as boolean,
    claim: async (limit) => (must(await db.rpc("claim_bills", { p_limit: limit }), "claim_bills") ?? []) as Bill[],
    cancelRequested: async (limit) =>
      must(
        await db.from("bills").select("id, zoho_link_id").eq("link_status", "cancel_requested")
          .not("zoho_link_id", "is", null).limit(limit),
        "cancel requested",
      ) ?? [],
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
