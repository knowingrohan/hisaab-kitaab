import type { Metadata } from "next";

// In a layout, not the page, so the not-found screen gets it too instead of the public site's.
export const metadata: Metadata = {
  title: "Your bill | Santhe Ledger",
  description: "View and pay your bill.",
  robots: { index: false, follow: false },
};

export default function BillLayout({ children }: { children: React.ReactNode }) {
  return children;
}
