import { createClient } from 'jsr:@supabase/supabase-js@2';

const AISENSY_PROJECT_ID = Deno.env.get('AISENSY_PROJECT_ID') ?? '';
const AISENSY_API_KEY = Deno.env.get('AISENSY_API_KEY') ?? '';
const RAZORPAY_KEY_ID = Deno.env.get('RAZORPAY_KEY_ID') ?? '';
const RAZORPAY_KEY_SECRET = Deno.env.get('RAZORPAY_KEY_SECRET') ?? '';

const TEMPLATE_ENTRY = 'santhe_transaction_notification';
const TEMPLATE_PAYMENT = 'santhe_payment_receipt';

const ALL_CLEARED_MESSAGE = '🎉 You\'re all clear! No dues remaining. Thank you!';

interface RequestBody {
  customer_id: string;
  transaction_type: 'entry' | 'payment';
  amount: number;
  date: string; // ISO date "2026-05-23"
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') {
    return json({ error: 'METHOD_NOT_ALLOWED' }, 405);
  }

  let body: RequestBody;
  try {
    body = await req.json();
  } catch {
    return json({ error: 'INVALID_JSON' }, 400);
  }

  const { customer_id, transaction_type, amount, date } = body;
  if (!customer_id || !transaction_type || !amount || !date) {
    return json({ error: 'MISSING_FIELDS' }, 400);
  }

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  );

  const { data: customer, error: custErr } = await supabase
    .from('customers')
    .select('name, phone')
    .eq('id', customer_id)
    .single();

  if (custErr || !customer) {
    return json({ error: 'CUSTOMER_NOT_FOUND' }, 404);
  }

  if (!customer.phone) {
    return json({ error: 'NO_PHONE' });
  }

  const formattedPhone = normalisePhone(customer.phone);
  if (!formattedPhone) {
    return json({ error: 'INVALID_PHONE' });
  }

  const [entriesRes, paymentsRes] = await Promise.all([
    supabase
      .from('entries')
      .select('total_amount')
      .eq('customer_id', customer_id),
    supabase
      .from('payments')
      .select('amount')
      .eq('customer_id', customer_id),
  ]);

  const totalEntries = (entriesRes.data ?? []).reduce(
    (s: number, r: { total_amount: number }) => s + r.total_amount,
    0,
  );
  const totalPayments = (paymentsRes.data ?? []).reduce(
    (s: number, r: { amount: number }) => s + r.amount,
    0,
  );
  const balance = totalEntries - totalPayments;
  const formattedDate = formatDate(date);

  let sendResult: { ok: boolean; detail?: string };

  if (transaction_type === 'entry') {
    sendResult = await sendEntryNotification({
      to: formattedPhone,
      customerId: customer_id,
      customerName: customer.name,
      amount,
      date: formattedDate,
      balance,
    });
  } else {
    sendResult = await sendPaymentReceipt({
      to: formattedPhone,
      customerId: customer_id,
      customerName: customer.name,
      amount,
      date: formattedDate,
      balance,
    });
  }

  if (!sendResult.ok) {
    return json({ error: 'AISENSY_FAILED', detail: sendResult.detail });
  }

  return json({ success: true });
});

// ---------------------------------------------------------------------------
// Razorpay payment link generator
// ---------------------------------------------------------------------------

// Creates a Razorpay payment link for the customer's outstanding balance.
// Returns the short_url on success, or null if Razorpay keys are missing or
// the API call fails — callers fall back to a static placeholder text.
async function generateRazorpayLink(params: {
  customerId: string;
  customerName: string;
  phone: string; // digits only, with country code — e.g. "919876543210"
  balanceRupees: number;
}): Promise<string | null> {
  if (!RAZORPAY_KEY_ID || !RAZORPAY_KEY_SECRET) return null;
  if (params.balanceRupees <= 0) return null;

  const credentials = btoa(`${RAZORPAY_KEY_ID}:${RAZORPAY_KEY_SECRET}`);
  try {
    const res = await fetch('https://api.razorpay.com/v1/payment_links', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Authorization': `Basic ${credentials}`,
      },
      body: JSON.stringify({
        amount: params.balanceRupees * 100, // Razorpay requires paise
        currency: 'INR',
        description: 'Santhe Fresh — Laundry Balance',
        reference_id: params.customerId,
        customer: {
          name: params.customerName,
          contact: `+${params.phone}`,
        },
        notify: { sms: false, email: false },
        reminder_enable: false,
      }),
    });

    if (!res.ok) return null;
    const data = await res.json() as { short_url?: string };
    return data.short_url ?? null;
  } catch {
    return null;
  }
}

