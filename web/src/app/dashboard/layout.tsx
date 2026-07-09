import { createClient } from "@/lib/supabase/server";

const NAV_ITEMS = [
  { href: "/dashboard", label: "Dashboard" },
  { href: "/dashboard/customers", label: "Customers" },
  { href: "/dashboard/overdue", label: "Overdue" },
  { href: "/dashboard/staff", label: "Staff" },
  { href: "/dashboard/settings", label: "Settings" },
];

export default async function DashboardLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const supabase = await createClient();
  const {
    data: { user },
  } = await supabase.auth.getUser();
  const { data: role } = await supabase.rpc("get_my_role");

  return (
    <div className="min-h-screen bg-[#F0F2F5]">
      <header
        className="text-white px-6 py-4 flex items-center justify-between"
        style={{
          background: "linear-gradient(135deg, #002560, #1A4FAA)",
        }}
      >
        <div className="flex items-center gap-8">
          <span className="font-semibold">Hisaab Kitaab</span>
          <nav className="flex gap-5 text-sm">
            {NAV_ITEMS.map((item) => (
              <a
                key={item.href}
                href={item.href}
                className="opacity-90 hover:opacity-100"
              >
                {item.label}
              </a>
            ))}
            {role === "super_admin" && (
              <a href="/dashboard/admin" className="opacity-90 hover:opacity-100">
                Admin
              </a>
            )}
          </nav>
        </div>
        <span className="text-sm opacity-80">
          {user?.email} · {role}
        </span>
      </header>
      <main className="p-6">{children}</main>
    </div>
  );
}
