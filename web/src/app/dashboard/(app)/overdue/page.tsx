import { createClient } from "@/lib/supabase/server";
import { EmptyState } from "../_components/EmptyState";
import { StatCard } from "../_components/StatCard";
import { getAppConfig, getCustomersWithBalances } from "../_lib/data";
import { formatRupees } from "../_lib/format";
import { OverdueActions } from "./OverdueActions";

export default async function OverduePage() {
  const supabase = await createClient();
  const [config, customers] = await Promise.all([
    getAppConfig(supabase),
    getCustomersWithBalances(supabase),
  ]);
  const threshold = config?.threshold_amount ?? 200;
  const overdue = customers.filter((customer) => customer.balance >= threshold);
  const totalOverdue = overdue.reduce((sum, customer) => sum + customer.balance, 0);
  const grouped = overdue.reduce((groups, customer) => {
    const key = customer.societies?.name ?? "Unassigned";
    groups.set(key, [...(groups.get(key) ?? []), customer]);
    return groups;
  }, new Map<string, typeof overdue>());

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-xl font-semibold text-[#1A1C1C]">Overdue</h1>
        <p className="mt-1 text-sm text-[#5D5F5F]">
          Customers with balance at or above {formatRupees(threshold)}.
        </p>
      </div>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <StatCard label="Overdue customers" value={String(overdue.length)} tone="warn" />
        <StatCard label="Total overdue" value={totalOverdue} tone="gave" />
        <StatCard
          label="Can WhatsApp"
          value={String(overdue.filter((customer) => customer.phone).length)}
          tone="got"
        />
      </div>
      <OverdueActions customers={overdue} config={config} />

      {overdue.length === 0 ? (
        <EmptyState title="No overdue balances" body="Everyone is below the reminder threshold." />
      ) : (
        <div className="space-y-4">
          {Array.from(grouped.entries()).map(([society, rows]) => (
            <section key={society} className="rounded-lg border border-[#E2E4E9] bg-white">
              <div className="flex items-center justify-between border-b border-[#E2E4E9] px-4 py-3">
                <h2 className="font-semibold text-[#1A1C1C]">{society}</h2>
                <span className="text-sm font-semibold text-[#C0392B]">
                  {formatRupees(rows.reduce((sum, customer) => sum + customer.balance, 0))}
                </span>
              </div>
              <div className="divide-y divide-[#E2E4E9]">
                {rows.map((customer) => (
                  <div key={customer.id} className="grid gap-2 px-4 py-3 sm:grid-cols-[1fr_auto] sm:items-center">
                    <div>
                      <p className="font-medium text-[#1A1C1C]">
                        {customer.flat_number} · {customer.name}
                      </p>
                      <p className="text-sm text-[#5D5F5F]">{customer.phone || "No phone"}</p>
                    </div>
                    <p className="text-right font-semibold tabular-nums text-[#C0392B]">
                      {formatRupees(customer.balance)}
                    </p>
                  </div>
                ))}
              </div>
            </section>
          ))}
        </div>
      )}
    </div>
  );
}
