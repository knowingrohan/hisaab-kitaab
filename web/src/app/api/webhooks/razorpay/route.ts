import { createClient } from '@supabase/supabase-js';
import crypto from 'crypto';
import { NextRequest, NextResponse } from 'next/server';

const RAZORPAY_WEBHOOK_SECRET = process.env.RAZORPAY_WEBHOOK_SECRET ?? '';
const SUPABASE_URL = process.env.SUPABASE_URL ?? '';
const SUPABASE_SERVICE_ROLE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY ?? '';

interface RazorpayEvent {
  event: string;
  payload: {
    payment_link: {
      entity: {
        reference_id: string;
        amount: number;
        amount_paid: number;
      };
    };
    payment: {
      entity: {
        id: string;
        amount: number; // paise
      };
    };
  };
}

export async function POST(req: NextRequest) {
  const rawBody = await req.text();
  const signature = req.headers.get('x-razorpay-signature');

  if (!RAZORPAY_WEBHOOK_SECRET) {
    return NextResponse.json({ error: 'WEBHOOK_SECRET_NOT_CONFIGURED' }, { status: 500 });
  }

  if (!signature) {
    return NextResponse.json({ error: 'MISSING_SIGNATURE' }, { status: 400 });
  }

  const expectedSig = crypto
    .createHmac('sha256', RAZORPAY_WEBHOOK_SECRET)
    .update(rawBody)
    .digest('hex');

  if (expectedSig !== signature) {
    return NextResponse.json({ error: 'INVALID_SIGNATURE' }, { status: 401 });
  }

  const event = JSON.parse(rawBody) as RazorpayEvent;

  // Only handle payment_link.paid — acknowledge all other events silently
  if (event.event !== 'payment_link.paid') {
    return NextResponse.json({ ok: true });
  }

  const { reference_id, amount_paid } = event.payload.payment_link.entity;
  const customerId = reference_id;
  const amount = Math.round(amount_paid / 100); // paise → rupees

  if (!customerId || amount <= 0) {
    return NextResponse.json({ error: 'INVALID_PAYLOAD' }, { status: 400 });
  }

  const supabase = createClient(SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY);

  // Use the most recent entry's created_by as the payment creator — the
  // payment was triggered autonomously so we attribute it to the staff member
  // who created the original bill.
  const { data: entry } = await supabase
    .from('entries')
    .select('created_by')
    .eq('customer_id', customerId)
    .order('created_at', { ascending: false })
    .limit(1)
    .maybeSingle();

  if (!entry) {
    return NextResponse.json({ error: 'NO_ENTRIES_FOUND' }, { status: 404 });
  }

  const today = new Date().toISOString().substring(0, 10);

  const { error } = await supabase.from('payments').insert({
    customer_id: customerId,
    amount,
    mode: 'online',
    payment_date: today,
    created_by: entry.created_by,
  });

  if (error) {
    console.error('Supabase insert failed:', error.message);
    return NextResponse.json({ error: error.message }, { status: 500 });
  }

  return NextResponse.json({ ok: true });
}
