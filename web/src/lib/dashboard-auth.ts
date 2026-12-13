export function dashboardPhone(input: string) {
  const match = /^(?:\+?91|0)?([6-9]\d{9})$/.exec(input.replace(/[\s()-]/g, ""));
  return match ? "91" + match[1] : null;
}

export function canAccessDashboard(role: unknown): role is "admin" | "developer" {
  return role === "admin" || role === "developer";
}

export function canAccessAdmin(role: unknown) {
  return role === "developer";
}

export async function requestWhatsAppCode(
  client: import("@supabase/supabase-js").SupabaseClient,
  number: string,
) {
  const { error } = await client.rpc("request_login_code", {
    p_phone: number, p_channel: "whatsapp",
  });
  if (error) throw error;
  const result = await client.auth.signInWithOtp({ phone: "+" + number });
  if (result.error) throw result.error;
}
