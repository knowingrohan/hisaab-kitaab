import { createClient } from "@/lib/supabase/server";
import { StatCard } from "../_components/StatCard";
import { getCustomersWithBalances, getSocieties } from "../_lib/data";
import { AddCustomerButton } from "./AddCustomerButton";
import { CustomerTable } from "./CustomerTable";

export default async function CustomersPage() {
  const supabase = await createClient();
  const [customers, societies] = await Promise.all([
    getCustomersWithBalances(supabase),
    getSocieties(supabase),
  ]);

  const outstanding = customers.reduce((sum, customer) => sum + customer.balance, 0);
  const settledCount = customers.filter((customer) => customer.balance <= 0).length;

  return (
    <div className="space-y-5">
      <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
        <div>
          <h1 className="text-xl font-semibold text-[#1A1C1C]">Customers</h1>
          <p className="mt-1 text-sm text-[#5D5F5F]">
            Search, filter, and open customer ledgers from one desktop table.
          </p>
        </div>
        <AddCustomerButton societies={societies} />
      </div>
      <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
        <StatCard label="Active customers" value={String(customers.length)} />
        <StatCard label="Outstanding" value={outstanding} tone="gave" />
        <StatCard label="Settled customers" value={String(settledCount)} tone="got" />
      </div>
      <CustomerTable customers={customers} societies={societies} />
    </div>
  );
}
