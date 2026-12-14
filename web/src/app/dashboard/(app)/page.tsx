import { createClient } from "@/lib/supabase/server";
import Link from "next/link";
import { StatCard } from "./_components/StatCard";
import { getAppConfig, getCustomersWithBalances } from "./_lib/data";
import { formatDate, formatRupees } from "./_lib/format";

export default async function DashboardPage() {
  const supabase = await createClient();

  const [config, customers, { data: recentEntries }, { data: recentPayments }] =
    await Promise.all([
      getAppConfig(supabase),
      getCustomersWithBalances(supabase),
      supabase
        .from("entries")
        .select("id, total_amount, description, entry_date, created_at, customers(name, flat_number)")
        .order("created_at", { ascending: false })
        .limit(5).throwOnError(),
      supabase
        .from("payments")
        .select("id, amount, mode, payment_date, created_at, customers(name, flat_number)")
        .order("created_at", { ascending: false })
        .limit(5).throwOnError(),
    ]);

  const cutoff = new Date(Date.now() - 10 * 60_000).toISOString();
  const { data: alerts, count } = await supabase.from("bills")
    .select("reference, amount, link_status, customers(name, flat_number)", { count: "exact" })
    .or(`link_status.eq.cancel_failed,link_pending_since.lt.${cutoff}`)
    .order("updated_at", { ascending: false }).limit(20).throwOnError();

  const totalGiven = customers.reduce((sum, customer) => sum + customer.totalGiven, 0);
  const totalPaid = customers.reduce((sum, customer) => sum + customer.totalPaid, 0);
  const totalOutstanding = totalGiven - totalPaid;
  const threshold = config?.threshold_amount ?? 200;
  const overdue = customers.filter((customer) => customer.balance >= threshold);
  const customerLabel = (
    value: { name: string; flat_number: string } | { name: string; flat_number: string }[] | null
  ) => (Array.isArray(value) ? value[0] : value);
  const activity = [
    ...(recentEntries ?? []).map((entry) => ({
      id: `entry-${entry.id}`,
      date: entry.entry_date,
      created_at: entry.created_at,
      amount: entry.total_amount,
      tone: "gave" as const,
      label: "Entry",
      customer: customerLabel(entry.customers),
      detail: entry.description || "Pickup entry",
    })),
    ...(recentPayments ?? []).map((payment) => ({
      id: `payment-${payment.id}`,
      date: payment.payment_date,
      created_at: payment.created_at,
      amount: payment.amount,
      tone: "got" as const,
      label: "Payment",
      customer: customerLabel(payment.customers),
      detail: payment.mode,
    })),
  ]
    .sort((a, b) => b.created_at.localeCompare(a.created_at))
    .slice(0, 8);

  return (
    <div className="space-y-5">
      {!!alerts.length && (
        <section role="alert" className="rounded-xl border border-amber-400 bg-amber-50 p-4">
          <h2 className="font-semibold">Check payment links in Zoho ({count})</h2>
          <p>Confirm the payment or cancellation by reference before sending another bill.</p>
          <ul className="mt-2">
            {alerts.map((bill) => (
              <li key={bill.reference}>
                {customerLabel(bill.customers)?.name} · {formatRupees(bill.amount)} · {bill.reference} ·{" "}
                {bill.link_status === "cancel_failed" ? "Cancellation failed" : "Creation unconfirmed"}
              </li>
            ))}
          </ul>
          {alerts.length < (count ?? 0) && <p>Showing the 20 most recent issues.</p>}
        </section>
      )}
      <div className="flex flex-col gap-3 lg:flex-row lg:items-end lg:justify-between">
        <div>
          <h1 className="text-xl font-semibold text-[#1A1C1C]">
            {config?.business_name || "Santhe Ledger"} dashboard
          </h1>
          <p className="mt-1 text-sm text-[#5D5F5F]">
            Owner web panel for balances, customers, staff, and reminders.
          </p>
        </div>
        <Link
          href="/dashboard/customers"
          className="inline-flex min-h-11 items-center justify-center rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white hover:bg-[#002560]"
        >
          Open customers
        </Link>
      </div>

      <div className="grid grid-cols-1 gap-4 sm:grid-cols-4">
        <StatCard label="Total outstanding" value={totalOutstanding} tone="gave" />
        <StatCard label="Total collected" value={totalPaid} tone="got" />
        <StatCard label="Active customers" value={String(customers.length)} />
        <StatCard label="Overdue" value={String(overdue.length)} tone="warn" />
      </div>

      <div className="grid gap-4 lg:grid-cols-[1fr_1fr]">
        <section className="rounded-lg border border-[#E2E4E9] bg-white">
          <div className="flex items-center justify-between border-b border-[#E2E4E9] px-4 py-3">
            <h2 className="font-semibold text-[#1A1C1C]">Overdue summary</h2>
            <Link href="/dashboard/overdue" className="text-sm font-medium text-[#003886]">
              View all
            </Link>
          </div>
          <div className="divide-y divide-[#E2E4E9]">
            {overdue.slice(0, 6).map((customer) => (
              <div key={customer.id} className="flex items-center justify-between px-4 py-3 text-sm">
                <div>
                  <p className="font-medium text-[#1A1C1C]">
                    {customer.flat_number} · {customer.name}
                  </p>
                  <p className="text-[#5D5F5F]">{customer.societies?.name ?? "Unassigned"}</p>
                </div>
                <p className="font-semibold text-[#C0392B]">
                  {formatRupees(customer.balance)}
                </p>
              </div>
            ))}
            {overdue.length === 0 && (
              <p className="px-4 py-6 text-center text-sm text-[#9CA3AF]">
                No customers over the reminder threshold.
              </p>
            )}
          </div>
        </section>

        <section className="rounded-lg border border-[#E2E4E9] bg-white">
          <div className="border-b border-[#E2E4E9] px-4 py-3">
            <h2 className="font-semibold text-[#1A1C1C]">Recent activity</h2>
          </div>
          <div className="divide-y divide-[#E2E4E9]">
            {activity.map((item) => (
              <div key={item.id} className="flex items-center justify-between gap-4 px-4 py-3 text-sm">
                <div>
                  <p className="font-medium text-[#1A1C1C]">
                    {item.customer?.flat_number} · {item.customer?.name}
                  </p>
                  <p className="text-[#5D5F5F]">
                    {item.label} · {formatDate(item.date)} · {item.detail}
                  </p>
                </div>
                <p
                  className={`font-semibold tabular-nums ${
                    item.tone === "got" ? "text-[#16A34A]" : "text-[#C0392B]"
                  }`}
                >
                  {formatRupees(item.amount)}
                </p>
              </div>
            ))}
            {activity.length === 0 && (
              <p className="px-4 py-6 text-center text-sm text-[#9CA3AF]">
                No activity yet.
              </p>
            )}
          </div>
        </section>
      </div>
    </div>
  );
}
