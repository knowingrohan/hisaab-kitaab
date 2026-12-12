import { assertEquals } from "jsr:@std/assert@1";
import { handleWhatsAppWebhook, type WebhookBill, type WebhookDeps } from "../whatsapp-webhook/handler.ts";

const SECRET = "app-secret";

async function sign(body: string, secret = SECRET): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret), { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
  );
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body)));
  return "sha256=" + [...mac].map((b) => b.toString(16).padStart(2, "0")).join("");
}

function payload(status: string, id = "wamid.1"): string {
  return JSON.stringify({
    object: "whatsapp_business_account",
    entry: [{ changes: [{ field: "messages", value: { statuses: [{
      id, status, recipient_id: "919800000001",
      ...(status === "failed" ? { errors: [{ code: 131026, title: "Message undeliverable" }] } : {}),
    }] } }] }],
  });
}

async function post(body: string, deps: WebhookDeps, signature?: string): Promise<Response> {
  const req = new Request("https://x/whatsapp-webhook", {
    method: "POST",
    headers: { "X-Hub-Signature-256": signature ?? await sign(body) },
    body,
  });
  return await handleWhatsAppWebhook(req, deps);
}

function makeDeps(bills: Record<string, WebhookBill> = {
  "wamid.1": { id: "b1", token: "tok123", amount: 600, status: "sent_whatsapp", phone: "919800000001" },
}) {
  const smsSent = new Set<string>(); // mark_sms_sent semantics: true once per bill
  const smsCalls: { to: string; vars: Record<string, string> }[] = [];
  const updates: Record<string, unknown>[] = [];
  let dbCalls = 0;
  const deps: WebhookDeps = {
    appSecret: SECRET,
    verifyToken: "verify-me",
    config: { smsEnabled: true, smsTemplateId: "tpl", billPageBase: "https://pay.example/b" },
    db: {
      billByMessage: (id) => {
        dbCalls++;
        return Promise.resolve(bills[id] ?? null);
      },
      markSmsSent: (id) => {
        dbCalls++;
        if (smsSent.has(id)) return Promise.resolve(false);
        smsSent.add(id);
        return Promise.resolve(true);
      },
      updateBill: (id, fields) => {
        dbCalls++;
        updates.push({ id, ...fields });
        const b = Object.values(bills).find((x) => x.id === id);
        if (b && typeof fields.status === "string") b.status = fields.status;
        return Promise.resolve();
      },
    },
    sms: (to, _tpl, vars) => {
      smsCalls.push({ to, vars });
      return Promise.resolve({ ok: true });
    },
  };
  return { deps, smsCalls, updates, dbCalls: () => dbCalls };
}

Deno.test("GET answers the challenge only with the right verify token", async () => {
  const { deps } = makeDeps();
  const ok = await handleWhatsAppWebhook(
    new Request("https://x/w?hub.mode=subscribe&hub.verify_token=verify-me&hub.challenge=42"), deps,
  );
  assertEquals([ok.status, await ok.text()], [200, "42"]);
  const bad = await handleWhatsAppWebhook(
    new Request("https://x/w?hub.mode=subscribe&hub.verify_token=nope&hub.challenge=42"), deps,
  );
  assertEquals(bad.status, 403);
});

Deno.test("bad signature -> 401 and no DB call", async () => {
  const { deps, dbCalls, smsCalls } = makeDeps();
  const res = await post(payload("failed"), deps, await sign("other", SECRET));
  assertEquals(res.status, 401);
  assertEquals(dbCalls(), 0);
  assertEquals(smsCalls.length, 0);
});

Deno.test("failed status -> one SMS with the bill page link, bill sent_sms", async () => {
  const { deps, smsCalls, updates } = makeDeps();
  const res = await post(payload("failed"), deps);
  assertEquals(res.status, 200);
  assertEquals(smsCalls, [{ to: "919800000001", vars: { amount: "600", url: "https://pay.example/b?tok123" } }]);
  assertEquals(updates.at(-1), { id: "b1", status: "sent_sms", failure_reason: null });
});

Deno.test("same failed payload delivered twice -> still one SMS", async () => {
  const { deps, smsCalls } = makeDeps();
  const body = payload("failed");
  assertEquals((await post(body, deps)).status, 200);
  assertEquals((await post(body, deps)).status, 200);
  assertEquals(smsCalls.length, 1);
});

Deno.test("same failed payload delivered concurrently -> one SMS, status not overwritten", async () => {
  const { deps, smsCalls, updates } = makeDeps();
  const body = payload("failed");
  await Promise.all([post(body, deps), post(body, deps)]);
  assertEquals(smsCalls.length, 1);
  assertEquals(updates.filter((u) => u.status === "failed").length, 0);
});

Deno.test("delivered status -> no SMS", async () => {
  const { deps, smsCalls } = makeDeps();
  assertEquals((await post(payload("delivered"), deps)).status, 200);
  assertEquals(smsCalls.length, 0);
});

Deno.test("unknown message id -> 200, no SMS", async () => {
  const { deps, smsCalls } = makeDeps();
  assertEquals((await post(payload("failed", "wamid.other"), deps)).status, 200);
  assertEquals(smsCalls.length, 0);
});

Deno.test("SMS fails -> bill failed with both reasons", async () => {
  const { deps, updates } = makeDeps();
  deps.sms = () => Promise.resolve({ ok: false, reason: "DLT rejected" });
  assertEquals((await post(payload("failed"), deps)).status, 200);
  assertEquals(updates.at(-1)?.status, "failed");
  assertEquals(updates.at(-1)?.failure_reason, "WhatsApp: Message undeliverable; SMS: DLT rejected");
});

Deno.test("valid signature but malformed JSON -> 200, no SMS", async () => {
  const { deps, smsCalls } = makeDeps();
  assertEquals((await post("not json", deps)).status, 200);
  assertEquals(smsCalls.length, 0);
});
