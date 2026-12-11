import { assertEquals } from "jsr:@std/assert@1";
import {
  type Bill,
  billRows,
  CLAIM_LIMIT,
  handleSendBills,
  processBill,
  type WorkerDeps,
} from "../send-bills/worker.ts";

const SERVICE_KEY = "service-key";

function bill(over: Partial<Bill> = {}): Bill {
  return {
    id: "b1", customer_id: "c1", amount: 600, reference: "HKREF", token: "tok123",
    attempts: 1, link_status: "none", zoho_link_id: null, link_url: null,
    wa_message_id: null, ...over,
  };
}

function makeDeps(over: {
  balance?: number;
  otherLinks?: { id: string; zoho_link_id: string | null }[];
  meta?: "ok" | "reject";
  sms?: "ok" | "fail";
  zohoThrows?: boolean;
  linkOpenWins?: boolean;
  claimed?: Bill[];
} = {}) {
  const calls: string[] = [];
  const updates: Record<string, unknown>[] = [];
  const smsCalls: { to: string; vars: Record<string, string> }[] = [];
  let selfInvoked = 0;
  const deps: WorkerDeps = {
    serviceKey: SERVICE_KEY,
    config: { business: "Santhe Fresh", metaTemplate: "bill", smsTemplateId: "tpl", billPageBase: "https://pay.example/b" },
    db: {
      balance: () => Promise.resolve(over.balance ?? 600),
      customer: () => Promise.resolve({ name: "Asha", flat: "A-1", society: "Klassik", phone: "919800000001" }),
      ledger: () => Promise.resolve({ entries: [], payments: [] }),
      updateBill: (_id, fields) => {
        updates.push(fields);
        return Promise.resolve();
      },
      setLinkOpen: () => {
        calls.push("setLinkOpen");
        return Promise.resolve(over.linkOpenWins ?? true);
      },
      otherOpenLinks: () => Promise.resolve(over.otherLinks ?? []),
      markSmsSent: () => Promise.resolve(true),
      claim: () => Promise.resolve(over.claimed ?? []),
      cancelRequested: () => Promise.resolve([]),
    },
    zoho: {
      create: () => {
        calls.push("zoho.create");
        if (over.zohoThrows) return Promise.reject(new Error("Zoho down"));
        return Promise.resolve({ id: "zl1", url: "https://payments.zoho.in/paymentlinks/x" });
      },
      cancel: (id) => {
        calls.push(`zoho.cancel:${id}`);
        return Promise.resolve();
      },
    },
    meta: () => {
      calls.push("meta");
      return Promise.resolve(over.meta === "reject" ? { ok: false, reason: "template rejected" } : { ok: true, messageId: "wamid.1" });
    },
    sms: (to, _t, vars) => {
      smsCalls.push({ to, vars });
      return Promise.resolve(over.sms === "fail" ? { ok: false, reason: "DLT error" } : { ok: true });
    },
    storage: {
      upload: (path) => {
        calls.push(`upload:${path}`);
        return Promise.resolve();
      },
      signedUrl: () => Promise.resolve("https://signed/pdf"),
    },
    buildPdf: () => Promise.resolve(new Uint8Array([1])),
    selfInvoke: () => {
      selfInvoked++;
    },
    now: () => new Date("2026-12-11T10:00:00Z"),
  };
  return { deps, calls, updates, smsCalls, selfInvoked: () => selfInvoked };
}

const last = (u: Record<string, unknown>[]) => u[u.length - 1];

Deno.test("billRows starts after the balance last reached zero", () => {
  const rows = billRows(
    [
      { date: "2026-12-01", created_at: "1", note: "e1", amount: 500 },
      { date: "2026-12-03", created_at: "3", note: "e2", amount: 300 },
      { date: "2026-12-04", created_at: "4", note: "e3", amount: 100 },
    ],
    [{ date: "2026-12-02", created_at: "2", note: null, amount: 500 }],
  );
  assertEquals(rows.map((r) => r.running), [300, 400]);
});

Deno.test("billRows returns all rows when the balance never reached zero", () => {
  const rows = billRows([{ date: "2026-12-01", created_at: "1", note: null, amount: 50 }], []);
  assertEquals(rows.length, 1);
});

Deno.test("balance 0 -> skipped Nothing due, Zoho not called", async () => {
  const { deps, calls, updates } = makeDeps({ balance: 0 });
  assertEquals(await processBill(bill(), deps), "skipped");
  assertEquals(calls.includes("zoho.create"), false);
  assertEquals(last(updates), { status: "skipped", failure_reason: "Nothing due" });
});

Deno.test("Meta ok -> sent_whatsapp, one Zoho create, PDF uploaded", async () => {
  const { deps, calls, updates } = makeDeps();
  assertEquals(await processBill(bill(), deps), "sent_whatsapp");
  assertEquals(calls.filter((c) => c === "zoho.create").length, 1);
  assertEquals(calls.includes("upload:c1/b1.pdf"), true);
  assertEquals(last(updates).status, "sent_whatsapp");
  assertEquals(last(updates).wa_message_id, "wamid.1");
});

