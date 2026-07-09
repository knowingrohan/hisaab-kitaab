import { createClient } from "@/lib/supabase/server";
import { StaffTable } from "./StaffTable";

export default async function StaffPage() {
  const supabase = await createClient();

  const [{ data: staff }, { data: societies }] = await Promise.all([
    supabase.from("staff").select("*").order("created_at", { ascending: false }),
    supabase.from("societies").select("id, name").order("name"),
  ]);

  return (
    <div>
      <h1 className="text-lg font-semibold text-[#1A1C1C] mb-4">Staff</h1>
      <StaffTable initialStaff={staff ?? []} societies={societies ?? []} />
    </div>
  );
}
