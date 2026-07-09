"use client";

import { buildWhatsAppReminderUrl, formatRupees } from "../_lib/format";
import type { AppConfig, CustomerBalance } from "../_lib/types";

export function OverdueActions({
  customers,
  config,
}: {
  customers: CustomerBalance[];
  config: AppConfig | null;
}) {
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

  const remindable = customers.filter((customer) => customer.phone);

  return (
    <div className="flex flex-wrap gap-2">
      <button
        onClick={downloadCsv}
        className="min-h-11 rounded-lg border border-[#E2E4E9] bg-white px-4 text-sm font-semibold text-[#1A1C1C]"
      >
        Export CSV
      </button>
      {remindable.slice(0, 8).map((customer) => (
        <a
          key={customer.id}
          href={buildWhatsAppReminderUrl({
            phone: customer.phone!,
            name: customer.name,
            businessName: config?.business_name || "Santhe Ledger",
            balance: customer.balance,
            upiId: config?.upi_id,
          })}
          target="_blank"
          className="inline-flex min-h-11 items-center rounded-lg bg-[#16A34A] px-4 text-sm font-semibold text-white"
        >
          WhatsApp {customer.flat_number} ({formatRupees(customer.balance)})
        </a>
      ))}
    </div>
  );
}
