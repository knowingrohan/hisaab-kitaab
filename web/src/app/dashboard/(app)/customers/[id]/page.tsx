import Link from "next/link";
import { notFound } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { StatCard } from "../../_components/StatCard";
import { getCustomerDetail, getSocieties } from "../../_lib/data";
import { CustomerLedgerActions } from "./CustomerLedgerActions";
import { CustomerSettingsPanel } from "./CustomerSettingsPanel";
import { TransactionTable } from "./TransactionTable";

export default async function CustomerDetailPage({
  params,
}: {
  params: Promise<{ id: string }>;
}) {
  const { id } = await params;
  const supabase = await createClient();
  const [{ customer, totalGiven, totalPaid, balance, transactions }, societies] =
    await Promise.all([getCustomerDetail(supabase, id), getSocieties(supabase)]);

  if (!customer) notFound();

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 lg:flex-row lg:items-start lg:justify-between">
        <div>
          <Link href="/dashboard/customers" className="text-sm text-[#003886]">
            Back to customers
          </Link>
          <h1 className="mt-2 text-xl font-semibold text-[#1A1C1C]">
            {customer.flat_number} · {customer.name}
            {!customer.is_active && (
              <span className="ml-2 rounded-full bg-[#F0F2F5] px-3 py-1 align-middle text-xs font-semibold text-[#9CA3AF]">
                Deactivated
              </span>
            )}
          </h1>
          <p className="mt-1 text-sm text-[#5D5F5F]">
            {customer.societies?.name ?? "No society"} · {customer.phone || "No phone"}
          </p>
        </div>
        <Link
          href={`/dashboard/customers/${customer.id}/report`}
          className="inline-flex min-h-11 items-center justify-center rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white hover:bg-[#002560]"
        >
          Report
        </Link>
      </div>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <StatCard label="Balance" value={balance} tone={balance > 0 ? "gave" : "got"} />
        <StatCard label="You Gave" value={totalGiven} tone="gave" />
        <StatCard label="You Got" value={totalPaid} tone="got" />
      </div>

      <CustomerSettingsPanel customer={customer} societies={societies} />

      <CustomerLedgerActions customerId={customer.id} />

      <TransactionTable transactions={transactions} />
    </div>
  );
}
