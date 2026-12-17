import { SEND_TIMEOUT_MS } from "./meta.ts";

// unsure: no clear answer (timeout, network, 5xx), so MSG91 may have sent it anyway.
export type SmsResult = { ok: boolean; reason?: string; unsure?: boolean };

export async function sendSms(
  to: string,
  templateId: string,
  vars: Record<string, string>,
  timeoutMs: number = SEND_TIMEOUT_MS,
): Promise<SmsResult> {
  const authkey = Deno.env.get("MSG91_AUTH_KEY");
  if (!authkey) return { ok: false, reason: "MSG91 credentials not configured" };
  try {
    const res = await fetch("https://control.msg91.com/api/v5/flow", {
      method: "POST",
      headers: { authkey, "Content-Type": "application/json" },
      body: JSON.stringify({
        template_id: templateId,
        short_url: "0",
        recipients: [{ mobiles: to, ...vars }],
      }),
      signal: AbortSignal.timeout(timeoutMs),
    });
    const json = await res.json().catch(() => ({}));
    if (!res.ok || json?.type === "error") {
      return { ok: false, reason: json?.message ?? `MSG91 HTTP ${res.status}`, unsure: res.status >= 500 };
    }
    return { ok: true };
  } catch (e) {
    return { ok: false, reason: `MSG91 request failed: ${(e as Error).message}`, unsure: true };
  }
}
