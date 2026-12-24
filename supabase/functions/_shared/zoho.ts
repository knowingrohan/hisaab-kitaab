// Zoho Payments (India) payment links.
// Docs: https://www.zoho.com/in/payments/api/v1/payment-links/
//       https://www.zoho.com/in/payments/api/v1/authentication/
// Scopes: ZohoPay.payments.READ, ZohoPay.payments.CREATE, ZohoPay.payments.UPDATE. Amounts are in rupees (decimal), not paise.

// Sandbox: https://paymentssandbox.zoho.in/api/v1, with ZOHO_TEST_MODE=true for its webhooks.
const API_BASE = Deno.env.get("ZOHO_API_BASE") || "https://payments.zoho.in/api/v1";
const TOKEN_URL = "https://accounts.zoho.in/oauth/v2/token";
const TOKEN_MARGIN_MS = 60_000;
const TIMEOUT_MS = 10_000;

let cached: { token: string; expiresAt: number } | null = null;

function env(name: string): string {
  const v = Deno.env.get(name);
  if (!v) throw new Error(`${name} not configured`);
  return v;
}

async function accessToken(): Promise<string> {
  if (cached && cached.expiresAt > Date.now() + TOKEN_MARGIN_MS) return cached.token;
  const res = await fetch(TOKEN_URL, {
    method: "POST",
    body: new URLSearchParams({
      grant_type: "refresh_token",
      refresh_token: env("ZOHO_REFRESH_TOKEN"),
      client_id: env("ZOHO_CLIENT_ID"),
      client_secret: env("ZOHO_CLIENT_SECRET"),
    }),
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok || !json.access_token) {
    throw new Error(`Zoho token refresh failed: ${json.error ?? `HTTP ${res.status}`}`);
  }
  cached = { token: json.access_token, expiresAt: Date.now() + (json.expires_in ?? 3600) * 1000 };
  return cached.token;
}

async function call(method: string, path: string, body?: unknown): Promise<Record<string, unknown>> {
  const url = `${API_BASE}${path}?account_id=${encodeURIComponent(env("ZOHO_ACCOUNT_ID"))}`;
  const res = await fetch(url, {
    method,
    headers: { Authorization: `Zoho-oauthtoken ${await accessToken()}`, "Content-Type": "application/json" },
    body: body === undefined ? undefined : JSON.stringify(body),
    signal: AbortSignal.timeout(TIMEOUT_MS),
  });
  const json = await res.json().catch(() => ({}));
  if (!res.ok || json.code !== 0) throw new Error(`Zoho ${method} ${path}: ${json.message ?? `HTTP ${res.status}`}`);
  return json;
}

export async function createPaymentLink(input: {
  expiry: string;
  amountRupees: number;
  reference: string;
  description: string;
  phone: string;
}): Promise<{ id: string; url: string }> {
  const json = await call("POST", "/paymentlinks", {
    amount: input.amountRupees,
    currency: "INR",
    expires_at: input.expiry,
    description: input.description.slice(0, 500),
    reference_id: input.reference,
    phone: input.phone.replace(/^91/, ""),
    phone_country_code: "IN",
    notify_customer: { email: false, sms: false }, // we send the link ourselves
  });
  const link = json.payment_links as { payment_link_id?: string; url?: string } | undefined;
  if (!link?.payment_link_id || !link.url) throw new Error("Zoho returned no payment link");
  return { id: String(link.payment_link_id), url: link.url };
}

export async function cancelPaymentLink(id: string): Promise<void> {
  const path = "/paymentlinks/" + encodeURIComponent(id);
  try {
    await call("PUT", path + "/cancel");
  } catch (error) {
    // A previous cancellation can succeed even if its response was lost.
    const response = await call("GET", path);
    const link = response.payment_links as { status?: string } | undefined;
    if (link?.status !== "canceled" && link?.status !== "expired") throw error;
  }
}
