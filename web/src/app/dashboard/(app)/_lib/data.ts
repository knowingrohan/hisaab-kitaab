import type { SupabaseClient } from "@supabase/supabase-js";
import type {
  AppConfig,
  Customer,
  CustomerBalance,
  Entry,
  Payment,
  Society,
  TransactionRow,
} from "./types";

export async function getAppConfig(supabase: SupabaseClient) {
  const { data, error } = await supabase
    .from("app_config")
    .select(
      "id, owner_email, owner_name, business_name, upi_id, phone, threshold_amount, language"
    )
    .eq("id", 1)
    .maybeSingle();

  if (error) throw error;
  return data as AppConfig | null;
}

// A PostgREST page may contain fewer rows than requested even when more exist.
// Use a fresh ordered query per page and reject partial or shifting result sets.
export async function allRows<T>(
  page: (from: number, to: number) => PromiseLike<{
    data: T[] | null;
    error: unknown;
    count: number | null;
  }>
): Promise<T[]> {
  const rows: T[] = [];
  let total: number | undefined;
  do {
    const { data, error, count } = await page(rows.length, rows.length + 999);
    if (error) throw error;
    if (!data || count === null || (total !== undefined && total !== count)
        || (!data.length && rows.length < count)) {
      throw new Error("Incomplete ledger data. Please refresh.");
    }
    total = count;
    rows.push(...data);
  } while (rows.length < total);
  return rows;
}

export function getSocieties(supabase: SupabaseClient) {
  return allRows<Society>((from, to) => supabase
    .from("societies")
    .select("id, name, sort_order", { count: "exact" })
    .order("sort_order")
    .order("name")
    .order("id")
    .range(from, to));
}

export async function getCustomersWithBalances(supabase: SupabaseClient) {
  const [customers, balances] = await Promise.all([
    allRows<Customer>((from, to) => supabase
      .from("customers")
      .select("id, name, flat_number, society_id, phone, email, is_active, created_at", { count: "exact" })
      .eq("is_active", true)
      .order("name")
      .order("id")
      .range(from, to)),
    allRows((from, to) => supabase
      .from("customer_balances")
      .select("customer_id, society_name, total_gave, total_got, balance", { count: "exact" })
      .order("customer_id")
      .range(from, to)),
  ]);

  const totals = new Map(balances.map((row) => [row.customer_id, row]));
  return customers
    .map((customer): CustomerBalance => {
      const row = totals.get(customer.id);
      if (!row) throw new Error("Customer balance unavailable. Please refresh.");
      return {
        ...customer,
        societies: { id: customer.society_id, name: row.society_name },
        totalGiven: row.total_gave,
        totalPaid: row.total_got,
        balance: row.balance,
      };
    })
    .sort((a, b) => b.balance - a.balance);
}

export async function getCustomerDetail(
  supabase: SupabaseClient,
  customerId: string
) {
  const [{ data: customer, error }, typedEntries, typedPayments] = await Promise.all([
    supabase
      .from("customers")
      .select("*, societies(id, name)")
      .eq("id", customerId)
      .maybeSingle(),
    allRows<Entry>((from, to) => supabase
      .from("entries")
      .select("id, customer_id, total_amount, description, entry_date, created_at", { count: "exact" })
      .eq("customer_id", customerId)
      .order("id")
      .range(from, to)),
    allRows<Payment>((from, to) => supabase
      .from("payments")
      .select("id, customer_id, amount, mode, notes, payment_date, created_at", { count: "exact" })
      .eq("customer_id", customerId)
      .order("id")
      .range(from, to)),
  ]);
  if (error) throw error;
  const totalGiven = typedEntries.reduce((sum, entry) => sum + entry.total_amount, 0);
  const totalPaid = typedPayments.reduce((sum, payment) => sum + payment.amount, 0);

  const transactions: TransactionRow[] = [
    ...typedEntries.map((entry) => ({
      id: entry.id,
      type: "entry" as const,
      date: entry.entry_date,
      amount: entry.total_amount,
      description: entry.description,
      created_at: entry.created_at,
    })),
    ...typedPayments.map((payment) => ({
      id: payment.id,
      type: "payment" as const,
      date: payment.payment_date,
      amount: payment.amount,
      mode: payment.mode,
      notes: payment.notes,
      created_at: payment.created_at,
    })),
  ].sort((a, b) => {
    const dateCompare = b.date.localeCompare(a.date);
    return dateCompare === 0 ? b.created_at.localeCompare(a.created_at) : dateCompare;
  });

  return {
    customer: customer as Customer | null,
    totalGiven,
    totalPaid,
    balance: totalGiven - totalPaid,
    transactions,
  };
}