// ---------------------------------------------------------------------------
// Template senders
// ---------------------------------------------------------------------------

async function buildPaymentFooter(params: {
  customerId: string;
  customerName: string;
  phone: string;
  balance: number;
}): Promise<string> {
  if (params.balance <= 0) return ALL_CLEARED_MESSAGE;

  const url = await generateRazorpayLink({
    customerId: params.customerId,
    customerName: params.customerName,
    phone: params.phone,
    balanceRupees: params.balance,
  });
  return `To clear your remaining balance, pay here: ${url ?? 'https://pay.santhe.in'}`;
}

// Template: santhe_transaction_notification
// Body: Hi {{1}}, *{{2}}* — Rs. {{3}} 📅 {{4}} 💰 *Total Dues: Rs. {{5}}* {{6}} _Santhe Ledger_
async function sendEntryNotification(params: {
  to: string;
  customerId: string;
  customerName: string;
  amount: number;
  date: string;
  balance: number;
}): Promise<{ ok: boolean; detail?: string }> {
  const paymentFooter = params.balance > 0
    ? await buildPaymentFooter({
      customerId: params.customerId,
      customerName: params.customerName,
      phone: params.to,
      balance: params.balance,
    })
    : '';

  return callAiSensy(TEMPLATE_ENTRY, params.to, [
    params.customerName,
    'Entry Added',
    String(params.amount),
    params.date,
    String(params.balance),
    paymentFooter,
  ]);
}

// Template: santhe_payment_receipt
// Body: Hi {{1}}, ✅ *Payment Received* — ₹{{2}} 📅 {{3}} 💰 *Remaining Balance: ₹{{4}}* {{5}} _Santhe Ledger_
async function sendPaymentReceipt(params: {
  to: string;
  customerId: string;
  customerName: string;
  amount: number;
  date: string;
  balance: number;
}): Promise<{ ok: boolean; detail?: string }> {
  const footer = await buildPaymentFooter({
    customerId: params.customerId,
    customerName: params.customerName,
    phone: params.to,
    balance: params.balance,
  });

  return callAiSensy(TEMPLATE_PAYMENT, params.to, [
    params.customerName,
    String(params.amount),
    params.date,
    String(params.balance),
    footer,
  ]);
}

// ---------------------------------------------------------------------------
// Core AiSensy caller
// ---------------------------------------------------------------------------

async function callAiSensy(
  templateName: string,
  to: string,
  parameters: string[],
): Promise<{ ok: boolean; detail?: string }> {
  const payload = {
    to,
    type: 'template',
    recipient_type: 'individual',
    template: {
      name: templateName,
      language: { code: 'en' },
      components: [
        {
          type: 'body',
          parameters: parameters.map((text) => ({ type: 'text', text })),
        },
      ],
    },
  };

  const res = await fetch(
    `https://apis.aisensy.com/project-apis/v1/project/${AISENSY_PROJECT_ID}/messages`,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Accept: 'application/json',
        'X-AiSensy-Project-API-Pwd': AISENSY_API_KEY,
      },
      body: JSON.stringify(payload),
    },
  );

  if (!res.ok) {
    const detail = await res.text().catch(() => res.statusText);
    return { ok: false, detail };
  }

  return { ok: true };
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

function normalisePhone(raw: string): string | null {
  const digits = raw.replace(/\D/g, '');

  if (digits.length === 10) return '91' + digits;
  if (digits.length === 12 && digits.startsWith('91')) return digits;
  if (digits.length === 11 && digits.startsWith('0')) return '91' + digits.slice(1);

  return null;
}

function formatDate(isoDate: string): string {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  const [, m, d] = isoDate.split('-').map(Number);
  return `${d} ${months[m - 1]}`;
}

function json(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}
