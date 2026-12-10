export async function sendSms(
  to: string,
  templateId: string,
  vars: Record<string, string>,
): Promise<{ ok: boolean; reason?: string }> {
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
    });
    const json = await res.json().catch(() => ({}));
    if (!res.ok || json?.type === "error") {
      return { ok: false, reason: json?.message ?? `MSG91 HTTP ${res.status}` };
    }
    return { ok: true };
  } catch (e) {
    return { ok: false, reason: `MSG91 request failed: ${(e as Error).message}` };
  }
}
