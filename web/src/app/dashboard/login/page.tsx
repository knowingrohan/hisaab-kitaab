"use client";

import Image from "next/image";
import { useEffect, useState } from "react";
import { dashboardPhone, requestWhatsAppCode } from "@/lib/dashboard-auth";
import { createClient } from "@/lib/supabase/client";

export default function LoginPage() {
  const [input, setInput] = useState("");
  const [phone, setPhone] = useState("");
  const [code, setCode] = useState("");
  const [busy, setBusy] = useState(false);
  const [wait, setWait] = useState(0);
  const [error, setError] = useState("");

  useEffect(() => {
    const reason = new URLSearchParams(window.location.search).get("error");
    if (reason === "unauthorized") setError("Only admins and developers can access this dashboard.");
    if (reason === "role") setError("Could not check access. Please try again.");
  }, []);

  useEffect(() => {
    if (!wait) return;
    const timer = setTimeout(() => setWait(wait - 1), 1000);
    return () => clearTimeout(timer);
  }, [wait]);

  async function submit(verify: boolean) {
    if (busy) return;
    const number = dashboardPhone(input);
    if (!number) return setError("Enter a valid Indian mobile number.");
    setBusy(true);
    setError("");
    try {
      const client = createClient();
      if (verify) {
        // Supabase verifies phone codes as SMS even when the hook uses WhatsApp.
        const { error } = await client.auth.verifyOtp({
          phone: "+" + phone, token: code, type: "sms",
        });
        if (error) return setError("Could not verify the code. Check it or request a new one.");
        window.location.replace("/dashboard");
        return;
      }
      await requestWhatsAppCode(client, number);
      setPhone(number);
      setCode("");
      setWait(60);
    } catch {
      setError("Sign-in failed. Please wait a minute and try again.");
    } finally {
      setBusy(false);
    }
  }

  return (
    <main className="min-h-screen flex items-center justify-center bg-[#F0F2F5] p-4">
      <form onSubmit={event => { event.preventDefault(); void submit(!!phone); }}
        className="bg-white rounded-2xl shadow-sm border border-[#E2E4E9] p-8 w-full max-w-sm text-center text-[#1A1C1C]">
        <Image src="/logo.png" alt="" width={56} height={56} className="mx-auto mb-4 rounded-xl" />
        <h1 className="text-xl font-semibold">Santhe Ledger</h1>
        <p className="text-sm text-[#5D5F5F] mt-1 mb-6" aria-live="polite">
          {phone ? `If +${phone} is registered, check WhatsApp for your code.` : "Admin and developer sign-in"}
        </p>
        <label className="block text-left text-sm font-medium">
          {phone ? "6-digit code" : "WhatsApp number"}
          <input key={phone} required disabled={busy} type={phone ? "text" : "tel"}
            inputMode={phone ? "numeric" : "tel"} autoComplete={phone ? "one-time-code" : "tel"}
            pattern={phone ? "[0-9]{6}" : undefined} maxLength={phone ? 6 : 24}
            value={phone ? code : input} placeholder={phone ? "000000" : "+91 98765 43210"}
            onChange={e => phone ? setCode(e.target.value) : setInput(e.target.value)}
            className="mt-2 w-full rounded-lg border border-slate-300 px-3 py-3 text-base" />
        </label>
        {error && <p role="alert" className="mt-3 text-sm text-red-700">{error}</p>}
        <button disabled={busy || (!phone && wait > 0)}
          className="mt-5 w-full rounded-lg bg-[#003886] text-white font-medium py-3 disabled:opacity-60">
          {busy ? "Please wait…" : phone ? "Verify and sign in" : wait ? `Send code in ${wait}s` : "Send WhatsApp code"}
        </button>
        {phone && <div className="mt-4 flex justify-between text-sm text-[#003886]">
          <button type="button" disabled={busy} onClick={() => { setPhone(""); setError(""); }}>Change number</button>
          <button type="button" disabled={busy || !!wait} onClick={() => submit(false)}>
            {wait ? `Resend in ${wait}s` : "Resend code"}
          </button>
        </div>}
      </form>
    </main>
  );
}
