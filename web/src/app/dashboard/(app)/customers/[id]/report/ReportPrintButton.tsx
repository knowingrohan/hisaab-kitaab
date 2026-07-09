"use client";

export function ReportPrintButton() {
  return (
    <button
      onClick={() => window.print()}
      className="inline-flex min-h-11 items-center justify-center rounded-lg bg-[#003886] px-4 text-sm font-semibold text-white hover:bg-[#002560] print:hidden"
    >
      Print or save PDF
    </button>
  );
}
