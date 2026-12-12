import { serviceClient } from "../_shared/db.ts";
import { sendSms } from "../_shared/msg91.ts";
import { handleWhatsAppWebhook, type WebhookDeps } from "./handler.ts";

const db = serviceClient();

const deps: WebhookDeps = {
  appSecret: Deno.env.get("META_APP_SECRET") ?? "",
  verifyToken: Deno.env.get("META_VERIFY_TOKEN") ?? "",
  config: {
    smsEnabled: Deno.env.get("SMS_ENABLED") === "true",
    smsTemplateId: Deno.env.get("MSG91_BILL_TEMPLATE_ID") ?? "",
    billPageBase: Deno.env.get("BILL_PAGE_BASE") ?? "",
  },
  db: {
    billByMessage: async (waMessageId) => {
      const { data, error } = await db.from("bills").select("id, token, amount, status, customers(phone)")
        .eq("wa_message_id", waMessageId).maybeSingle();
      if (error) throw new Error(`bill lookup: ${error.message}`);
      if (!data) return null;
      const c = data.customers as unknown as { phone: string | null } | null;
      return { id: data.id, token: data.token, amount: data.amount, status: data.status, phone: c?.phone ?? null };
    },
    markSmsSent: async (id) => {
      const { data, error } = await db.rpc("mark_sms_sent", { p_bill: id });
      if (error) throw new Error(`mark_sms_sent: ${error.message}`);
      return data as boolean;
    },
    updateBill: async (id, fields) => {
      const { error } = await db.from("bills").update(fields).eq("id", id);
      if (error) throw new Error(`update bill: ${error.message}`);
    },
  },
  sms: sendSms,
};

Deno.serve((req) => handleWhatsAppWebhook(req, deps));
