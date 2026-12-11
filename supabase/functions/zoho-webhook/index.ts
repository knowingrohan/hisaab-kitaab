import { serviceClient } from "../_shared/db.ts";
import { handleZohoWebhook, type ZohoWebhookDeps } from "./handler.ts";

const db = serviceClient();

const deps: ZohoWebhookDeps = {
  signingKey: Deno.env.get("ZOHO_WEBHOOK_SECRET") ?? "",
  recordPayment: async (p) => {
    const { data, error } = await db.rpc("record_gateway_payment", {
      p_reference: p.reference,
      p_gateway_payment_id: p.gatewayPaymentId,
      p_amount: p.amount,
      p_paid_on: p.paidOn,
    });
    if (error) throw new Error(`record_gateway_payment: ${error.message}`);
    return data as string;
  },
};

Deno.serve((req) => handleZohoWebhook(req, deps));
