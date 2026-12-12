// The bill SMS backup, shared by send-bills and whatsapp-webhook. mark_sms_sent makes it once-only.
import type { SmsResult } from "./msg91.ts";

export interface BillSmsDeps {
  config: { smsEnabled: boolean; smsTemplateId: string; billPageBase: string };
  db: {
    markSmsSent(billId: string): Promise<boolean>;
    updateBill(billId: string, fields: Record<string, unknown>): Promise<void>;
  };
  sms(to: string, templateId: string, vars: Record<string, string>): Promise<SmsResult>;
}

// Sends the SMS and sets the bill to sent_sms or failed. Returns null, changing nothing, when an
// SMS was already attempted for this bill. With SMS off (SMS_ENABLED unset) the bill just fails.
export async function sendBillSms(
  bill: { id: string; token: string },
  amount: number,
  phone: string,
  waReason: string,
  deps: BillSmsDeps,
): Promise<"sent_sms" | "failed" | null> {
  if (!deps.config.smsEnabled) {
    await deps.db.updateBill(bill.id, { status: "failed", failure_reason: `WhatsApp: ${waReason}` });
    return "failed";
  }
  if (!(await deps.db.markSmsSent(bill.id))) return null;
  const sms = await deps.sms(phone, deps.config.smsTemplateId, {
    amount: String(amount),
    url: `${deps.config.billPageBase}?${bill.token}`, // DLT: the dynamic part goes after '?'
  });
  if (sms.ok) {
    await deps.db.updateBill(bill.id, { status: "sent_sms", failure_reason: null });
    return "sent_sms";
  }
  await deps.db.updateBill(bill.id, {
    status: "failed",
    failure_reason: `WhatsApp: ${waReason}; SMS: ${sms.reason}`,
    ...(sms.unsure ? {} : { sms_sent_at: null }), // definitely not sent: a retry may send it
  });
  return "failed";
}
