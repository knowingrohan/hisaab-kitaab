import { assertEquals } from "jsr:@std/assert@1";
import { type GatewayPayment, handleZohoWebhook, type ZohoWebhookDeps } from "../zoho-webhook/handler.ts";

const KEY = "signing-key";

async function sign(body: string, t = "1734340423138", key = KEY): Promise<string> {
  const k = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(key), { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
  );
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", k, new TextEncoder().encode(`${t}.${body}`)));
  return `t=${t},v=` + [...mac].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// Shape from https://www.zoho.com/in/payments/api/v1/webhooks-events/ (payment_link.paid).
function paidEvent(amount = "600.00", eventType = "payment_link.paid"): string {
  return JSON.stringify({
    event_id_str: "3000000040050",
    event_type: eventType,
    live_mode: false,
    event_object: {
      payment_links: {
        payment_link_id: "3000000040011",
        reference_id: "HKABC123",
        amount,
        amount_paid: amount,
        currency: "INR",
        status: "paid",
        // 2026-12-11 20:00 UTC = 2026-12-12 01:30 IST
        payments: [{ payment_id: "3000000040031", amount, status: "succeeded", date: 1797019200 }],
      },
    },
  });
}

function makeDeps(result = "recorded") {
  const calls: GatewayPayment[] = [];
  const issues: string[] = [];
  const deps: ZohoWebhookDeps = {
    liveMode: false,
    recordException: (issue) => { issues.push(issue.reason); return Promise.resolve(); },
    signingKey: KEY,
    recordPayment: (p) => {
      calls.push(p);
      return Promise.resolve(result);
    },
  };
  return { deps, calls, issues };
}

async function post(body: string, deps: ZohoWebhookDeps, signature?: string | null): Promise<Response> {
  const headers: Record<string, string> = {};
  const sig = signature === undefined ? await sign(body) : signature;
  if (sig !== null) headers["x-zoho-webhook-signature"] = sig;
  return await handleZohoWebhook(new Request("https://x/zoho-webhook", { method: "POST", headers, body }), deps);
}

Deno.test("bad or missing signature is rejected without a DB call", async () => {
  const { deps, calls } = makeDeps();
  const body = paidEvent();
  assertEquals((await post(body, deps, await sign(body, "1734340423138", "wrong"))).status, 401);
  assertEquals((await post(body, deps, null)).status, 401);
  assertEquals((await post(body, deps, "garbage")).status, 401);
  assertEquals(calls.length, 0);
});

Deno.test("a paid link records the payment in whole rupees with the IST date", async () => {
  const { deps, calls } = makeDeps();
  const res = await post(paidEvent("600.00"), deps);
  assertEquals(res.status, 200);
  assertEquals(calls, [{ reference: "HKABC123", gatewayPaymentId: "3000000040031", amount: 600, paidOn: "2026-12-12" }]);
});

Deno.test("duplicate and unknown reference both answer 200", async () => {
  for (const result of ["duplicate", "unknown_reference"]) {
    const { deps, issues } = makeDeps(result);
    assertEquals((await post(paidEvent(), deps)).status, 200);
    assertEquals(issues, result === "duplicate" ? [] : ["unknown_reference"]);
  }
});

Deno.test("paise, overflow and non-INR payments are retained for review without credit", async () => {
  const { deps, calls, issues } = makeDeps();
  for (const event of [paidEvent("600.50"), paidEvent("2147483648"), paidEvent().replace("INR", "USD")]) {
    assertEquals((await post(event, deps)).status, 200);
  }
  assertEquals(issues, ["invalid_amount", "invalid_amount", "wrong_currency"]);
  assertEquals(calls.length, 0);
});

Deno.test("production ignores test payments and retries failed reconciliation writes", async () => {
  const { deps, calls } = makeDeps();
  assertEquals((await post(paidEvent(), { ...deps, liveMode: true })).status, 400);
  deps.recordException = () => Promise.reject(new Error("offline"));
  assertEquals((await post(paidEvent("0.50"), deps)).status, 500);
  assertEquals(calls.length, 0);
});

Deno.test("other events answer 200 and record nothing", async () => {
  const { deps, calls } = makeDeps();
  assertEquals((await post(paidEvent("600.00", "payment_link.canceled"), deps)).status, 200);
  assertEquals((await post(paidEvent("600.00", "payment.succeeded"), deps)).status, 200);
  assertEquals(calls.length, 0);
});

Deno.test("a DB error answers 500 so Zoho retries", async () => {
  const deps: ZohoWebhookDeps = { ...makeDeps().deps, recordPayment: () => Promise.reject(new Error("db down")) };
  assertEquals((await post(paidEvent(), deps)).status, 500);
});

Deno.test("non-POST is refused", async () => {
  const { deps } = makeDeps();
  assertEquals((await handleZohoWebhook(new Request("https://x/zoho-webhook"), deps)).status, 405);
});
