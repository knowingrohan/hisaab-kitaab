// Meta webhook signature: header "sha256=<hex HMAC-SHA256 of body>", compared in constant time.
export async function verifyMetaSignature(
  body: string,
  header: string | null,
  appSecret: string,
): Promise<boolean> {
  if (!header?.startsWith("sha256=")) return false;
  const key = await crypto.subtle.importKey(
    "raw", new TextEncoder().encode(appSecret),
    { name: "HMAC", hash: "SHA-256" }, false, ["sign"],
  );
  const mac = new Uint8Array(await crypto.subtle.sign("HMAC", key, new TextEncoder().encode(body)));
  const want = [...mac].map((b) => b.toString(16).padStart(2, "0")).join("");
  return safeEqual(header.slice("sha256=".length), want);
}

// Constant-time string comparison for secrets and signatures.
export function safeEqual(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
