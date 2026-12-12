import type { Metadata } from "next";

// Overrides the public site's Santhe Fresh title and description.
export const metadata: Metadata = {
  title: "Santhe Ledger",
  description: "Customer ledger and payment tracking.",
};

export default function DashboardRootLayout({ children }: { children: React.ReactNode }) {
  return children;
}
