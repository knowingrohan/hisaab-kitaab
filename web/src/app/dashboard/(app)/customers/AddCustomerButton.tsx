"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { Modal } from "../_components/Modal";
import { Spinner } from "../_components/Spinner";
import type { Society } from "../_lib/types";

const inputClass =
  "min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15";

export function AddCustomerButton({ societies }: { societies: Society[] }) {
  const router = useRouter();
  const supabase = createClient();
  const [open, setOpen] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [isPending, startTransition] = useTransition();

  async function addCustomer(formData: FormData) {
    setError(null);
    const { error } = await supabase.from("customers").insert({
      name: String(formData.get("name") ?? "").trim(),
      flat_number: String(formData.get("flat_number") ?? "").trim(),
      society_id: String(formData.get("society_id") ?? ""),
      phone: String(formData.get("phone") ?? "").trim() || null,
      email: String(formData.get("email") ?? "").trim() || null,
    });

    if (error) {
      setError(error.message);
      return;
    }
    setOpen(false);
    startTransition(() => router.refresh());
  }

  return (
    <>
      <button
        onClick={() => setOpen(true)}
        className="inline-flex min-h-11 items-center justify-center rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white hover:bg-[#002560]"
      >
        + Add customer
      </button>
      <Modal open={open} onClose={() => setOpen(false)} title="Add customer">
        {error && (
          <div className="mb-3 rounded-lg bg-[#FDECEA] px-4 py-2 text-sm text-[#C0392B]">
            {error}
          </div>
        )}
        <form action={addCustomer} className="grid gap-3 sm:grid-cols-2">
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Name</span>
            <input name="name" required className={inputClass} />
          </label>
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Flat number</span>
            <input name="flat_number" required className={inputClass} />
          </label>
          <label className="block sm:col-span-2">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Society</span>
            <select name="society_id" required className={inputClass}>
              <option value="">Select society</option>
              {societies.map((society) => (
                <option key={society.id} value={society.id}>
                  {society.name}
                </option>
              ))}
            </select>
          </label>
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Phone</span>
            <input name="phone" className={inputClass} />
          </label>
          <label className="block">
            <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Email</span>
            <input name="email" type="email" className={inputClass} />
          </label>
          <button
            disabled={isPending}
            className="mt-1 flex min-h-11 items-center justify-center gap-2 rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white disabled:opacity-60 sm:col-span-2"
          >
            {isPending && <Spinner />}
            {isPending ? "Adding…" : "Add customer"}
          </button>
        </form>
      </Modal>
    </>
  );
}
