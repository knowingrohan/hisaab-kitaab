import { formatRupees } from "../_lib/format";

export function StatCard({
  label,
  value,
  tone = "neutral",
}: {
  label: string;
  value: string | number;
  tone?: "neutral" | "gave" | "got" | "warn";
}) {
  const color =
    tone === "gave"
      ? "text-[#C0392B]"
      : tone === "got"
        ? "text-[#16A34A]"
        : tone === "warn"
          ? "text-[#B45309]"
          : "text-[#1A1C1C]";

  return (
    <div className="rounded-lg border border-[#E2E4E9] bg-white p-4">
      <p className="text-sm text-[#5D5F5F]">{label}</p>
      <p className={`mt-1 text-2xl font-semibold ${color}`}>
        {typeof value === "number" ? formatRupees(value) : value}
      </p>
    </div>
  );
}
