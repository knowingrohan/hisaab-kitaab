"use client";

import { useState } from "react";
import { createClient } from "@/lib/supabase/client";
import { SMS_ENABLED } from "@/lib/flags";
import { Modal } from "../_components/Modal";
import { Spinner } from "../_components/Spinner";

type Permissions = {
  view_entries: boolean;
  send_reminders: boolean;
  send_bills: boolean;
  add_customers: boolean;
  edit_customers: boolean;
  view_invoices: boolean;
  call_customer: boolean;
  whatsapp: boolean;
  sms: boolean;
};

type StaffRow = {
  id: string;
  name: string;
  phone: string;
  email: string | null;
  society_id: string | null;
  permissions: Permissions;
  is_active: boolean;
};

const PERMISSION_LABELS: Record<keyof Permissions, string> = {
  view_entries: "View entries",
  send_reminders: "Send reminders",
  send_bills: "Send bills (requires View entries)",
  add_customers: "Add customers",
  edit_customers: "Edit customers",
  view_invoices: "View invoices",
  call_customer: "Call customer",
  whatsapp: "WhatsApp",
  sms: "SMS",
};

const DEFAULT_PERMISSIONS: Permissions = {
  view_entries: true,
  send_reminders: false,
  send_bills: false,
  add_customers: false,
  edit_customers: false,
  view_invoices: false,
  call_customer: true,
  whatsapp: true,
  sms: false,
};

