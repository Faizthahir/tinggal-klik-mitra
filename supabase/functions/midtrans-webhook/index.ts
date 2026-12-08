import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

async function sha512(value: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-512', new TextEncoder().encode(value));
  return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, '0')).join('');
}
Deno.serve(async (req) => {
  if (req.method !== 'POST') return new Response('method not allowed', { status: 405 });
  try {
    const body = await req.json();
    const expected = await sha512(`${body.order_id}${body.status_code}${body.gross_amount}${Deno.env.get('MIDTRANS_SERVER_KEY')}`);
    if (expected !== body.signature_key) return new Response('invalid signature', { status: 401 });
    const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
    const successful = ['capture','settlement'].includes(body.transaction_status);
    const state = successful ? 'paid' : ['deny','cancel','expire'].includes(body.transaction_status) ? 'failed' : 'pending';
    const { data: payment } = await admin.from('payments').update({ status: state, paid_at: successful ? new Date().toISOString() : null }).eq('gateway_transaction_id', body.order_id).eq('status','pending').select('id,booking_id,invoice_id,payer_id,owner_id,amount').maybeSingle();
    // A duplicate webhook is an acknowledged no-op, so an invoice can never be credited twice.
    if (!payment) {
      const { data: prior } = await admin.from('payments').select('id').eq('gateway_transaction_id',body.order_id).maybeSingle();
      return prior ? new Response('already processed', { status: 200 }) : new Response('unknown transaction', { status: 404 });
    }
    if (successful && payment.invoice_id) {
      const { data: invoice } = await admin.from('invoices').select('paid_amount,total,user_id,owner_id').eq('id', payment.invoice_id).single();
      const paid = Number(invoice.paid_amount) + Number(payment.amount);
      await admin.from('invoices').update({ paid_amount: paid, status: paid >= Number(invoice.total) ? 'lunas' : 'sebagian' }).eq('id', payment.invoice_id);
    }
    if (successful && payment.booking_id) await admin.from('bookings').update({ status: 'aktif' }).eq('id', payment.booking_id).eq('status', 'menunggu_pembayaran');
    return new Response('ok', { status: 200 });
  } catch (_) { return new Response('invalid payload', { status: 400 }); }
});
