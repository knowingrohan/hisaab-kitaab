// Meta WhatsApp status webhook: a bill message that failed to deliver gets one SMS backup.
// Payload: https://developers.facebook.com/docs/whatsapp/cloud-api/webhooks/components#statuses-object
import { type BillSmsDeps, sendBillSms } from "../_shared/bill_sms.ts";
import { safeEqual, verifyMetaSignature } from "../_shared/verify.ts";

export interface WebhookBill {
  id: string;
  token: string;
  amount: number;
  status: string;
  phone: string | null;
}

export interface WebhookDeps extends BillSmsDeps {
  appSecret: string;
  verifyToken: string;
  db: BillSmsDeps["db"] & { billByMessage(waMessageId: string): Promise<WebhookBill | null> };
}

interface FailedStatus {
  id: string;
  reason: string;
}

// Meta's subscription handshake.
function verifySubscription(url: URL, verifyToken: string): Response {
  const token = url.searchParams.get("hub.verify_token") ?? "";
  if (url.searchParams.get("hub.mode") !== "subscribe" || !verifyToken || !safeEqual(token, verifyToken)) {
    return new Response("Forbidden", { status: 403 });
  }
  return new Response(url.searchParams.get("hub.challenge") ?? "", { status: 200 });
}

// deno-lint-ignore no-explicit-any
const asArray = (v: unknown): any[] => (Array.isArray(v) ? v : []);

// The 'failed' statuses in a payload; everything else (sent, delivered, read, messages) is ignored.
export function failedStatuses(payload: unknown): FailedStatus[] {
  const out: FailedStatus[] = [];
  for (const entry of asArray((payload as { entry?: unknown })?.entry)) {
    for (const change of asArray(entry?.changes)) {
      for (const s of asArray(change?.value?.statuses)) {
        if (s?.status !== "failed" || typeof s.id !== "string") continue;
        const err = asArray(s.errors)[0];
        out.push({ id: s.id, reason: err?.title ?? err?.message ?? "WhatsApp delivery failed" });
      }
    }
  }
  return out;
}

async function handleFailed(f: FailedStatus, deps: WebhookDeps): Promise<void> {
  const bill = await deps.db.billByMessage(f.id);
  // ponytail: a failure that beats the worker's wa_message_id write finds no bill and is dropped;
  // Meta reports failures seconds later, so the window is small. Login-code messages land here too.
  if (!bill || bill.status !== "sent_whatsapp" || !bill.phone) return;
  // null: another delivery of this status already sent (or is sending) the SMS.
  await sendBillSms(bill, bill.amount, bill.phone, f.reason, deps);
}

export async function handleWhatsAppWebhook(req: Request, deps: WebhookDeps): Promise<Response> {
  if (req.method === "GET") return verifySubscription(new URL(req.url), deps.verifyToken);
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405 });

  const body = await req.text();
  if (!deps.appSecret || !(await verifyMetaSignature(body, req.headers.get("X-Hub-Signature-256"), deps.appSecret))) {
    return new Response("Unauthorized", { status: 401 });
  }
  let payload: unknown;
  try {
    payload = JSON.parse(body);
  } catch {
    console.error("whatsapp webhook: signed body is not JSON");
    return new Response("ok", { status: 200 });
  }
  try {
    for (const f of failedStatuses(payload)) await handleFailed(f, deps);
  } catch (e) {
    // A DB or network error: let Meta retry. mark_sms_sent keeps the retry from sending twice.
    console.error("whatsapp webhook failed", e instanceof Error ? e.message : e);
    return new Response("Retry", { status: 500 });
  }
  return new Response("ok", { status: 200 });
}
