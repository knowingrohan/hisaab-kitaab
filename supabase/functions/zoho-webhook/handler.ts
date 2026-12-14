// Zoho Payments webhook: a paid payment link records the payment once, against the bill's reference.
// Payload: https://www.zoho.com/in/payments/api/v1/webhooks-events/ (payment_link.paid). Amounts are
// decimal rupee strings ("600.00"), not paise.
import { verifyZohoSignature } from "../_shared/verify.ts";

export interface GatewayPayment {
  reference: string;
  gatewayPaymentId: string;
  amount: number; // whole rupees
  paidOn: string; // YYYY-MM-DD in IST
}

export interface PaymentException {
  gatewayPaymentId: string;
  reference: string;
  amountText: string;
  reason: "invalid_amount" | "unknown_reference" | "wrong_currency";
}

export interface ZohoWebhookDeps {
  recordException(issue: PaymentException): Promise<void>;
  liveMode: boolean;
  signingKey: string;
  // record_gateway_payment: 'recorded' | 'duplicate' | 'unknown_reference'
  recordPayment(p: GatewayPayment): Promise<string>;
}

const IST_OFFSET_SECONDS = 5.5 * 3600;

// "600.00" → 600; paise or anything malformed → null.
export function wholeRupees(amount: unknown): number | null {
  const s = String(amount ?? "");
  const value = Number(s);
  return /^\d+(\.0+)?$/.test(s) && value > 0 && value <= 2147483647 ? value : null;
}

const istDate = (unixSeconds: number): string =>
  new Date((unixSeconds + IST_OFFSET_SECONDS) * 1000).toISOString().slice(0, 10);

// deno-lint-ignore no-explicit-any
const asArray = (v: unknown): any[] => (Array.isArray(v) ? v : []);

class BadPayload extends Error {}

// The succeeded payments of a payment_link.paid event; other events yield none.
export function paidPayments(payload: unknown, liveMode: boolean): (GatewayPayment | PaymentException)[] {
  const event = payload as { event_type?: unknown; live_mode?: unknown; event_object?: { payment_links?: Record<string, unknown> } };
  if (event?.event_type !== "payment_link.paid") return [];
  if (event.live_mode !== liveMode) throw new BadPayload("Unexpected gateway environment");
  const link = event.event_object?.payment_links;
  const reference = typeof link?.reference_id === "string" ? link.reference_id : "";
  const succeeded = asArray(link?.payments).filter((p) => p?.status === "succeeded");
  if (!succeeded.length) throw new BadPayload("No successful payment");
  return succeeded.map((p): GatewayPayment | PaymentException => {
    const amount = wholeRupees(p.amount);
    if (typeof p.payment_id !== "string" || !p.payment_id) throw new BadPayload("payment without payment_id");
    if (!reference || amount === null || link?.currency !== "INR" || (p.currency && p.currency !== "INR")) {
      return {
        reference, gatewayPaymentId: p.payment_id, amountText: String(p.amount ?? ""),
        reason: !reference ? "unknown_reference" : amount === null ? "invalid_amount" : "wrong_currency",
      };
    }
    const paidOn = istDate(typeof p.date === "number" ? p.date : Date.now() / 1000);
    return { reference, gatewayPaymentId: p.payment_id, amount, paidOn };
  });
}

export async function handleZohoWebhook(req: Request, deps: ZohoWebhookDeps): Promise<Response> {
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });
  const body = await req.text();
  if (!(await verifyZohoSignature(body, req.headers.get("x-zoho-webhook-signature"), deps.signingKey))) {
    return new Response("Unauthorized", { status: 401 });
  }
  let payments: (GatewayPayment | PaymentException)[];
  try {
    payments = paidPayments(JSON.parse(body), deps.liveMode);
  } catch (e) {
    console.error("zoho webhook: bad payload", e instanceof Error ? e.message : e);
    return new Response("Bad payload", { status: 400 });
  }
  try {
    for (const p of payments) {
      if ("reason" in p) {
        await deps.recordException(p);
        continue;
      }
      const result = await deps.recordPayment(p);
      if (result === "unknown_reference") {
        await deps.recordException({ reference: p.reference, gatewayPaymentId: p.gatewayPaymentId,
          amountText: String(p.amount), reason: "unknown_reference" });
      } else if (result !== "recorded" && result !== "duplicate") {
        throw new Error("Unexpected gateway result");
      }
    }
  } catch (e) {
    // DB or network error: let Zoho redeliver; the unique gateway id keeps the retry from double-counting.
    console.error("zoho webhook failed", e instanceof Error ? e.message : e);
    return new Response("Retry", { status: 500 });
  }
  return new Response("ok", { status: 200 });
}
