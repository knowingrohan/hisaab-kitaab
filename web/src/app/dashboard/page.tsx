import { createClient } from "@/lib/supabase/server";

export default async function DashboardPage() {
  const supabase = await createClient();

  const [{ data: entries }, { data: payments }, { count: customerCount }] =
    await Promise.all([
      supabase.from("entries").select("total_amount"),
      supabase.from("payments").select("amount"),
      supabase
        .from("customers")
        .select("*", { count: "exact", head: true })
        .eq("is_active", true),
    ]);

  const totalGiven = (entries ?? []).reduce(
    (sum, e) => sum + e.total_amount,
    0
  );
  const totalPaid = (payments ?? []).reduce((sum, p) => sum + p.amount, 0);
  const totalOutstanding = totalGiven - totalPaid;

  return (
    <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
      <div className="bg-white rounded-xl border border-[#E2E4E9] p-5">
        <p className="text-sm text-[#5D5F5F]">Total Outstanding</p>
        <p className="text-2xl font-semibold text-[#C0392B] mt-1">
          ₹{totalOutstanding.toLocaleString("en-IN")}
        </p>
      </div>
      <div className="bg-white rounded-xl border border-[#E2E4E9] p-5">
        <p className="text-sm text-[#5D5F5F]">Total Collected</p>
        <p className="text-2xl font-semibold text-[#16A34A] mt-1">
          ₹{totalPaid.toLocaleString("en-IN")}
        </p>
      </div>
      <div className="bg-white rounded-xl border border-[#E2E4E9] p-5">
        <p className="text-sm text-[#5D5F5F]">Active Customers</p>
        <p className="text-2xl font-semibold text-[#1A1C1C] mt-1">
          {customerCount ?? 0}
        </p>
      </div>
    </div>
  );
}
