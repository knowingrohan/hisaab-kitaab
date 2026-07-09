"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { EmptyState } from "../../_components/EmptyState";
import { Modal } from "../../_components/Modal";
import { Spinner } from "../../_components/Spinner";
import { formatDate, formatRupees } from "../../_lib/format";
import type { TransactionRow } from "../../_lib/types";

const inputClass =
  "min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15";

export function TransactionTable({ transactions }: { transactions: TransactionRow[] }) {
  const router = useRouter();
  const supabase = createClient();
  const [editing, setEditing] = useState<TransactionRow | null>(null);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [isPending, startTransition] = useTransition();

  async function saveEdit(formData: FormData) {
    if (!editing) return;
    setError(null);
    const table = editing.type === "entry" ? "entries" : "payments";
    const payload =
      editing.type === "entry"
        ? {
            total_amount: Number(formData.get("amount")),
            description: String(formData.get("description") ?? "").trim() || null,
            entry_date: String(formData.get("date")),
          }
        : {
            amount: Number(formData.get("amount")),
            mode: formData.get("mode"),
            notes: String(formData.get("notes") ?? "").trim() || null,
            payment_date: String(formData.get("date")),
          };

    const { error } = await supabase.from(table).update(payload).eq("id", editing.id);
    if (error) {
      setError(error.message);
      return;
    }
    setEditing(null);
    startTransition(() => router.refresh());
  }

  async function deleteTransaction(row: TransactionRow) {
    setError(null);
    setDeletingId(row.id);
    const table = row.type === "entry" ? "entries" : "payments";
    const { error } = await supabase.from(table).delete().eq("id", row.id);
    setDeletingId(null);
    if (error) {
      setError(error.message);
      return;
    }
    startTransition(() => router.refresh());
  }

  return (
    <div className="space-y-3">
      {error && (
        <div className="rounded-lg bg-[#FDECEA] px-4 py-2 text-sm text-[#C0392B]">{error}</div>
      )}
      <div className="overflow-x-auto rounded-lg border border-[#E2E4E9] bg-white">
        <table className="w-full min-w-[860px] text-sm">
          <thead>
            <tr className="border-b border-[#E2E4E9] text-left text-[#5D5F5F]">
              <th className="px-4 py-3 font-medium">Date</th>
              <th className="px-4 py-3 font-medium">Type</th>
              <th className="px-4 py-3 font-medium">Details</th>
              <th className="px-4 py-3 text-right font-medium">You Gave</th>
              <th className="px-4 py-3 text-right font-medium">You Got</th>
              <th className="px-4 py-3 font-medium">Action</th>
            </tr>
          </thead>
          <tbody>
            {transactions.map((transaction) => (
              <tr key={transaction.id} className="border-b border-[#E2E4E9] last:border-0">
                <td className="px-4 py-3 text-[#5D5F5F]">{formatDate(transaction.date)}</td>
                <td className="px-4 py-3">
                  <span
                    className={`rounded-full px-3 py-1 text-xs font-semibold ${
                      transaction.type === "entry"
                        ? "bg-[#FDECEA] text-[#C0392B]"
                        : "bg-[#ECFDF5] text-[#16A34A]"
                    }`}
                  >
                    {transaction.type === "entry" ? "Entry" : "Payment"}
                  </span>
                </td>
                <td className="px-4 py-3 text-[#5D5F5F]">
                  {transaction.type === "entry"
                    ? transaction.description || "Pickup entry"
                    : transaction.notes || transaction.mode}
                </td>
                <td className="px-4 py-3 text-right tabular-nums text-[#C0392B]">
                  {transaction.type === "entry" ? formatRupees(transaction.amount) : "-"}
                </td>
                <td className="px-4 py-3 text-right tabular-nums text-[#16A34A]">
                  {transaction.type === "payment" ? formatRupees(transaction.amount) : "-"}
                </td>
                <td className="px-4 py-3">
                  <div className="flex gap-2">
                    <button
                      onClick={() => setEditing(transaction)}
                      className="rounded-lg border border-[#E2E4E9] px-2.5 py-1.5 text-xs font-medium text-[#1A1C1C] hover:bg-[#F0F2F5]"
                    >
                      Edit
                    </button>
                    <button
                      onClick={() => deleteTransaction(transaction)}
                      disabled={deletingId === transaction.id}
                      className="flex items-center gap-1 rounded-lg border border-[#FDECEA] px-2.5 py-1.5 text-xs font-medium text-[#C0392B] hover:bg-[#FDECEA] disabled:opacity-60"
                    >
                      {deletingId === transaction.id && <Spinner className="h-3 w-3" />}
                      {deletingId === transaction.id ? "Removing…" : "Void"}
                    </button>
                  </div>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {transactions.length === 0 && (
          <div className="p-4">
            <EmptyState title="No transactions yet" body="Add the first entry or payment above." />
          </div>
        )}
      </div>

      <Modal
        open={editing !== null}
        onClose={() => setEditing(null)}
        title={editing?.type === "entry" ? "Edit entry" : "Edit payment"}
      >
        {editing && (
          <form action={saveEdit} className="grid gap-3 sm:grid-cols-2">
            <label className="block">
              <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Amount</span>
              <input
                name="amount"
                type="number"
                min="1"
                defaultValue={editing.amount}
                required
                className={inputClass}
              />
            </label>
            <label className="block">
              <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Date</span>
              <input name="date" type="date" defaultValue={editing.date} className={inputClass} />
            </label>
            {editing.type === "entry" ? (
              <label className="block sm:col-span-2">
                <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Description</span>
                <input
                  name="description"
                  defaultValue={editing.description ?? ""}
                  className={inputClass}
                />
              </label>
            ) : (
              <>
                <label className="block">
                  <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Mode</span>
                  <select name="mode" defaultValue={editing.mode} className={inputClass}>
                    <option value="cash">Cash</option>
                    <option value="online">Online</option>
                  </select>
                </label>
                <label className="block sm:col-span-2">
                  <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Notes</span>
                  <input name="notes" defaultValue={editing.notes ?? ""} className={inputClass} />
                </label>
              </>
            )}
            <button
              disabled={isPending}
              className="mt-1 flex min-h-11 items-center justify-center gap-2 rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white disabled:opacity-60 sm:col-span-2"
            >
              {isPending && <Spinner />}
              {isPending ? "Saving…" : "Save changes"}
            </button>
          </form>
        )}
      </Modal>
    </div>
  );
}