export function StaffTable({
  initialStaff,
  societies,
}: {
  initialStaff: StaffRow[];
  societies: { id: string; name: string }[];
}) {
  const [staff, setStaff] = useState<StaffRow[]>(initialStaff);
  const [form, setForm] = useState({
    name: "",
    phone: "",
    email: "",
    society_id: "",
  });
  const [error, setError] = useState<string | null>(null);
  const [adding, setAdding] = useState(false);
  const [editing, setEditing] = useState<StaffRow | null>(null);
  const [savingEdit, setSavingEdit] = useState(false);
  const [savingAccess, setSavingAccess] = useState(false);
  const supabase = createClient();

  async function addStaff(e: React.FormEvent) {
    e.preventDefault();
    if (adding) return;
    setError(null);
    setAdding(true);

    const { data, error } = await supabase
      .from("staff")
      .insert({
        name: form.name,
        phone: form.phone,
        email: form.email.trim() || null,
        society_id: form.society_id || null,
        permissions: DEFAULT_PERMISSIONS,
      })
      .select()
      .single();

    setAdding(false);
    if (error) {
      setError(error.message);
      return;
    }

    setStaff((prev) => [data as StaffRow, ...prev]);
    setForm({ name: "", phone: "", email: "", society_id: "" });
  }

  async function saveEdit(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    if (!editing || savingEdit) return;
    setError(null);
    setSavingEdit(true);
    const formData = new FormData(e.currentTarget);
    const updates = {
      name: String(formData.get("name") ?? "").trim(),
      phone: String(formData.get("phone") ?? "").trim(),
      email: String(formData.get("email") ?? "").trim() || null,
      society_id: String(formData.get("society_id") ?? "") || null,
    };

    const { data, error } = await supabase.from("staff").update(updates)
      .eq("id", editing.id).select().single();
    setSavingEdit(false);
    if (error) {
      setError(error.message);
      return;
    }
    setStaff((prev) =>
      prev.map((row) => (row.id === editing.id ? data : row))
    );
    setEditing(null);
  }

  async function changeAccess(row: StaffRow, updates: { permissions: Permissions } | { is_active: boolean }) {
    if (savingAccess) return;
    setSavingAccess(true);
    setError(null);
    try {
      // A stale tab must not restore a permission another admin just revoked.
      let query = supabase.from("staff").update(updates).eq("id", row.id)
        .eq("is_active", row.is_active);
      if ("permissions" in updates) {
        query = query.eq("permissions", JSON.stringify(row.permissions));
      }
      const { data, error } = await query.select().single();
      if (error || !data) throw new Error("Staff update not confirmed");
      setStaff((prev) => prev.map((s) => (s.id === row.id ? data : s)));
    } catch {
      setError("Could not confirm the access change. Refresh to see current permissions.");
    } finally {
      setSavingAccess(false);
    }
  }

  return (
    <div className="space-y-6">
      {error && (
        <div className="rounded-lg bg-[#FDECEA] text-[#C0392B] text-sm px-4 py-2">
          {error}
        </div>
      )}

      <form
        onSubmit={addStaff}
        className="bg-white rounded-xl border border-[#E2E4E9] p-4 flex flex-wrap gap-3 items-end"
      >
        <div>
          <label className="block text-xs text-[#5D5F5F] mb-1">Name</label>
          <input
            required
            value={form.name}
            onChange={(e) => setForm({ ...form, name: e.target.value })}
            className="border border-[#E2E4E9] rounded-lg px-3 py-1.5 text-sm"
          />
        </div>
        <div>
          <label className="block text-xs text-[#5D5F5F] mb-1">Phone</label>
          <input
            required
            value={form.phone}
            onChange={(e) => setForm({ ...form, phone: e.target.value })}
            className="border border-[#E2E4E9] rounded-lg px-3 py-1.5 text-sm"
          />
        </div>
        <div>
          <label className="block text-xs text-[#5D5F5F] mb-1">
            Email (optional)
          </label>
          <input
            type="email"
            value={form.email}
            onChange={(e) => setForm({ ...form, email: e.target.value })}
            className="border border-[#E2E4E9] rounded-lg px-3 py-1.5 text-sm"
          />
        </div>
        <div>
          <label className="block text-xs text-[#5D5F5F] mb-1">Society</label>
          <select
            value={form.society_id}
            onChange={(e) => setForm({ ...form, society_id: e.target.value })}
            className="border border-[#E2E4E9] rounded-lg px-3 py-1.5 text-sm"
          >
            <option value="">Unassigned</option>
            {societies.map((s) => (
              <option key={s.id} value={s.id}>
                {s.name}
              </option>
            ))}
          </select>
        </div>
        <button
          type="submit"
          disabled={adding}
          className="flex items-center gap-2 rounded-lg bg-[#003886] text-white text-sm font-medium px-4 py-1.5 hover:bg-[#002560] disabled:opacity-60"
        >
          {adding && <Spinner className="h-3.5 w-3.5" />}
          {adding ? "Adding…" : "Add staff"}
        </button>
      </form>

      <div className="bg-white rounded-xl border border-[#E2E4E9] overflow-x-auto">
        <table className="w-full text-sm">
          <thead>
            <tr className="text-left text-[#5D5F5F] border-b border-[#E2E4E9]">
              <th className="px-4 py-3 font-medium">Name</th>
              <th className="px-4 py-3 font-medium">Contact</th>
              <th className="px-4 py-3 font-medium">Permissions</th>
              <th className="px-4 py-3 font-medium">Status</th>
              <th className="px-4 py-3 font-medium">Action</th>
            </tr>
          </thead>
          <tbody>
            {staff.map((row) => (
              <tr key={row.id} className="border-b border-[#E2E4E9] last:border-0">
                <td className="px-4 py-3 align-top font-medium text-[#1A1C1C]">
                  {row.name}
                  <div className="mt-0.5 text-xs font-normal text-[#9CA3AF]">
                    {societies.find((s) => s.id === row.society_id)?.name ?? "Unassigned"}
                  </div>
                </td>
                <td className="px-4 py-3 align-top text-[#5D5F5F]">
                  <div>{row.email}</div>
                  <div>{row.phone}</div>
                </td>
                <td className="px-4 py-3 align-top">
                  <div className="flex flex-wrap gap-x-4 gap-y-1">
                    {(Object.keys(PERMISSION_LABELS) as (keyof Permissions)[])
                      .filter((key) => SMS_ENABLED || key !== "sms")
                      .map(
                      (key) => (
                        <label
                          key={key}
                          className="flex items-center gap-1.5 text-xs text-[#1A1C1C]"
                        >
                          <input
                            type="checkbox"
                            disabled={savingAccess}
                            checked={row.permissions[key] ?? false}
                            onChange={() => changeAccess(row, {
                              permissions: { ...row.permissions, [key]: !row.permissions[key] },
                            })}
                          />
                          {PERMISSION_LABELS[key]}
                        </label>
                      )
                    )}
                  </div>
                </td>
                <td className="px-4 py-3 align-top">
                  <button
                    disabled={savingAccess}
                    onClick={() => changeAccess(row, { is_active: !row.is_active })}
                    className={`text-xs font-medium rounded-full px-3 py-1 ${
                      row.is_active
                        ? "bg-[#ECFDF5] text-[#16A34A]"
                        : "bg-[#F0F2F5] text-[#9CA3AF]"
                    }`}
                  >
                    {row.is_active ? "Active" : "Deactivated"}
                  </button>
                </td>
                <td className="px-4 py-3 align-top">
                  <button
                    disabled={savingAccess}
                    onClick={() => setEditing(row)}
                    className="rounded-lg border border-[#E2E4E9] px-2.5 py-1.5 text-xs font-medium text-[#1A1C1C] hover:bg-[#F0F2F5]"
                  >
                    Edit
                  </button>
                </td>
              </tr>
            ))}
            {staff.length === 0 && (
              <tr>
                <td colSpan={5} className="px-4 py-6 text-center text-[#9CA3AF]">
                  No staff yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>

      <Modal open={editing !== null} onClose={() => setEditing(null)} title="Edit staff">
        {editing && (
          <form onSubmit={saveEdit} className="grid gap-3 sm:grid-cols-2">
            <label className="block">
              <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Name</span>
              <input
                name="name"
                defaultValue={editing.name}
                required
                className="min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15"
              />
            </label>
            <label className="block">
              <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Phone</span>
              <input
                name="phone"
                defaultValue={editing.phone}
                required
                className="min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15"
              />
            </label>
            <label className="block sm:col-span-2">
              <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">
                Email (optional)
              </span>
              <input
                name="email"
                type="email"
                defaultValue={editing.email ?? ""}
                className="min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15"
              />
            </label>
            <label className="block sm:col-span-2">
              <span className="mb-1 block text-xs font-medium text-[#5D5F5F]">Society</span>
              <select
                name="society_id"
                defaultValue={editing.society_id ?? ""}
                className="min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15"
              >
                <option value="">Unassigned</option>
                {societies.map((s) => (
                  <option key={s.id} value={s.id}>
                    {s.name}
                  </option>
                ))}
              </select>
            </label>
            <button
              disabled={savingEdit}
              className="mt-1 flex min-h-11 items-center justify-center gap-2 rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white disabled:opacity-60 sm:col-span-2"
            >
              {savingEdit && <Spinner />}
              {savingEdit ? "Saving…" : "Save changes"}
            </button>
          </form>
        )}
      </Modal>
    </div>
  );
}
