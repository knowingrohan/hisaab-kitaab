"use client";

import Image from "next/image";
import { createClient } from "@/lib/supabase/client";

export default function LoginPage() {
  async function signInWithGoogle() {
    const supabase = createClient();
    await supabase.auth.signInWithOAuth({
      provider: "google",
      options: {
        redirectTo: `${window.location.origin}/dashboard/auth/callback`,
      },
    });
  }

  return (
    <div className="min-h-screen flex items-center justify-center bg-[#F0F2F5]">
      <div className="bg-white rounded-2xl shadow-sm border border-[#E2E4E9] p-10 w-full max-w-sm text-center">
        <Image
          src="/logo.png"
          alt=""
          width={56}
          height={56}
          className="mx-auto mb-4 rounded-xl"
        />
        <h1 className="text-xl font-semibold text-[#1A1C1C] mb-1">
          Santhe Ledger
        </h1>
        <p className="text-sm text-[#5D5F5F] mb-8">Owner &amp; admin panel</p>
        <button
          onClick={signInWithGoogle}
          className="w-full rounded-lg bg-[#003886] text-white font-medium py-2.5 hover:bg-[#002560] transition-colors"
        >
          Sign in with Google
        </button>
      </div>
    </div>
  );
}
