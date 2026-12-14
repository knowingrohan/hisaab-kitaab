import { assertEquals } from "jsr:@std/assert@1";
import {
  type Bill,
  billRows,
  CLAIM_LIMIT,
  handleSendBills,
  type LinkState,
  type LinkToCancel,
  MAX_CANCEL_ATTEMPTS,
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
  otherLinks?: LinkToCancel[];
  toSweep?: LinkToCancel[];
  link?: LinkState;
  meta?: "ok" | "reject" | "unsure";
  sms?: "ok" | "fail" | "unsure";
  waGuardFree?: boolean;
  zohoThrows?: boolean;
  cancelThrows?: boolean;
  linkOpenWins?: boolean;
  claimed?: Bill[];
  smsEnabled?: boolean;
} = {}) {
  const calls: string[] = [];
  const updates: Record<string, unknown>[] = [];
  const smsCalls: { to: string; vars: Record<string, string> }[] = [];
  let link = over.link;
  let selfInvoked = 0;
  const deps: WorkerDeps = {
    serviceKey: SERVICE_KEY,
    config: { business: "Santhe Fresh", metaTemplate: "bill", smsEnabled: over.smsEnabled ?? true, smsTemplateId: "tpl", billPageBase: "https://pay.example/b" },
    db: {
      balance: () => Promise.resolve(over.balance ?? 600),
      customer: () => Promise.resolve({ name: "Asha", flat: "A-1", society: "Klassik", phone: "919800000001" }),
      ledger: () => Promise.resolve({ entries: [{ amount: over.balance ?? 600, date: "2026-12-11", created_at: "1", note: null }], payments: [] }),
      updateBill: (id, fields) => {
        updates.push({ id, ...fields });
        return Promise.resolve();
      },
      linkState: () => Promise.resolve(link ?? { link_status: "none", zoho_link_id: null, link_url: null }),
      requestCancel: (id) => {
        calls.push(`requestCancel:${id}`);
        return Promise.resolve();
      },
      markWaAttempted: () => Promise.resolve(over.waGuardFree ?? true),
      reserveLink: () => Promise.resolve(true),
      setLinkOpen: (_id, linkId, url) => {
        if (over.linkOpenWins !== false) link = { link_status: "open", zoho_link_id: linkId, link_url: url };
        calls.push("setLinkOpen");
        return Promise.resolve(over.linkOpenWins ?? true);
      },
      otherOpenLinks: () => Promise.resolve(over.otherLinks ?? []),
      markSmsSent: () => Promise.resolve(true),
      claim: () => Promise.resolve(over.claimed ?? []),
      cancelRequested: () => Promise.resolve(over.toSweep ?? []),
    },
    zoho: {
      create: () => {
        calls.push("zoho.create");
        if (over.zohoThrows) return Promise.reject(new Error("Zoho down"));
        return Promise.resolve({ id: "zl1", url: "https://payments.zoho.in/paymentlinks/x" });
      },
      cancel: (id) => {
        calls.push(`zoho.cancel:${id}`);
        return over.cancelThrows ? Promise.reject(new Error("link already paid")) : Promise.resolve();
      },
    },
    meta: () => {
      calls.push("meta");
      if (over.meta === "reject") return Promise.resolve({ ok: false, reason: "template rejected" });
      if (over.meta === "unsure") return Promise.resolve({ ok: false, reason: "timeout", unsure: true });
      return Promise.resolve({ ok: true, messageId: "wamid.1" });
    },
    sms: (to, _t, vars) => {
      smsCalls.push({ to, vars });
      if (over.sms === "fail") return Promise.resolve({ ok: false, reason: "DLT error" });
      if (over.sms === "unsure") return Promise.resolve({ ok: false, reason: "timeout", unsure: true });
      return Promise.resolve({ ok: true });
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

// The last update, without the bill id the fake records.
const last = (u: Record<string, unknown>[]) => {
  const { id: _id, ...fields } = u[u.length - 1];
  return fields;
};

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
  assertEquals(last(updates), { status: "failed", failure_reason: "WhatsApp: template rejected; SMS: DLT error", sms_sent_at: null });
});

Deno.test("SMS off -> Meta rejects -> failed, no SMS", async () => {
  const { deps, updates, smsCalls } = makeDeps({ meta: "reject", smsEnabled: false });
  assertEquals(await processBill(bill(), deps), "failed");
  assertEquals(smsCalls.length, 0);
  assertEquals(last(updates), { status: "failed", failure_reason: "WhatsApp: template rejected" });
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
  const { deps, calls } = makeDeps({ otherLinks: [{ id: "old", zoho_link_id: "zl-old", cancel_attempts: 0 }] });
  await processBill(bill(), deps);
  const cancelAt = calls.indexOf("zoho.cancel:zl-old");
  const createAt = calls.indexOf("zoho.create");
  assertEquals(cancelAt >= 0 && cancelAt < createAt, true);
});

Deno.test("earlier run already created the link -> reused, not created again", async () => {
  const { deps, calls } = makeDeps();
  const m = makeDeps({ link: { link_status: "open", zoho_link_id: "zl1", link_url: "https://l" } });
  await processBill(bill(), m.deps);
  assertEquals(m.calls.includes("zoho.create"), false);
  // A stale claim snapshot doesn't matter: the fresh state from the DB decides.
  await processBill(bill({ link_status: "open", zoho_link_id: "zl1", link_url: "https://l" }), deps);
  assertEquals(calls.includes("zoho.create"), true);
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
  assertEquals(updates.some((u) => u.status === "queued"), true);
  assertEquals(last(updates), { link_status: "cancelled" });
});

Deno.test("cash race and the cancel fails -> new link id saved before cancelling, left for the sweep", async () => {
  const { deps, updates } = makeDeps({ linkOpenWins: false });
  let savedBeforeCancel = false;
  deps.zoho.cancel = () => {
    savedBeforeCancel = updates.some((u) => u.zoho_link_id === "zl1" && u.link_status === "cancel_requested");
    return Promise.reject(new Error("Zoho down"));
  };
  assertEquals(await processBill(bill(), deps), "queued");
  assertEquals(savedBeforeCancel, true);
  assertEquals(last(updates), { link_status: "cancel_requested", cancel_attempts: 1 });
});

Deno.test("cash flagged a link after the claim -> fresh state read, old link cancelled before a new one", async () => {
  const { deps, calls } = makeDeps({ link: { link_status: "cancel_requested", zoho_link_id: "zl-old", link_url: "https://l" } });
  assertEquals(await processBill(bill({ link_status: "open", zoho_link_id: "zl-old", link_url: "https://l" }), deps), "sent_whatsapp");
  assertEquals(calls.indexOf("zoho.cancel:zl-old") < calls.indexOf("zoho.create"), true);
});

Deno.test("an earlier link that could not be cancelled -> bill errors, no new link", async () => {
  const { deps, calls, updates } = makeDeps({ link: { link_status: "cancel_failed", zoho_link_id: "zl-old", link_url: null } });
  assertEquals(await processBill(bill({ attempts: 3 }), deps), "failed");
  assertEquals(calls.includes("zoho.create"), false);
  assertEquals(last(updates).status, "failed");
});

Deno.test("a bill already paid online is skipped, with no new link", async () => {
  const { deps, calls, updates } = makeDeps({ link: { link_status: "paid", zoho_link_id: "zl-paid", link_url: null } });
  assertEquals(await processBill(bill(), deps), "skipped");
  assertEquals(calls.includes("zoho.create"), false);
  assertEquals(last(updates).failure_reason, "Already paid online");
});

Deno.test("Nothing due and No phone skips flag any open link for cancellation", async () => {
  const a = makeDeps({ balance: 0 });
  await processBill(bill(), a.deps);
  assertEquals(a.calls.includes("requestCancel:b1"), true);
  const b = makeDeps();
  b.deps.db.customer = () => Promise.resolve({ name: "Asha", flat: "A-1", society: "Klassik", phone: null });
  assertEquals(await processBill(bill(), b.deps), "skipped");
  assertEquals(b.calls.includes("requestCancel:b1"), true);
});

Deno.test("WhatsApp already attempted by a run that died -> no second WhatsApp, SMS instead", async () => {
  const { deps, calls, smsCalls } = makeDeps({ waGuardFree: false });
  assertEquals(await processBill(bill(), deps), "sent_sms");
  assertEquals(calls.includes("meta"), false);
  assertEquals(smsCalls.length, 1);
});

Deno.test("Meta clearly rejects -> WhatsApp guard released; unsure -> guard kept", async () => {
  const a = makeDeps({ meta: "reject" });
  await processBill(bill(), a.deps);
  assertEquals(a.updates.some((u) => "wa_attempted_at" in u && u.wa_attempted_at === null), true);
  const b = makeDeps({ meta: "unsure" });
  await processBill(bill(), b.deps);
  assertEquals(b.updates.some((u) => "wa_attempted_at" in u), false);
});

Deno.test("MSG91 clearly rejects -> SMS guard released for a retry; unsure -> kept", async () => {
  const a = makeDeps({ meta: "reject", sms: "fail" });
  assertEquals(await processBill(bill(), a.deps), "failed");
  assertEquals(last(a.updates).sms_sent_at, null);
  const b = makeDeps({ meta: "reject", sms: "unsure" });
  assertEquals(await processBill(bill(), b.deps), "failed");
  assertEquals("sms_sent_at" in last(b.updates), false);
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

Deno.test("sweep: a failing cancel is counted, then capped as cancel_failed", async () => {
  const toSweep = [
    { id: "s1", zoho_link_id: "zl-a", cancel_attempts: 0 },
    { id: "s2", zoho_link_id: "zl-b", cancel_attempts: MAX_CANCEL_ATTEMPTS - 1 },
  ];
  const { deps, updates } = makeDeps({ toSweep, cancelThrows: true });
  await handleSendBills(authed(), deps);
  assertEquals(updates, [
    { id: "s1", link_status: "cancel_requested", cancel_attempts: 1 },
    { id: "s2", link_status: "cancel_failed", cancel_attempts: MAX_CANCEL_ATTEMPTS },
  ]);
});

Deno.test("over the time budget -> unstarted bills go back to the queue and the worker re-invokes", async () => {
  const claimed = [bill({ id: "b0" }), bill({ id: "b1", attempts: 2 }), bill({ id: "b2" })];
  const m = makeDeps({ claimed });
  // The clock jumps past the budget once the first bill is sent.
  m.deps.now = () => new Date(m.updates.some((u) => u.status === "sent_whatsapp") ? 200_000 : 0);
  const body = await (await handleSendBills(authed(), m.deps)).json();
  assertEquals(body.released, 2);
  assertEquals(m.updates.filter((u) => u.status === "queued"), [
    { id: "b1", status: "queued", attempts: 1 },
    { id: "b2", status: "queued", attempts: 0 },
  ]);
  assertEquals(m.selfInvoked(), 1);
});

Deno.test("a bill whose error write also fails doesn't stop the rest", async () => {
  const m = makeDeps({ claimed: [bill({ id: "b0" }), bill({ id: "b1" })] });
  const update = m.deps.db.updateBill;
  m.deps.db.updateBill = (id, f) => id === "b0" ? Promise.reject(new Error("db down")) : update(id, f);
  const body = await (await handleSendBills(authed(), m.deps)).json();
  assertEquals(body.outcomes, { error: 1, sent_whatsapp: 1 });
});

Deno.test("monthly_bill uses only its three approved body variables and the private bill page", async () => {
  const { deps } = makeDeps();
  let sent: unknown[] = [];
  deps.meta = (_phone, _template, components) => {
    sent = components;
    return Promise.resolve({ ok: true, messageId: "wa.test" });
  };
  assertEquals(await processBill(bill(), deps), "sent_whatsapp");
  assertEquals(sent, [{ type: "body", parameters: [
    { type: "text", text: "Asha" }, { type: "text", text: "600" },
    { type: "text", text: "https://pay.example/b?tok123" },
  ] }]);
});

Deno.test("no replacement link if a prior cancellation fails", async () => {
  const { deps, calls } = makeDeps({
    otherLinks: [{ id: "old", zoho_link_id: "prior", cancel_attempts: 1 }], cancelThrows: true,
  });
  assertEquals(await processBill(bill(), deps), "queued");
  assertEquals(calls.includes("zoho.create"), false);
});

Deno.test("missing bill page URL fails before creating any payment link", async () => {
  const { deps, calls } = makeDeps();
  deps.config.billPageBase = "";
  assertEquals(await processBill(bill(), deps), "queued");
  assertEquals(calls.includes("zoho.create"), false);
});

Deno.test("a changed recipient stops delivery after PDF generation", async () => {
  const { deps, calls } = makeDeps();
  const customer = await deps.db.customer("c1");
  deps.buildPdf = () => {
    deps.db.customer = () => Promise.resolve({ ...customer, phone: "919800000002" });
    return Promise.resolve(new Uint8Array());
  };
  assertEquals(await processBill(bill(), deps), "queued");
  assertEquals(calls.includes("meta"), false);
  assertEquals(calls.includes("requestCancel:b1"), true);
});

Deno.test("unauthenticated and non-POST calls never read business data", async () => {
  const { deps } = makeDeps();
  deps.businessName = () => Promise.reject(new Error("unexpected read"));
  assertEquals((await handleSendBills(new Request("https://x"), deps)).status, 401);
  assertEquals((await handleSendBills(new Request("https://x", { headers: authed().headers }), deps)).status, 405);
});

Deno.test("lost create response blocks a second Zoho POST and records an IST expiry", async () => {
  const { deps, calls, updates } = makeDeps();
  let reserved = false;
  deps.now = () => new Date("2026-12-14T20:00:00Z");
  deps.db.reserveLink = (_id, expiry) => {
    assertEquals(expiry, "2027-01-14");
    const allowed = !reserved;
    reserved = true;
    return Promise.resolve(allowed);
  };
  deps.zoho.create = ({ expiry }) => {
    calls.push("post:" + expiry);
    return Promise.reject(new Error("missing response"));
  };
  assertEquals(await processBill(bill(), deps), "queued");
  assertEquals(await processBill(bill({ attempts: 3 }), deps), "failed");
  assertEquals(calls, ["post:2027-01-14"]);
  assertEquals(last(updates).failure_reason, "Check payment link in Zoho before retrying: HKREF");
});
