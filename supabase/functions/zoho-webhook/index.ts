import { serviceClient } from "../_shared/db.ts";
import { handleZohoWebhook, type ZohoWebhookDeps } from "./handler.ts";

const db = serviceClient();

const deps: ZohoWebhookDeps = {
  liveMode: Deno.env.get("ZOHO_TEST_MODE") !== "true",
  recordException: async (issue) => {
    const { error } = await db.from("gateway_exceptions").upsert({
      gateway_payment_id: issue.gatewayPaymentId, reference: issue.reference,
      amount_text: issue.amountText, reason: issue.reason,
    }, { onConflict: "gateway_payment_id", ignoreDuplicates: true });
    if (error) throw new Error("Could not persist gateway exception");
  },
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
