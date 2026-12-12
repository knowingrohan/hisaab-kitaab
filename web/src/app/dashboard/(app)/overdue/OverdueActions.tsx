"use client";

import { useState } from "react";
import { WhatsAppIcon } from "@/components/WhatsAppIcon";
import { createClient } from "@/lib/supabase/client";
import { formatRupees } from "../_lib/format";
import type { CustomerBalance } from "../_lib/types";

type SendState = "sending" | "queued" | { error: string };

export function OverdueActions({ customers }: { customers: CustomerBalance[] }) {
  const [sent, setSent] = useState<Record<string, SendState>>({});

  function downloadCsv() {
    const rows = [
      ["Name", "Flat", "Society", "Phone", "Balance"],
      ...customers.map((customer) => [
        customer.name,
        customer.flat_number,
        customer.societies?.name ?? "",
        customer.phone ?? "",
        String(customer.balance),
      ]),
    ];
    const csv = rows
      .map((row) =>
        row.map((cell) => `"${String(cell).replaceAll('"', '""')}"`).join(",")
      )
      .join("\n");
    const url = URL.createObjectURL(new Blob([csv], { type: "text/csv" }));
    const anchor = document.createElement("a");
    anchor.href = url;
    anchor.download = "overdue-customers.csv";
    anchor.click();
    URL.revokeObjectURL(url);
  }

  // Queues the WhatsApp Business API bill template; the send-bills cron delivers it.
  async function sendWhatsApp(customer: CustomerBalance) {
    if (!window.confirm(`Send a WhatsApp bill of ${formatRupees(customer.balance)} to ${customer.name}?`)) return;
    setSent((s) => ({ ...s, [customer.id]: "sending" }));
    const { error } = await createClient().rpc("start_bill_batch", {
      p_client_request_id: crypto.randomUUID(),
      p_customer: customer.id,
    });
    setSent((s) => ({ ...s, [customer.id]: error ? { error: error.message } : "queued" }));
  }

  const remindable = customers.filter((customer) => customer.phone);

  return (
    <div className="flex flex-wrap gap-2">
      <button
        onClick={downloadCsv}
        className="min-h-11 rounded-lg border border-[#E2E4E9] bg-white px-4 text-sm font-semibold text-[#1A1C1C]"
      >
        Export CSV
      </button>
      {remindable.slice(0, 8).map((customer) => {
        const state = sent[customer.id];
        const label =
          state === "sending" ? "Sending…" : state === "queued" ? "Queued" : `${customer.flat_number} (${formatRupees(customer.balance)})`;
        return (
          <button
            key={customer.id}
            onClick={() => sendWhatsApp(customer)}
            disabled={state === "sending" || state === "queued"}
            title={typeof state === "object" ? state.error : "Send WhatsApp bill"}
            className="inline-flex min-h-11 items-center gap-2 rounded-lg bg-[#25D366] px-4 text-sm font-semibold text-white disabled:opacity-60"
          >
            <WhatsAppIcon className="h-4 w-4" />
            {typeof state === "object" ? `Failed: ${customer.flat_number}` : label}
          </button>
        );
      })}
    </div>
  );
}
