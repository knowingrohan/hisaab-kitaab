// Meta webhook signature: header "sha256=<hex HMAC-SHA256 of body>", compared in constant time.
export async function verifyMetaSignature(
  body: string,
  header: string | null,
  appSecret: string,
): Promise<boolean> {
  if (!header?.startsWith("sha256=")) return false;
  return safeEqual(header.slice("sha256=".length), await hmacHex(appSecret, body));
}

// Zoho Payments webhook signature: header "t=<timestamp>,v=<hex HMAC-SHA256 of `${t}.${rawBody}`>".
// Docs: https://www.zoho.com/in/payments/developerdocs/webhooks/verification/
// ponytail: no timestamp window (docs give none); replays are harmless because payments are unique per gateway id.
export async function verifyZohoSignature(
  body: string,
  header: string | null,
  signingKey: string,
): Promise<boolean> {
  const parts = Object.fromEntries((header ?? "").split(",").map((p) => p.trim().split("=", 2)));
  if (!signingKey || !parts.t || !parts.v) return false;
  return safeEqual(parts.v.toLowerCase(), await hmacHex(signingKey, `${parts.t}.${body}`));
}

async function hmacHex(secret: string, message: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(secret),
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
  );
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(message)));
  return [...mac].map((b) => b.toString(16).padStart(2, "0")).join("");
}

// Constant-time string comparison for secrets and signatures.
export function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
