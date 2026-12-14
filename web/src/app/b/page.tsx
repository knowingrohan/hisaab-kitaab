import { createClient } from "@supabase/supabase-js";
import { notFound } from "next/navigation";

// SMS links are `<BILL_PAGE_BASE>?<token>`: DLT templates only allow the variable part after '?'.
export const dynamic = "force-dynamic";
export const metadata = {
  referrer: "no-referrer",
  robots: { index: false, follow: false },
} as const;

const TOKEN = /^[0-9a-f]{48}$/;

interface BillRow {
  date: string;
  note: string | null;
  gave: number;
  got: number;
  running: number;
}

interface Bill {
  business: string;
  society: string | null;
  flat: string;
  name: string;
  amount: number;
  rows: BillRow[];
  pdf_url: string | null;
  pay_url: string | null;
}

const rupees = (n: number) => `₹${n.toLocaleString("en-IN")}`;
const day = (iso: string) =>
  new Date(`${iso}T00:00:00Z`).toLocaleDateString("en-IN", { day: "numeric", month: "short", timeZone: "UTC" });

async function loadBill(token: string): Promise<Bill | null | "error"> {
  const db = createClient(process.env.NEXT_PUBLIC_SUPABASE_URL!, process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!, {
    auth: { persistSession: false },
  });
  const { data, error } = await db.rpc("get_bill_by_token", { p_token: token });
  if (error) {
    console.error("get_bill_by_token failed", error.code);
    return "error";
  }
  return data as Bill | null;
}

export default async function BillPage({
  searchParams,
}: {
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
}) {
  const token = Object.keys(await searchParams).find((k) => TOKEN.test(k));
  if (!token) notFound();
  const bill = await loadBill(token);
  if (bill === "error") {
    return <Message text="We could not load this bill right now. Please try again in a few minutes." />;
  }
  if (!bill) notFound();

  return (
    <main className="mx-auto w-full max-w-xl p-4 sm:p-6">
      <h1 className="text-2xl font-bold text-green-deep">{bill.business}</h1>
      <p className="mt-1 text-gray-700">
        {bill.name} · {bill.flat}
        {bill.society ? `, ${bill.society}` : ""}
      </p>

      <section className="mt-5 rounded-xl bg-white p-5 shadow-sm">
        <p className="text-sm text-gray-600">{bill.pay_url ? "Amount due" : "Original bill amount"}</p>
        <p className="text-4xl font-extrabold">{rupees(bill.amount)}</p>
        {bill.pay_url ? (
          <a
            href={bill.pay_url}
            referrerPolicy="no-referrer"
            className="mt-4 block rounded-lg bg-green-mid py-3 text-center text-lg font-bold text-white"
          >
            Pay {rupees(bill.amount)}
          </a>
        ) : (
          <p className="mt-4 rounded-lg bg-orange-pale p-3 text-orange-warm">
            This bill is paid or replaced. Contact {bill.business}.
          </p>
        )}
        {bill.pdf_url && (
          <a href={bill.pdf_url} referrerPolicy="no-referrer" className="mt-3 block text-center font-semibold text-green-mid underline">
            Download PDF
          </a>
        )}
      </section>

      <table className="mt-5 w-full overflow-hidden rounded-xl bg-white text-sm shadow-sm">
        <thead className="bg-green-pale text-left">
          <tr>
            <th className="p-2">Date</th>
            <th className="p-2">Note</th>
            <th className="p-2 text-right">Gave</th>
            <th className="p-2 text-right">Got</th>
            <th className="p-2 text-right">Balance</th>
          </tr>
        </thead>
        <tbody>
          {bill.rows.map((r, i) => (
            <tr key={i} className="border-t border-gray-100">
              <td className="p-2 whitespace-nowrap">{day(r.date)}</td>
              <td className="p-2">{r.note}</td>
              <td className="p-2 text-right">{r.gave ? rupees(r.gave) : ""}</td>
              <td className="p-2 text-right text-green-mid">{r.got ? rupees(r.got) : ""}</td>
              <td className="p-2 text-right">{rupees(r.running)}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </main>
  );
}

function Message({ text }: { text: string }) {
  return (
    <main className="mx-auto w-full max-w-xl p-6">
      <p className="rounded-xl bg-white p-5 text-gray-700 shadow-sm">{text}</p>
    </main>
  );
}
