"use client";

import { useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { Spinner } from "../_components/Spinner";
import type { AppConfig, Society } from "../_lib/types";

export function SettingsManager({
  config,
  societies: initialSocieties,
}: {
  config: AppConfig | null;
  societies: Society[];
}) {
  const router = useRouter();
  const supabase = createClient();
  const [societies, setSocieties] = useState(initialSocieties);
  const [error, setError] = useState<string | null>(null);
  const [deletingId, setDeletingId] = useState<string | null>(null);
  const [isPending, startTransition] = useTransition();

  async function updateConfig(formData: FormData) {
    setError(null);
    const { error } = await supabase
      .from("app_config")
      .upsert({
        id: 1,
        owner_name: String(formData.get("owner_name") ?? ""),
        business_name: String(formData.get("business_name") ?? ""),
        phone: String(formData.get("phone") ?? "") || null,
        upi_id: String(formData.get("upi_id") ?? "") || null,
        threshold_amount: Number(formData.get("threshold_amount") || 200),
      })
      .select("id").single();
    if (error) {
      setError(error.message);
      return;
    }
    startTransition(() => router.refresh());
  }

  async function addSociety(formData: FormData) {
    setError(null);
    const name = String(formData.get("name") ?? "").trim();
    if (!name) return;
    const { data, error } = await supabase
      .from("societies")
      .insert({ name, sort_order: societies.length })
      .select("id, name, sort_order")
      .single();
    if (error) {
      setError(error.message);
      return;
    }
    setSocieties((prev) => [...prev, data as Society]);
  }

  async function renameSociety(society: Society, name: string) {
    setError(null);
    setSocieties((prev) =>
      prev.map((row) => (row.id === society.id ? { ...row, name } : row))
    );
    const { error } = await supabase
      .from("societies")
      .update({ name })
      .eq("id", society.id);
    if (error) setError(error.message);
  }

  async function deleteSociety(society: Society) {
    setError(null);
    setDeletingId(society.id);
    const { error } = await supabase.from("societies").delete().eq("id", society.id);
    setDeletingId(null);
    if (error) {
      setError(
        error.code === "23503"
          ? `Can't delete "${society.name}" — reassign or deactivate its customers first.`
          : error.message
      );
      return;
    }
    setSocieties((prev) => prev.filter((row) => row.id !== society.id));
  }

  return (
    <div className="space-y-5">
      {error && (
        <div className="rounded-lg bg-[#FDECEA] px-4 py-2 text-sm text-[#C0392B]">
          {error}
        </div>
      )}

      <form action={updateConfig} className="rounded-lg border border-[#E2E4E9] bg-white p-4">
        <h2 className="font-semibold text-[#1A1C1C]">Vendor profile</h2>
        <div className="mt-4 grid gap-4 md:grid-cols-2">
          <Field label="Owner name">
            <input name="owner_name" defaultValue={config?.owner_name} className={inputClass} />
          </Field>
          <Field label="Business name">
            <input name="business_name" defaultValue={config?.business_name} className={inputClass} />
          </Field>
          <Field label="Phone">
            <input name="phone" defaultValue={config?.phone ?? ""} className={inputClass} />
          </Field>
          <Field label="UPI ID">
            <input name="upi_id" defaultValue={config?.upi_id ?? ""} className={inputClass} />
          </Field>
          <Field label="Reminder threshold">
            <input
              name="threshold_amount"
              type="number"
              min="1"
              defaultValue={config?.threshold_amount ?? 200}
              className={inputClass}
            />
          </Field>
        </div>
        <button
          disabled={isPending}
          className="mt-4 flex min-h-11 items-center gap-2 rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white disabled:opacity-50"
        >
          {isPending && <Spinner />}
          {isPending ? "Saving…" : "Save settings"}
        </button>
      </form>

      <section className="rounded-lg border border-[#E2E4E9] bg-white p-4">
        <h2 className="font-semibold text-[#1A1C1C]">Societies</h2>
        <form action={addSociety} className="mt-4 flex flex-col gap-3 sm:flex-row">
          <input
            name="name"
            placeholder="Add society"
            className={`${inputClass} sm:max-w-sm`}
          />
          <button className="min-h-11 rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white">
            Add
          </button>
        </form>
        <div className="mt-4 grid gap-3 md:grid-cols-2">
          {societies.map((society) => (
            <div key={society.id} className="flex items-end gap-2">
              <label className="block flex-1">
                <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">
                  Society name
                </span>
                <input
                  defaultValue={society.name}
                  onBlur={(event) => renameSociety(society, event.target.value.trim())}
                  className={inputClass}
                />
              </label>
              <button
                onClick={() => deleteSociety(society)}
                disabled={deletingId === society.id}
                className="flex min-h-11 items-center gap-1.5 rounded-lg border border-[#FDECEA] px-3 text-xs font-semibold text-[#C0392B] hover:bg-[#FDECEA] disabled:opacity-60"
              >
                {deletingId === society.id && <Spinner className="h-3 w-3" />}
                {deletingId === society.id ? "Removing…" : "Remove"}
              </button>
            </div>
          ))}
          {societies.length === 0 && (
            <p className="text-sm text-[#9CA3AF]">No societies yet — add one above.</p>
          )}
        </div>
      </section>
    </div>
  );
}

const inputClass =
  "min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15";

function Field({
  label,
  children,
}: {
  label: string;
  children: React.ReactNode;
}) {
  return (
    <label className="block">
      <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">{label}</span>
      {children}
    </label>
  );
}
