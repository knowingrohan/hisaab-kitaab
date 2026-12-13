import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

import { canAccessAdmin, canAccessDashboard } from "@/lib/dashboard-auth";

export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });

  const supabase = createServerClient(
    process.env.NEXT_PUBLIC_SUPABASE_URL!,
    process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY!,
    {
      cookies: {
        getAll() {
          return request.cookies.getAll();
        },
        setAll(cookiesToSet) {
          cookiesToSet.forEach(({ name, value }) =>
            request.cookies.set(name, value)
          );
          response = NextResponse.next({ request });
          cookiesToSet.forEach(({ name, value, options }) =>
            response.cookies.set(name, value, options)
          );
        },
      },
    }
  );

  // Refreshes the session cookie if expired — required on every request.
  const {
    data: { user },
  } = await supabase.auth.getUser();

  const { pathname } = request.nextUrl;
  const login = "/dashboard/login";
  const onLogin = pathname === login || pathname === login + "/";
  function redirect(path: string) {
    const result = NextResponse.redirect(new URL(path, request.url));
    for (const cookie of response.cookies.getAll()) result.cookies.set(cookie);
    return result;
  }

  if (!user) return onLogin ? response : redirect(login);

  const { data: role, error } = await supabase.rpc("get_my_role");
  if (error || !canAccessDashboard(role)) {
    await supabase.auth.signOut({ scope: "local" });
    if (onLogin) return response;
    return redirect(login + (error ? "?error=role" : "?error=unauthorized"));
  }

  const admin = pathname === "/dashboard/admin" || pathname.startsWith("/dashboard/admin/");
  if (onLogin || (admin && !canAccessAdmin(role))) return redirect("/dashboard");
  return response;
}

export const config = {
  matcher: ["/dashboard/:path*"],
};