Deno.test("fresh balance replaces the bill amount", async () => {
  const { deps, updates } = makeDeps({ balance: 450 });
  await processBill(bill(), deps);
  assertEquals(updates.some((u) => u.amount === 450), true);
});

Deno.test("Meta rejects -> MSG91 once with url ending ?token -> sent_sms", async () => {
  const { deps, smsCalls, updates } = makeDeps({ meta: "reject" });
  assertEquals(await processBill(bill(), deps), "sent_sms");
  assertEquals(smsCalls.length, 1);
  assertEquals(smsCalls[0].vars.url, "https://pay.example/b?tok123");
  assertEquals(last(updates).status, "sent_sms");
});

Deno.test("Meta and MSG91 both fail -> failed with both reasons", async () => {
  const { deps, updates } = makeDeps({ meta: "reject", sms: "fail" });
  assertEquals(await processBill(bill(), deps), "failed");
  assertEquals(last(updates), { status: "failed", failure_reason: "WhatsApp: template rejected; SMS: DLT error" });
});

Deno.test("SMS already attempted on an earlier run -> failed, no second SMS", async () => {
  const { deps, smsCalls, updates } = makeDeps({ meta: "reject" });
  deps.db.markSmsSent = () => Promise.resolve(false);
  assertEquals(await processBill(bill(), deps), "failed");
  assertEquals(smsCalls.length, 0);
  assertEquals(last(updates).status, "failed");
});

Deno.test("Zoho throws: attempt 1 -> queued, attempt 3 -> failed", async () => {
  const a = makeDeps({ zohoThrows: true });
  assertEquals(await processBill(bill({ attempts: 1 }), a.deps), "queued");
  assertEquals(last(a.updates).status, "queued");
  const b = makeDeps({ zohoThrows: true });
  assertEquals(await processBill(bill({ attempts: 3 }), b.deps), "failed");
  assertEquals(last(b.updates), { status: "failed", failure_reason: "Zoho down" });
});

Deno.test("older open link is cancelled before the new link is created", async () => {
  const { deps, calls } = makeDeps({ otherLinks: [{ id: "old", zoho_link_id: "zl-old" }] });
  await processBill(bill(), deps);
  const cancelAt = calls.indexOf("zoho.cancel:zl-old");
  const createAt = calls.indexOf("zoho.create");
  assertEquals(cancelAt >= 0 && cancelAt < createAt, true);
});

Deno.test("earlier run already created the link -> reused, not created again", async () => {
  const { deps, calls } = makeDeps();
  await processBill(bill({ link_status: "open", zoho_link_id: "zl1", link_url: "https://l" }), deps);
  assertEquals(calls.includes("zoho.create"), false);
});

Deno.test("earlier run already sent WhatsApp -> no second message", async () => {
  const { deps, calls } = makeDeps();
  assertEquals(await processBill(bill({ wa_message_id: "wamid.0" }), deps), "sent_whatsapp");
  assertEquals(calls.includes("meta"), false);
});

Deno.test("cash recorded while sending -> new link cancelled, bill re-queued", async () => {
  const { deps, calls, updates } = makeDeps({ linkOpenWins: false });
  assertEquals(await processBill(bill(), deps), "queued");
  assertEquals(calls.includes("zoho.cancel:zl1"), true);
  assertEquals(calls.includes("meta"), false);
  assertEquals(last(updates).status, "queued");
});

Deno.test("handler rejects a request without the service key", async () => {
  const { deps } = makeDeps();
  const res = await handleSendBills(new Request("http://f", { method: "POST" }), deps);
  assertEquals(res.status, 401);
  const wrong = await handleSendBills(
    new Request("http://f", { method: "POST", headers: { Authorization: "Bearer nope" } }), deps);
  assertEquals(wrong.status, 401);
});

const authed = () => new Request("http://f", { method: "POST", headers: { Authorization: `Bearer ${SERVICE_KEY}` } });

Deno.test("a full claim triggers the self-invoke", async () => {
  const claimed = Array.from({ length: CLAIM_LIMIT }, (_, i) => bill({ id: `b${i}` }));
  const m = makeDeps({ claimed });
  const res = await handleSendBills(authed(), m.deps);
  assertEquals(res.status, 200);
  assertEquals(m.selfInvoked(), 1);
});

Deno.test("a partial claim does not self-invoke", async () => {
  const claimed = Array.from({ length: 5 }, (_, i) => bill({ id: `b${i}` }));
  const m = makeDeps({ claimed });
  await handleSendBills(authed(), m.deps);
  assertEquals(m.selfInvoked(), 0);
});

Deno.test("buildBillPdf produces a PDF, with non-Latin text replaced", async () => {
  const { buildBillPdf } = await import("../_shared/bill_pdf.ts");
  const rows = Array.from({ length: 80 }, (_, i) => ({ date: "2026-12-01", note: "कपड़े", gave: 10, got: 0, running: 10 * (i + 1) }));
  const bytes = await buildBillPdf({ business: "Santhe Fresh", society: "Klassik", flat: "A-1", name: "Asha", rows, amountDue: 800 });
  assertEquals(new TextDecoder().decode(bytes.slice(0, 5)), "%PDF-");
});
