"use client";

import { useState } from "react";
import { createClient } from "@/lib/supabase/client";

type Permissions = {
  view_entries: boolean;
  send_reminders: boolean;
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
  email: string;
  society_id: string | null;
  permissions: Permissions;
  is_active: boolean;
};

const PERMISSION_LABELS: Record<keyof Permissions, string> = {
  view_entries: "View entries",
  send_reminders: "Send reminders",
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
  const supabase = createClient();

  async function addStaff(e: React.FormEvent) {
    e.preventDefault();
    setError(null);

    const { data, error } = await supabase
      .from("staff")
      .insert({
        name: form.name,
        phone: form.phone,
        email: form.email,
        society_id: form.society_id || null,
        permissions: DEFAULT_PERMISSIONS,
      })
      .select()
      .single();

    if (error) {
      setError(error.message);
      return;
    }

    setStaff((prev) => [data as StaffRow, ...prev]);
    setForm({ name: "", phone: "", email: "", society_id: "" });
  }

  async function togglePermission(row: StaffRow, key: keyof Permissions) {
    const nextPermissions = { ...row.permissions, [key]: !row.permissions[key] };

    setStaff((prev) =>
      prev.map((s) => (s.id === row.id ? { ...s, permissions: nextPermissions } : s))
    );

    const { error } = await supabase
      .from("staff")
      .update({ permissions: nextPermissions })
      .eq("id", row.id);

    if (error) setError(error.message);
  }

  async function toggleActive(row: StaffRow) {
    const nextActive = !row.is_active;
    setStaff((prev) =>
      prev.map((s) => (s.id === row.id ? { ...s, is_active: nextActive } : s))
    );

    const { error } = await supabase
      .from("staff")
      .update({ is_active: nextActive })
      .eq("id", row.id);

    if (error) setError(error.message);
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
            Email (Google account)
          </label>
          <input
            required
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
          className="rounded-lg bg-[#003886] text-white text-sm font-medium px-4 py-1.5 hover:bg-[#002560]"
        >
          Add staff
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
            </tr>
          </thead>
          <tbody>
            {staff.map((row) => (
              <tr key={row.id} className="border-b border-[#E2E4E9] last:border-0">
                <td className="px-4 py-3 align-top font-medium text-[#1A1C1C]">
                  {row.name}
                </td>
                <td className="px-4 py-3 align-top text-[#5D5F5F]">
                  <div>{row.email}</div>
                  <div>{row.phone}</div>
                </td>
                <td className="px-4 py-3 align-top">
                  <div className="flex flex-wrap gap-x-4 gap-y-1">
                    {(Object.keys(PERMISSION_LABELS) as (keyof Permissions)[]).map(
                      (key) => (
                        <label
                          key={key}
                          className="flex items-center gap-1.5 text-xs text-[#1A1C1C]"
                        >
                          <input
                            type="checkbox"
                            checked={row.permissions[key]}
                            onChange={() => togglePermission(row, key)}
                          />
                          {PERMISSION_LABELS[key]}
                        </label>
                      )
                    )}
                  </div>
                </td>
                <td className="px-4 py-3 align-top">
                  <button
                    onClick={() => toggleActive(row)}
                    className={`text-xs font-medium rounded-full px-3 py-1 ${
                      row.is_active
                        ? "bg-[#ECFDF5] text-[#16A34A]"
                        : "bg-[#F0F2F5] text-[#9CA3AF]"
                    }`}
                  >
                    {row.is_active ? "Active" : "Deactivated"}
                  </button>
                </td>
              </tr>
            ))}
            {staff.length === 0 && (
              <tr>
                <td colSpan={4} className="px-4 py-6 text-center text-[#9CA3AF]">
                  No staff yet.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
