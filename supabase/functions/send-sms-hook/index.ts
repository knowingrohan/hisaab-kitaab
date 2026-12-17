import { channelFor } from "../_shared/db.ts";
import { authComponents, HOOK_SEND_TIMEOUT_MS, sendTemplate } from "../_shared/meta.ts";
import { sendSms } from "../_shared/msg91.ts";
import { handleHook } from "./handler.ts";

const deps = {
  hookSecret: Deno.env.get("SEND_SMS_HOOK_SECRET") ?? "",
  metaTemplate: Deno.env.get("META_LOGIN_TEMPLATE") ?? "",
  msg91TemplateId: Deno.env.get("MSG91_LOGIN_TEMPLATE_ID") ?? "",
  smsEnabled: Deno.env.get("SMS_ENABLED") === "true",
  channelFor,
  sendWhatsApp: (to: string, template: string, code: string) =>
    sendTemplate(to, template, authComponents(code), HOOK_SEND_TIMEOUT_MS),
  // ponytail: MSG91 template variable assumed to be "OTP"; match it to the DLT flow template.
  sendSms: (to: string, templateId: string, code: string) => sendSms(to, templateId, { OTP: code }, HOOK_SEND_TIMEOUT_MS),
};

Deno.serve((req) => handleHook(req, deps));
