import { createClient } from "@/lib/supabase/server";
import { allRows, getSocieties } from "../_lib/data";
import { StaffTable } from "./StaffTable";

export default async function StaffPage() {
  const supabase = await createClient();

  const [staff, societies] = await Promise.all([
    allRows((from, to) => supabase.from("staff")
      .select("id, name, email, phone, society_id, permissions, is_active", { count: "exact" })
      .order("created_at", { ascending: false }).order("id").range(from, to)),
    getSocieties(supabase),
  ]);

  return (
    <div>
      <h1 className="text-lg font-semibold text-[#1A1C1C] mb-4">Staff</h1>
      <StaffTable initialStaff={staff} societies={societies} />
    </div>
  );
}
