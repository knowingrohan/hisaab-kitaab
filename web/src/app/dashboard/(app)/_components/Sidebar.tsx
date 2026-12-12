"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { useState } from "react";

const NAV_ITEMS = [
  { href: "/dashboard", label: "Dashboard", icon: "⌂" },
  { href: "/dashboard/customers", label: "Customers", icon: "☺" },
  { href: "/dashboard/overdue", label: "Overdue", icon: "⚠" },
  { href: "/dashboard/staff", label: "Staff", icon: "◈" },
  { href: "/dashboard/settings", label: "Settings", icon: "⚙" },
];

export function Sidebar({ isSuperAdmin }: { isSuperAdmin: boolean }) {
  const pathname = usePathname();
  const [collapsed, setCollapsed] = useState(false);

  const items = isSuperAdmin
    ? [...NAV_ITEMS, { href: "/dashboard/admin", label: "Admin", icon: "★" }]
    : NAV_ITEMS;

  return (
    <aside
      className={`hidden shrink-0 border-r border-[#E2E4E9] bg-white transition-[width] duration-150 md:flex md:flex-col ${
        collapsed ? "md:w-16" : "md:w-56"
      }`}
    >
      <div className="flex items-center justify-between px-3 py-4">
        {!collapsed && (
          <span className="truncate text-sm font-semibold text-[#003886]">Santhe Ledger</span>
        )}
        <button
          onClick={() => setCollapsed((value) => !value)}
          aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
          className="rounded-md p-1.5 text-[#5D5F5F] hover:bg-[#F0F2F5]"
        >
          {collapsed ? "»" : "«"}
        </button>
      </div>
      <nav className="flex flex-1 flex-col gap-1 px-2">
        {items.map((item) => {
          const active =
            item.href === "/dashboard"
              ? pathname === "/dashboard"
              : pathname.startsWith(item.href);
          return (
            <Link
              key={item.href}
              href={item.href}
              title={collapsed ? item.label : undefined}
              className={`flex min-h-11 items-center gap-3 rounded-lg px-3 text-sm font-medium transition-colors ${
                active
                  ? "bg-[#003886] text-white"
                  : "text-[#5D5F5F] hover:bg-[#F0F2F5] hover:text-[#1A1C1C]"
              }`}
            >
              <span className="w-4 text-center">{item.icon}</span>
              {!collapsed && <span className="truncate">{item.label}</span>}
            </Link>
          );
        })}
      </nav>
    </aside>
  );
}
