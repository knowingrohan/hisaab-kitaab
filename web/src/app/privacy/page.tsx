export const metadata = { title: "Santhe Ledger privacy policy" };

const SECTIONS: [string, string][] = [
  ["Who we are", "Santhe Ledger is run by Santhe Fresh to keep its customer ledger. It is used by the business owner and staff."],
  ["What we store", "Staff names and mobile numbers. Customer names, mobile numbers, flat numbers and societies. Entries, payments, balances and bills, and who recorded or changed them."],
  ["Why", "To sign staff in, keep the ledger accurate, send bills and reminders, and record payments. We do not show ads or sell data."],
  ["Who processes it", "Supabase hosts the database. Meta (WhatsApp) or an SMS provider delivers login codes and bills. Zoho Payments handles online payments. Card and bank details are never stored in the app."],
  ["On your device", "Your sign-in session is stored in encrypted storage. Fingerprint or face unlock is checked by your phone; the app never receives your biometrics."],
  ["Security and retention", "Data is encrypted in transit and access depends on your role. Records are kept while the business needs them for its accounts."],
  ["Your choices", "To see, correct or delete your data, email santhefresh@gmail.com. We may keep records that the law requires."],
];

export default function Privacy() {
  return (
    <main className="mx-auto max-w-2xl px-4 py-10">
      <h1 className="text-2xl font-bold">Santhe Ledger privacy policy</h1>
      <p className="mt-1 text-sm">Last updated 16 December 2026</p>
      {SECTIONS.map(([title, body]) => (
        <section key={title} className="mt-6">
          <h2 className="font-semibold">{title}</h2>
          <p className="mt-1">{body}</p>
        </section>
      ))}
    </main>
  );
}
