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

export function todayIsoDate() {
  return new Date().toISOString().slice(0, 10);
}

export function buildWhatsAppReminderUrl(input: {
  phone: string;
  name: string;
  businessName: string;
  balance: number;
  upiId?: string | null;
}) {
  const digits = input.phone.replace(/\D/g, "");
  const phone = digits.length === 10 ? `91${digits}` : digits;
  const upiLine = input.upiId ? `\nUPI: ${input.upiId}` : "";
  const message = `Hi ${input.name}, your pending balance with ${input.businessName} is ${formatRupees(input.balance)}.${upiLine}`;
  return `https://wa.me/${phone}?text=${encodeURIComponent(message)}`;
}
