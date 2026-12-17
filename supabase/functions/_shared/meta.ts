// unsure: no clear answer (timeout, network, 5xx), so Meta may have sent it anyway.
export type MetaResult = { ok: true; messageId: string } | { ok: false; reason: string; unsure?: boolean };
export const SEND_TIMEOUT_MS = 10_000;
// Supabase Auth gives the Send SMS hook 5 seconds in total, so the login code send must give up sooner.
export const HOOK_SEND_TIMEOUT_MS = 3_500;

// Meta's authentication-template format: the code in the body and in the copy-code button.
export function authComponents(code: string): unknown[] {
  return [
    { type: "body", parameters: [{ type: "text", text: code }] },
    { type: "button", sub_type: "url", index: "0", parameters: [{ type: "text", text: code }] },
  ];
}

export async function sendTemplate(
  to: string,
  template: string,
  components: unknown[],
  timeoutMs: number = SEND_TIMEOUT_MS,
): Promise<MetaResult> {
  const phoneNumberId = Deno.env.get("META_PHONE_NUMBER_ID");
  const token = Deno.env.get("META_ACCESS_TOKEN");
  if (!phoneNumberId || !token) return { ok: false, reason: "Meta credentials not configured" };
  try {
    const res = await fetch(`https://graph.facebook.com/v21.0/${phoneNumberId}/messages`, {
      method: "POST",
      headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        messaging_product: "whatsapp",
        to,
        type: "template",
        template: {
          name: template,
          language: { code: Deno.env.get("META_TEMPLATE_LANG") ?? "en" },
          components,
        },
      }),
      signal: AbortSignal.timeout(timeoutMs),
    });
    const json = await res.json().catch(() => ({}));
    if (!res.ok) return { ok: false, reason: json?.error?.message ?? `Meta HTTP ${res.status}`, unsure: res.status >= 500 };
    const messageId = json?.messages?.[0]?.id;
    return messageId ? { ok: true, messageId } : { ok: false, reason: "Meta returned no message id" };
  } catch (e) {
    return { ok: false, reason: `Meta request failed: ${(e as Error).message}`, unsure: true };
  }
}
