import { Webhook } from "npm:standardwebhooks@1.0.0";
import { normalizeIndianPhone } from "../_shared/phone.ts";

type SendResult = { ok: boolean; reason?: string };

export interface HookDeps {
  hookSecret: string; // as configured: "v1,whsec_<base64>"
  metaTemplate: string;
  msg91TemplateId: string;
  smsEnabled: boolean; // SMS_ENABLED=true turns on the MSG91 channel
  channelFor: (phone: string) => Promise<string | null>;
  sendWhatsApp: (to: string, template: string, code: string) => Promise<SendResult>;
  sendSms: (to: string, templateId: string, code: string) => Promise<SendResult>;
}

function fail(status: number, message: string): Response {
  return Response.json({ error: { http_code: status, message } }, { status });
}

export async function handleHook(req: Request, deps: HookDeps): Promise<Response> {
  const payload = await req.text();
  let event: { user?: { phone?: string }; sms?: { otp?: string } };
  try {
    const secret = deps.hookSecret.replace(/^v1,whsec_/, "");
    event = new Webhook(secret).verify(payload, Object.fromEntries(req.headers)) as typeof event;
  } catch {
    return fail(401, "Invalid signature");
  }

  const phone = normalizeIndianPhone(event.user?.phone ?? "");
  const code = event.sms?.otp;
  if (!phone || !code) return fail(400, "Missing phone or code");

  let channel: string | null;
  try {
    channel = await deps.channelFor(phone);
  } catch (e) {
    console.error("channelFor failed", e);
    return fail(500, "Could not look up login channel");
  }
  // Same empty answer as success so strangers cannot probe which numbers are registered.
  if (!channel) return Response.json({});

  if (channel !== "whatsapp" && !deps.smsEnabled) return fail(400, "SMS login is not available. Use WhatsApp.");
  const started = Date.now();
  const result = channel === "whatsapp"
    ? await deps.sendWhatsApp(phone, deps.metaTemplate, code)
    : await deps.sendSms(phone, deps.msg91TemplateId, code);
  if (!result.ok) {
    console.error("send failed", channel, `${Date.now() - started}ms`, result.reason);
    return fail(500, deps.smsEnabled ? "Could not send the code. Try again or use SMS." : "Could not send the code. Try again.");
  }
  return Response.json({});
}
