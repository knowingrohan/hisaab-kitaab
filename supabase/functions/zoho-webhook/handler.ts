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

export interface ZohoWebhookDeps {
  signingKey: string;
  // record_gateway_payment: 'recorded' | 'duplicate' | 'unknown_reference'
  recordPayment(p: GatewayPayment): Promise<string>;
}

const IST_OFFSET_SECONDS = 5.5 * 3600;

// "600.00" → 600; paise or anything malformed → null.
export function wholeRupees(amount: unknown): number | null {
  const s = String(amount ?? "");
  return /^\d+(\.0+)?$/.test(s) && Number.parseInt(s, 10) > 0 ? Number.parseInt(s, 10) : null;
}

const istDate = (unixSeconds: number): string =>
  new Date((unixSeconds + IST_OFFSET_SECONDS) * 1000).toISOString().slice(0, 10);

// deno-lint-ignore no-explicit-any
const asArray = (v: unknown): any[] => (Array.isArray(v) ? v : []);

class BadPayload extends Error {}

// The succeeded payments of a payment_link.paid event; other events yield none.
export function paidPayments(payload: unknown): GatewayPayment[] {
  const event = payload as { event_type?: unknown; event_object?: { payment_links?: Record<string, unknown> } };
  if (event?.event_type !== "payment_link.paid") return [];
  const link = event.event_object?.payment_links;
  const reference = typeof link?.reference_id === "string" ? link.reference_id : "";
  if (!reference) throw new BadPayload("paid link without reference_id");
  return asArray(link?.payments).filter((p) => p?.status === "succeeded").map((p) => {
    const amount = wholeRupees(p.amount);
    if (amount === null) throw new BadPayload(`amount ${p.amount} is not whole rupees`);
    if (typeof p.payment_id !== "string" || !p.payment_id) throw new BadPayload("payment without payment_id");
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
  let payments: GatewayPayment[];
  try {
    payments = paidPayments(JSON.parse(body));
  } catch (e) {
    console.error("zoho webhook: bad payload", e instanceof Error ? e.message : e);
    return new Response("Bad payload", { status: 400 });
  }
  try {
    for (const p of payments) {
      const result = await deps.recordPayment(p);
      if (result === "unknown_reference") console.error("zoho webhook: payment with no matching bill", p.reference, p.gatewayPaymentId);
    }
  } catch (e) {
    // DB or network error: let Zoho redeliver; the unique gateway id keeps the retry from double-counting.
    console.error("zoho webhook failed", e instanceof Error ? e.message : e);
    return new Response("Retry", { status: 500 });
  }
  return new Response("ok", { status: 200 });
}
