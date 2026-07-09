import { createServerClient } from "@supabase/ssr";
import { NextResponse, type NextRequest } from "next/server";

const PUBLIC_ADMIN_PATHS = ["/dashboard/login", "/dashboard/auth/callback"];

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
  const isPublicPath = PUBLIC_ADMIN_PATHS.some((path) =>
    pathname.startsWith(path)
  );

  if (!user) {
    if (isPublicPath) return response;
    return NextResponse.redirect(new URL("/dashboard/login", request.url));
  }

  if (isPublicPath) {
    // Already signed in — send authenticated users straight to the dashboard.
    return NextResponse.redirect(new URL("/dashboard", request.url));
  }

  const { data: role } = await supabase.rpc("get_my_role");

  if (role !== "owner" && role !== "super_admin") {
    await supabase.auth.signOut();
    return NextResponse.redirect(
      new URL("/dashboard/login?error=unauthorized", request.url)
    );
  }

  return response;
}

// Scoped to /dashboard only — the public marketing site (/, etc.) is untouched.
export const config = {
  matcher: ["/dashboard/:path*"],
};
