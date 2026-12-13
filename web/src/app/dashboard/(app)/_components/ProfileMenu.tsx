"use client";

import { useState } from "react";
import { useRouter } from "next/navigation";
import { createClient } from "@/lib/supabase/client";
import { Spinner } from "./Spinner";

export function ProfileMenu({ phone, role }: { phone: string; role: string }) {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [loggingOut, setLoggingOut] = useState(false);

  async function logout() {
    setLoggingOut(true);
    const supabase = createClient();
    await supabase.auth.signOut({ scope: "local" });
    router.replace("/dashboard/login");
    router.refresh();
  }

  const initial = role.charAt(0).toUpperCase();

  return (
    <div className="relative">
      <button
        onClick={() => setOpen((value) => !value)}
        className="flex items-center gap-2 rounded-full py-1 pl-1 pr-3 text-sm text-white/90 hover:bg-white/10"
      >
        <span className="flex h-7 w-7 items-center justify-center rounded-full bg-white/15 text-xs font-semibold">
          {initial}
        </span>
        <span className="hidden sm:inline">{phone}</span>
      </button>

      {open && (
        <>
          <button
            aria-label="Close menu"
            className="fixed inset-0 z-10 cursor-default"
            onClick={() => setOpen(false)}
          />
          <div className="absolute right-0 z-20 mt-2 w-56 overflow-hidden rounded-lg border border-[#E2E4E9] bg-white text-[#1A1C1C] shadow-lg">
            <div className="border-b border-[#E2E4E9] px-4 py-3">
              <p className="truncate text-sm font-medium">{phone}</p>
              <p className="mt-0.5 text-xs capitalize text-[#5D5F5F]">{role.replace("_", " ")}</p>
            </div>
            <button
              onClick={logout}
              disabled={loggingOut}
              className="flex w-full items-center gap-2 px-4 py-3 text-left text-sm text-[#C0392B] hover:bg-[#FDECEA] disabled:opacity-60"
            >
              {loggingOut && <Spinner className="text-[#C0392B]" />}
              {loggingOut ? "Signing out…" : "Log out"}
            </button>
          </div>
        </>
      )}
    </div>
  );
}
