import { redirect } from "next/navigation";
import { canAccessDashboard, canAccessAdmin } from "@/lib/dashboard-auth";
import { createClient } from "@/lib/supabase/server";
import { ProfileMenu } from "./_components/ProfileMenu";
import { Sidebar } from "./_components/Sidebar";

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
  if (!user || !canAccessDashboard(role)) redirect("/dashboard/login?error=unauthorized");
  const developer = canAccessAdmin(role);

  return (
    <div className="flex min-h-screen bg-[#F0F2F5]">
      <Sidebar isDeveloper={developer} />
      <div className="flex min-h-screen flex-1 flex-col">
        <header
          className="flex items-center justify-between px-4 py-3 text-white sm:px-6"
          style={{ background: "linear-gradient(135deg, #002560, #1A4FAA)" }}
        >
          <span className="font-semibold md:hidden">Santhe Ledger</span>
          <span className="hidden text-sm opacity-80 md:block">
            {developer ? "Developer panel" : "Admin panel"}
          </span>
          <ProfileMenu phone={user.phone ?? "—"} role={role} />
        </header>
        <nav className="flex gap-1 overflow-x-auto border-b border-[#E2E4E9] bg-white px-3 py-2 text-sm md:hidden">
          {[
            { href: "/dashboard", label: "Dashboard" },
            { href: "/dashboard/customers", label: "Customers" },
            { href: "/dashboard/overdue", label: "Overdue" },
            { href: "/dashboard/staff", label: "Staff" },
            { href: "/dashboard/settings", label: "Settings" },
            ...(developer ? [{ href: "/dashboard/admin", label: "Admin" }] : []),
          ].map((item) => (
            <a
              key={item.href}
              href={item.href}
              className="shrink-0 rounded-full px-3 py-1.5 font-medium text-[#5D5F5F] hover:bg-[#F0F2F5]"
            >
              {item.label}
            </a>
          ))}
        </nav>
        <main className="flex-1 p-4 sm:p-6">{children}</main>
      </div>
    </div>
  );
}
