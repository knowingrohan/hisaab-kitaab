import { createClient } from "@/lib/supabase/server";
import { getAppConfig, getSocieties } from "../_lib/data";
import { SettingsManager } from "./SettingsManager";

export default async function SettingsPage() {
  const supabase = await createClient();
  const [config, societies] = await Promise.all([
    getAppConfig(supabase),
    getSocieties(supabase),
  ]);

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-xl font-semibold text-[#1A1C1C]">Settings</h1>
        <p className="mt-1 text-sm text-[#5D5F5F]">
          Manage vendor details, UPI, reminder threshold, and served societies.
        </p>
      </div>
      <SettingsManager config={config} societies={societies} />
    </div>
  );
}
