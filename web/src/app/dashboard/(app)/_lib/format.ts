export function formatRupees(amount: number) {
  return `₹${Math.round(amount).toLocaleString("en-IN")}`;
}

export function formatDate(value: string) {
  return new Intl.DateTimeFormat("en-IN", {
    day: "2-digit",
    month: "short",
    year: "numeric",
  }).format(new Date(`${value}T00:00:00`));
}

export function todayIsoDate(now = new Date()) {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Kolkata",
    year: "numeric",
    month: "2-digit",
    day: "2-digit",
  }).format(now);
}

export function csvCell(value: string) {
  // Spreadsheet formula evaluation can happen even inside CSV quotes.
  const prefix = /^\s*[=+@-]/.test(value) ? "'" : "";
  return `"${prefix}${value.replaceAll('"', '""')}"`;
}
