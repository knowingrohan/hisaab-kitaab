"use client";

import { useRef, useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { Spinner } from "../../_components/Spinner";
import { todayIsoDate } from "../../_lib/format";

export function CustomerLedgerActions({ customerId }: { customerId: string }) {
  const router = useRouter();
  const supabase = createClient();
  const [refreshing, startTransition] = useTransition();
  const [error, setError] = useState<string | null>(null);

  const writing = useRef(false);
  const [saving, setSaving] = useState(false);
  const isPending = saving || refreshing;

  async function save(event: React.FormEvent<HTMLFormElement>, kind: "entry" | "payment") {
    event.preventDefault();
    if (writing.current || refreshing) return;
    const form = event.currentTarget;
    const formData = new FormData(form);
    const amount = Number(formData.get("amount"));
    if (!Number.isInteger(amount) || amount <= 0 || amount > 2147483647) {
      setError("Enter a positive amount in whole rupees.");
      return;
    }
    writing.current = true;
    setSaving(true);
    setError(null);
    try {
      const { data: { user } } = await supabase.auth.getUser();
      if (!user) {
        setError("Sign in again to record this transaction.");
        return;
      }
      const common = { customer_id: customerId, created_by: user.id };
      const date = String(formData.get("date") || todayIsoDate());
      const { error } = kind === "entry"
        ? await supabase.from("entries").insert({
            ...common,
            total_amount: amount,
            description: String(formData.get("description") ?? "").trim() || null,
            entry_date: date,
          })
        : await supabase.from("payments").insert({
            ...common,
            amount,
            mode: formData.get("mode"),
            notes: String(formData.get("notes") ?? "").trim() || null,
            payment_date: date,
          });
      if (error) throw error;
      form.reset();
      startTransition(() => router.refresh());
    } catch {
      setError("Could not confirm the transaction. Check the ledger before trying again.");
    } finally {
      writing.current = false;
      setSaving(false);
    }
  }

  return (
    <div className="space-y-4">
      {error && (
        <div className="rounded-lg bg-[#FDECEA] px-4 py-2 text-sm text-[#C0392B]">
          {error}
        </div>
      )}
      <div className="grid grid-cols-1 gap-4 lg:grid-cols-2">
        <form onSubmit={(event) => save(event, "entry")} className="rounded-lg border border-[#E2E4E9] bg-white p-4">
          <h2 className="font-semibold text-[#1A1C1C]">You Gave</h2>
          <div className="mt-3 grid gap-3 sm:grid-cols-2">
            <Field label="Amount">
              <input name="amount" type="number" min="1" required className={inputClass} />
            </Field>
            <Field label="Date">
              <input name="date" type="date" defaultValue={todayIsoDate()} className={inputClass} />
            </Field>
          </div>
          <Field label="Description" className="mt-3">
            <input name="description" placeholder="What is this for?" className={inputClass} />
          </Field>
          <button
            disabled={isPending}
            className="mt-4 flex min-h-11 items-center gap-2 rounded-lg bg-[#C0392B] px-4 text-sm font-semibold text-white disabled:opacity-50"
          >
            {isPending && <Spinner />}
            {isPending ? "Saving…" : "Add entry"}
          </button>
        </form>

        <form onSubmit={(event) => save(event, "payment")} className="rounded-lg border border-[#E2E4E9] bg-white p-4">
          <h2 className="font-semibold text-[#1A1C1C]">You Got</h2>
          <div className="mt-3 grid gap-3 sm:grid-cols-3">
            <Field label="Amount">
              <input name="amount" type="number" min="1" required className={inputClass} />
            </Field>
            <Field label="Mode">
              <select name="mode" defaultValue="cash" className={inputClass}>
                <option value="cash">Cash</option>
                <option value="online">Online</option>
              </select>
            </Field>
            <Field label="Date">
              <input name="date" type="date" defaultValue={todayIsoDate()} className={inputClass} />
            </Field>
          </div>
          <Field label="Notes" className="mt-3">
            <input name="notes" placeholder="Reference or note" className={inputClass} />
          </Field>
          <button
            disabled={isPending}
            className="mt-4 flex min-h-11 items-center gap-2 rounded-lg bg-[#16A34A] px-4 text-sm font-semibold text-white disabled:opacity-50"
          >
            {isPending && <Spinner />}
            {isPending ? "Saving…" : "Add payment"}
          </button>
        </form>
      </div>
    </div>
  );
}

const inputClass =
  "min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15";

function Field({
  label,
  children,
  className = "",
}: {
  label: string;
  children: React.ReactNode;
  className?: string;
}) {
  return (
    <label className={`block ${className}`}>
      <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">{label}</span>
      {children}
    </label>
  );
}
