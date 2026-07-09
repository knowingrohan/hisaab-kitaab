"use client";

import { useMemo, useState } from "react";
import Link from "next/link";
import { formatRupees } from "../_lib/format";
import type { CustomerBalance, Society } from "../_lib/types";

export function CustomerTable({
  customers,
  societies,
}: {
  customers: CustomerBalance[];
  societies: Society[];
}) {
  const [query, setQuery] = useState("");
  const [societyId, setSocietyId] = useState("all");

  const filtered = useMemo(() => {
    const normalized = query.trim().toLowerCase();
    return customers.filter((customer) => {
      const matchesSociety =
        societyId === "all" || customer.society_id === societyId;
      const haystack = [
        customer.name,
        customer.flat_number,
        customer.phone ?? "",
        customer.email ?? "",
        customer.societies?.name ?? "",
      ]
        .join(" ")
        .toLowerCase();
      return matchesSociety && (!normalized || haystack.includes(normalized));
    });
  }, [customers, query, societyId]);

  return (
    <div className="space-y-4">
      <div className="rounded-lg border border-[#E2E4E9] bg-white p-4">
        <div className="flex flex-col gap-3 lg:flex-row lg:items-end lg:justify-between">
          <div className="w-full max-w-md">
            <label className="mb-1 block text-xs font-medium text-[#5D5F5F]">
              Search customers
            </label>
            <input
              value={query}
              onChange={(event) => setQuery(event.target.value)}
              placeholder="Name, flat, phone, email, society"
              className="min-h-11 w-full rounded-lg border border-[#E2E4E9] px-3 text-sm outline-none focus:border-[#003886] focus:ring-2 focus:ring-[#003886]/15"
            />
          </div>
          <div className="flex flex-wrap gap-2">
            <button
              onClick={() => setSocietyId("all")}
              className={`min-h-11 rounded-full px-4 text-sm font-medium ${
                societyId === "all"
                  ? "bg-[#003886] text-white"
                  : "bg-[#F0F2F5] text-[#1A1C1C]"
              }`}
            >
              All
            </button>
            {societies.map((society) => (
              <button
                key={society.id}
                onClick={() => setSocietyId(society.id)}
                className={`min-h-11 rounded-full px-4 text-sm font-medium ${
                  societyId === society.id
                    ? "bg-[#003886] text-white"
                    : "bg-[#F0F2F5] text-[#1A1C1C]"
                }`}
              >
                {society.name}
              </button>
            ))}
          </div>
        </div>
      </div>

      <div className="overflow-x-auto rounded-lg border border-[#E2E4E9] bg-white">
        <table className="w-full min-w-[820px] text-sm">
          <thead>
            <tr className="border-b border-[#E2E4E9] text-left text-[#5D5F5F]">
              <th className="px-4 py-3 font-medium">Customer</th>
              <th className="px-4 py-3 font-medium">Society</th>
              <th className="px-4 py-3 font-medium">Contact</th>
              <th className="px-4 py-3 text-right font-medium">You Gave</th>
              <th className="px-4 py-3 text-right font-medium">You Got</th>
              <th className="px-4 py-3 text-right font-medium">Balance</th>
              <th className="px-4 py-3 font-medium">Action</th>
            </tr>
          </thead>
          <tbody>
            {filtered.map((customer) => (
              <tr key={customer.id} className="border-b border-[#E2E4E9] last:border-0">
                <td className="px-4 py-3">
                  <div className="font-medium text-[#1A1C1C]">
                    {customer.flat_number} · {customer.name}
                  </div>
                  <div className="text-xs text-[#9CA3AF]">{customer.email || "No email"}</div>
                </td>
                <td className="px-4 py-3 text-[#5D5F5F]">
                  {customer.societies?.name ?? "Unassigned"}
                </td>
                <td className="px-4 py-3 text-[#5D5F5F]">
                  {customer.phone || "No phone"}
                </td>
                <td className="px-4 py-3 text-right tabular-nums text-[#C0392B]">
                  {formatRupees(customer.totalGiven)}
                </td>
                <td className="px-4 py-3 text-right tabular-nums text-[#16A34A]">
                  {formatRupees(customer.totalPaid)}
                </td>
                <td className="px-4 py-3 text-right">
                  <span
                    className={`rounded-full px-3 py-1 text-xs font-semibold ${
                      customer.balance > 0
                        ? "bg-[#FDECEA] text-[#C0392B]"
                        : "bg-[#ECFDF5] text-[#16A34A]"
                    }`}
                  >
                    {formatRupees(customer.balance)}
                  </span>
                </td>
                <td className="px-4 py-3">
                  <Link
                    href={`/dashboard/customers/${customer.id}`}
                    className="inline-flex min-h-11 items-center rounded-lg bg-[#003886] px-3 text-sm font-medium text-white hover:bg-[#002560]"
                  >
                    Open
                  </Link>
                </td>
              </tr>
            ))}
            {filtered.length === 0 && (
              <tr>
                <td colSpan={7} className="px-4 py-8 text-center text-[#9CA3AF]">
                  No customers match the current filters.
                </td>
              </tr>
            )}
          </tbody>
        </table>
      </div>
    </div>
  );
}
