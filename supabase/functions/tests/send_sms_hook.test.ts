import { assertEquals } from "jsr:@std/assert@1";
import { Webhook } from "npm:standardwebhooks@1.0.0";
import { handleHook, type HookDeps } from "../send-sms-hook/handler.ts";
import { verifyMetaSignature } from "../_shared/verify.ts";

const SECRET_B64 = btoa("0123456789abcdef0123456789abcdef");
const HOOK_SECRET = `v1,whsec_${SECRET_B64}`;
const body = JSON.stringify({ user: { phone: "919876543210" }, sms: { otp: "654321" } });

function signedRequest(payload = body, secretB64 = SECRET_B64): Request {
  const id = "msg_1";
  const ts = new Date();
  const sig = new Webhook(secretB64).sign(id, ts, payload);
  return new Request("http://hook", {
    method: "POST",
    body: payload,
    headers: {
      "webhook-id": id,
      "webhook-timestamp": String(Math.floor(ts.getTime() / 1000)),
      "webhook-signature": sig,
    },
  });
}

function makeDeps(channel: string | null, over: Partial<HookDeps> = {}) {
  const calls: Array<{ via: string; to: string; code: string }> = [];
  const deps: HookDeps = {
    hookSecret: HOOK_SECRET,
    metaTemplate: "login_code",
    msg91TemplateId: "tpl_1",
    smsEnabled: true,
    channelFor: () => Promise.resolve(channel),
    sendWhatsApp: (to, _t, code) => {
      calls.push({ via: "meta", to, code });
      return Promise.resolve({ ok: true });
    },
    sendSms: (to, _t, code) => {
      calls.push({ via: "msg91", to, code });
      return Promise.resolve({ ok: true });
    },
    ...over,
  };
  return { deps, calls };
}

Deno.test("bad signature -> 401, nothing sent", async () => {
  const { deps, calls } = makeDeps("sms");
  const res = await handleHook(signedRequest(body, btoa("another-secret-another-secret-xx")), deps);
  assertEquals(res.status, 401);
  assertEquals(calls.length, 0);
});

Deno.test("no channel -> 200 empty body, nothing sent", async () => {
  const { deps, calls } = makeDeps(null);
  const res = await handleHook(signedRequest(), deps);
  assertEquals(res.status, 200);
  assertEquals(await res.json(), {});
  assertEquals(calls.length, 0);
});

Deno.test("empty hook secret -> 401", async () => {
  const { deps, calls } = makeDeps("sms", { hookSecret: "" });
  const res = await handleHook(signedRequest(), deps);
  assertEquals(res.status, 401);
  assertEquals(calls.length, 0);
});

Deno.test("whatsapp -> Meta called with phone and code", async () => {
  const { deps, calls } = makeDeps("whatsapp");
  const res = await handleHook(signedRequest(), deps);
  assertEquals(res.status, 200);
  assertEquals(calls, [{ via: "meta", to: "919876543210", code: "654321" }]);
});

Deno.test("sms -> MSG91 called", async () => {
  const { deps, calls } = makeDeps("sms");
  const res = await handleHook(signedRequest(), deps);
  assertEquals(res.status, 200);
  assertEquals(calls, [{ via: "msg91", to: "919876543210", code: "654321" }]);
});

Deno.test("sms channel with SMS off -> 400, nothing sent", async () => {
  const { deps, calls } = makeDeps("sms", { smsEnabled: false });
  const res = await handleHook(signedRequest(), deps);
  assertEquals(res.status, 400);
  assertEquals(calls.length, 0);
});

Deno.test("Meta failure -> 500 with generic message", async () => {
  const { deps } = makeDeps("whatsapp", {
    sendWhatsApp: () => Promise.resolve({ ok: false, reason: "template missing" }),
  });
  const res = await handleHook(signedRequest(), deps);
  assertEquals(res.status, 500);
  const json = await res.json();
  assertEquals(json.error.http_code, 500);
  assertEquals(json.error.message, "Could not send the code. Try again or use SMS.");
});

Deno.test("verifyMetaSignature accepts good, rejects bad", async () => {
  const key = await crypto.subtle.importKey("raw", new TextEncoder().encode("s3cret"),
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode("hi")));
  const hex = [...mac].map((b) => b.toString(16).padStart(2, "0")).join("");
  assertEquals(await verifyMetaSignature("hi", `sha256=${hex}`, "s3cret"), true);
  assertEquals(await verifyMetaSignature("hi", `sha256=${hex}`, "other"), false);
  assertEquals(await verifyMetaSignature("hi", null, "s3cret"), false);
});
