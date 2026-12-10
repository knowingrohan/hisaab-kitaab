import { createClient } from "jsr:@supabase/supabase-js@2";

// Service-role client; server-side only.
export function serviceClient() {
  return createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    { auth: { persistSession: false } },
  );
}

// Channel ('whatsapp' | 'sms') of the phone's latest login request, or null if none is open.
export async function channelFor(phone: string): Promise<string | null> {
  const { data, error } = await serviceClient().rpc("login_channel_for", { p_phone: phone });
  if (error) throw new Error(`login_channel_for failed: ${error.message}`);
  return data ?? null;
}
