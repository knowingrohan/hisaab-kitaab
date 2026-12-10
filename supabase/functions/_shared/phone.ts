// Same rules as SQL normalize_phone: Indian mobile -> '91' + 10 digits, else null.
export function normalizeIndianPhone(raw: string): string | null {
  const d = (raw ?? "").replace(/\D/g, "");
  if (/^[6-9]\d{9}$/.test(d)) return `91${d}`;
  if (/^0[6-9]\d{9}$/.test(d)) return `91${d.slice(1)}`;
  if (/^91[6-9]\d{9}$/.test(d)) return d;
  return null;
}
