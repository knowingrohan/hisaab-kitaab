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
  const { data } = await supabase
    .from("app_config")
    .select(
      "id, owner_email, owner_name, business_name, upi_id, phone, threshold_amount, language"
    )
    .eq("id", 1)
    .maybeSingle();

  return data as AppConfig | null;
}

export async function getSocieties(supabase: SupabaseClient) {
  const { data } = await supabase
    .from("societies")
    .select("id, name, sort_order")
    .order("sort_order", { ascending: true })
    .order("name", { ascending: true });

  return (data ?? []) as Society[];
}

export async function getCustomersWithBalances(supabase: SupabaseClient) {
  const [{ data: customers }, { data: entries }, { data: payments }] =
    await Promise.all([
      supabase
        .from("customers")
        .select("*, societies(id, name)")
        .eq("is_active", true)
        .order("name"),
      supabase.from("entries").select("customer_id, total_amount"),
      supabase.from("payments").select("customer_id, amount"),
    ]);

  const givenByCustomer = new Map<string, number>();
  for (const entry of entries ?? []) {
    givenByCustomer.set(
      entry.customer_id,
      (givenByCustomer.get(entry.customer_id) ?? 0) + entry.total_amount
    );
  }

  const paidByCustomer = new Map<string, number>();
  for (const payment of payments ?? []) {
    paidByCustomer.set(
      payment.customer_id,
      (paidByCustomer.get(payment.customer_id) ?? 0) + payment.amount
    );
  }

  return ((customers ?? []) as Customer[])
    .map((customer) => {
      const totalGiven = givenByCustomer.get(customer.id) ?? 0;
      const totalPaid = paidByCustomer.get(customer.id) ?? 0;
      return {
        ...customer,
        totalGiven,
        totalPaid,
        balance: totalGiven - totalPaid,
      };
    })
    .sort((a, b) => b.balance - a.balance) as CustomerBalance[];
}

export async function getCustomerDetail(
  supabase: SupabaseClient,
  customerId: string
) {
  const [{ data: customer }, { data: entries }, { data: payments }] =
    await Promise.all([
      supabase
        .from("customers")
        .select("*, societies(id, name)")
        .eq("id", customerId)
        .maybeSingle(),
      supabase
        .from("entries")
        .select("id, customer_id, total_amount, description, entry_date, created_at")
        .eq("customer_id", customerId)
        .order("entry_date", { ascending: false }),
      supabase
        .from("payments")
        .select("id, customer_id, amount, mode, notes, payment_date, created_at")
        .eq("customer_id", customerId)
        .order("payment_date", { ascending: false }),
    ]);

  const typedEntries = (entries ?? []) as Entry[];
  const typedPayments = (payments ?? []) as Payment[];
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
