import test from "node:test";
import assert from "node:assert/strict";
import {
  dashboardPhone, canAccessDashboard, canAccessAdmin, requestWhatsAppCode,
} from "../src/lib/dashboard-auth.ts";

test("Indian phone formats match the login RPC", () => {
  for (const phone of ["9876543210", "09876543210", "+91 98765-43210", "919876543210"])
    assert.equal(dashboardPhone(phone), "919876543210");
  for (const phone of ["", "1234567890", "+1 9876543210", "987654321x", "987654321"])
    assert.equal(dashboardPhone(phone), null);
});

test("only developers can open Admin and both privileged roles can enter", () => {
  for (const role of ["developer", "admin", "staff", "customer", "unknown", "owner", "super_admin", null]) {
    assert.equal(canAccessDashboard(role), ["developer", "admin"].includes(role));
    assert.equal(canAccessAdmin(role), role === "developer");
  }
});

test("registers WhatsApp before requesting Supabase phone auth", async () => {
  const calls = [];
  const client = {
    rpc: async (...args) => { calls.push(args); return {}; },
    auth: { signInWithOtp: async args => { calls.push(args); return {}; } },
  };
  await requestWhatsAppCode(client, "919876543210");
  assert.deepEqual(calls, [
    ["request_login_code", { p_phone: "919876543210", p_channel: "whatsapp" }],
    { phone: "+919876543210" },
  ]);
  client.rpc = async () => ({ error: new Error("offline") });
  await assert.rejects(requestWhatsAppCode(client, "919876543210"), /offline/);
  assert.equal(calls.length, 2);
});
