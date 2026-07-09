"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { Modal } from "../../_components/Modal";
import { Spinner } from "../../_components/Spinner";
import type { Customer, Society } from "../../_lib/types";

const inputClass =
  "min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15";

export function CustomerSettingsPanel({
  customer,
  societies,
}: {
  customer: Customer;
  societies: Society[];
}) {
  const router = useRouter();
  const supabase = createClient();
  const [open, setOpen] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [isPending, startTransition] = useTransition();

  async function saveCustomer(formData: FormData) {
    setError(null);
    const { error } = await supabase
      .from("customers")
      .update({
        name: String(formData.get("name") ?? "").trim(),
        flat_number: String(formData.get("flat_number") ?? "").trim(),
        society_id: String(formData.get("society_id") ?? ""),
        phone: String(formData.get("phone") ?? "").trim() || null,
        email: String(formData.get("email") ?? "").trim() || null,
      })
      .eq("id", customer.id);

    if (error) {
      setError(error.message);
      return;
    }
    setOpen(false);
    startTransition(() => router.refresh());
  }

  async function toggleActive() {
    setError(null);
    const { error } = await supabase
      .from("customers")
      .update({ is_active: !customer.is_active })
      .eq("id", customer.id);

    if (error) {
      setError(error.message);
      return;
    }
    startTransition(() => router.refresh());
  }

  return (
    <>
      <div className="flex flex-wrap items-center gap-2">
        <button
          onClick={() => setOpen(true)}
          className="min-h-11 rounded-lg border border-[#E2E4E9] bg-white px-4 text-sm font-semibold text-[#1A1C1C] hover:bg-[#F0F2F5]"
        >
          Edit customer
        </button>
        <button
          onClick={toggleActive}
          disabled={isPending}
          className={`flex min-h-11 items-center gap-2 rounded-lg px-4 text-sm font-semibold disabled:opacity-60 ${
            customer.is_active
              ? "bg-[#FDECEA] text-[#C0392B] hover:bg-[#fbd9d5]"
              : "bg-[#ECFDF5] text-[#16A34A] hover:bg-[#d8f7e8]"
          }`}
        >
          {isPending && <Spinner />}
          {customer.is_active ? "Deactivate customer" : "Reactivate customer"}
        </button>
      </div>
      {error && (
        <div className="mt-3 rounded-lg bg-[#FDECEA] px-4 py-2 text-sm text-[#C0392B]">
          {error}
        </div>
      )}
      <Modal open={open} onClose={() => setOpen(false)} title="Edit customer">
        <form action={saveCustomer} className="grid gap-3 sm:grid-cols-2">
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Name</span>
            <input name="name" defaultValue={customer.name} required className={inputClass} />
          </label>
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Flat number</span>
            <input
              name="flat_number"
              defaultValue={customer.flat_number}
              required
              className={inputClass}
            />
          </label>
          <label className="block sm:col-span-2">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Society</span>
            <select
              name="society_id"
              defaultValue={customer.society_id}
              required
              className={inputClass}
            >
              {societies.map((society) => (
                <option key={society.id} value={society.id}>
                  {society.name}
                </option>
              ))}
            </select>
          </label>
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Phone</span>
            <input name="phone" defaultValue={customer.phone ?? ""} className={inputClass} />
          </label>
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Email</span>
            <input
              name="email"
              type="email"
              defaultValue={customer.email ?? ""}
              className={inputClass}
            />
          </label>
          <button
            disabled={isPending}
            className="mt-1 flex min-h-11 items-center justify-center gap-2 rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white disabled:opacity-60 sm:col-span-2"
          >
            {isPending && <Spinner />}
            {isPending ? "Saving…" : "Save changes"}
          </button>
        </form>
      </Modal>
    </>
  );
}
