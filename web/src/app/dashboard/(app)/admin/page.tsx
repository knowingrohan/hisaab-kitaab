import { canAccessAdmin } from "@/lib/dashboard-auth";
import { redirect } from "next/navigation";
import { createClient } from "@/lib/supabase/server";
import { StatCard } from "../_components/StatCard";
import { getAppConfig, getCustomersWithBalances } from "../_lib/data";
import { formatRupees } from "../_lib/format";

export default async function AdminPage() {
  const supabase = await createClient();
  const { data: role } = await supabase.rpc("get_my_role");
  if (!canAccessAdmin(role)) redirect("/dashboard");

  const [config, customers, { data: staff }, { data: admins }] =
    await Promise.all([
      getAppConfig(supabase),
      getCustomersWithBalances(supabase),
      supabase.from("staff").select("id"),
      supabase.from("admins").select("phone, is_developer"),
    ]);

  const outstanding = customers.reduce((sum, customer) => sum + customer.balance, 0);
  const collected = customers.reduce((sum, customer) => sum + customer.totalPaid, 0);

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-xl font-semibold text-[#1A1C1C]">Developer</h1>
        <p className="mt-1 text-sm text-[#5D5F5F]">
          Cross-panel operational snapshot for the current Supabase project.
        </p>
      </div>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-4">
        <StatCard label="Business" value={config?.business_name || "Not set"} />
        <StatCard label="Customers" value={String(customers.length)} />
        <StatCard label="Outstanding" value={outstanding} tone="gave" />
        <StatCard label="Collected" value={collected} tone="got" />
      </div>

      <div className="grid gap-4 lg:grid-cols-2">
        <section className="rounded-lg border border-[#E2E4E9] bg-white">
          <div className="border-b border-[#E2E4E9] px-4 py-3">
            <h2 className="font-semibold text-[#1A1C1C]">Top balances</h2>
          </div>
          <div className="divide-y divide-[#E2E4E9]">
            {customers.slice(0, 8).map((customer) => (
              <div key={customer.id} className="flex items-center justify-between px-4 py-3 text-sm">
                <span className="text-[#1A1C1C]">
                  {customer.flat_number} · {customer.name}
                </span>
                <span className="font-semibold text-[#C0392B]">
                  {formatRupees(customer.balance)}
                </span>
              </div>
            ))}
          </div>
        </section>

        <section className="rounded-lg border border-[#E2E4E9] bg-white">
          <div className="border-b border-[#E2E4E9] px-4 py-3">
            <h2 className="font-semibold text-[#1A1C1C]">Access</h2>
          </div>
          <div className="divide-y divide-[#E2E4E9]">
            {(admins ?? []).map((owner) => (
              <div key={owner.phone} className="flex items-center justify-between px-4 py-3 text-sm">
                <span className="text-[#1A1C1C]">{owner.phone}</span>
                <span className="rounded-full bg-[#F0F2F5] px-3 py-1 text-xs font-semibold text-[#5D5F5F]">
                  {owner.is_developer ? "Developer" : "Admin"}
                </span>
              </div>
            ))}
            <div className="px-4 py-3 text-sm text-[#5D5F5F]">
              Staff accounts: {(staff ?? []).length}
            </div>
          </div>
        </section>
      </div>
    </div>
  );
}
