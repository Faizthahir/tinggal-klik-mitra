import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const cors = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type' };
Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: cors });
  try {
    const url = Deno.env.get('SUPABASE_URL')!;
    const anon = Deno.env.get('SUPABASE_ANON_KEY')!;
    const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
    const midtransServer = Deno.env.get('MIDTRANS_SERVER_KEY')!;
    const userClient = createClient(url, anon, { global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } } });
    const { data: auth, error: authError } = await userClient.auth.getUser();
    if (authError || !auth.user) return Response.json({ error: 'unauthorized' }, { status: 401, headers: cors });
    const { booking_id, invoice_id } = await req.json();
    const admin = createClient(url, service);
    let referenceId:string; let totalAmount:number; let ownerId:string|null=null; let paymentBookingId:string|null=null; let paymentInvoiceId:string|null=null;
    if (invoice_id) {
      const {data:invoice,error}=await admin.from('invoices').select('id,user_id,owner_id,total,paid_amount,status').eq('id',invoice_id).single();
      if(error||invoice.user_id!==auth.user.id||['lunas','dibatalkan'].includes(invoice.status))return Response.json({error:'invoice tidak dapat dibayar'},{status:403,headers:cors});
      const {data:pending}=await admin.from('payments').select('id').eq('invoice_id',invoice.id).eq('status','pending').limit(1);
      if(pending?.length)return Response.json({error:'pembayaran tagihan ini sedang diproses'},{status:409,headers:cors});
      referenceId=invoice.id; totalAmount=Number(invoice.total)-Number(invoice.paid_amount); ownerId=invoice.owner_id; paymentInvoiceId=invoice.id;
    } else {
      const { data: booking, error } = await admin.from('bookings').select('id,user_id,owner_id,total_amount,status').eq('id', booking_id).single();
      if (error || booking.user_id !== auth.user.id || !['dikonfirmasi','menunggu_pembayaran'].includes(booking.status)) return Response.json({ error: 'booking tidak dapat dibayar' }, { status: 403, headers: cors });
      const {data:pending}=await admin.from('payments').select('id').eq('booking_id',booking.id).eq('status','pending').limit(1);
      if(pending?.length)return Response.json({error:'pembayaran booking ini sedang diproses'},{status:409,headers:cors});
      referenceId=booking.id; totalAmount=Number(booking.total_amount); ownerId=booking.owner_id; paymentBookingId=booking.id;
    }
    if(totalAmount<=0)return Response.json({error:'nominal tidak valid'},{status:400,headers:cors});
    const orderId = `tkm-${referenceId}-${crypto.randomUUID()}`;
    const response = await fetch(`${Deno.env.get('MIDTRANS_BASE_URL') ?? 'https://app.sandbox.midtrans.com'}/snap/v1/transactions`, {
      method: 'POST', headers: { 'Content-Type': 'application/json', Authorization: `Basic ${btoa(`${midtransServer}:`)}` },
      body: JSON.stringify({ transaction_details: { order_id: orderId, gross_amount: totalAmount }, customer_details: { email: auth.user.email }, callbacks: { finish: Deno.env.get('APP_PAYMENT_RETURN_URL')! } }),
    });
    const snap = await response.json();
    if (!response.ok) return Response.json({ error: 'gateway rejected request' }, { status: 502, headers: cors });
    await admin.from('payments').insert({ booking_id: paymentBookingId, invoice_id:paymentInvoiceId, owner_id:ownerId, payer_id: auth.user.id, amount: totalAmount, method: 'midtrans', status: 'pending', gateway_transaction_id: orderId });
    if(paymentBookingId) await admin.from('bookings').update({status:'menunggu_pembayaran'}).eq('id',paymentBookingId).in('status',['dikonfirmasi','menunggu_pembayaran']);
    return Response.json({ redirect_url: snap.redirect_url, token: snap.token }, { headers: cors });
  } catch (_error) { return Response.json({ error: 'request gagal' }, { status: 400, headers: cors }); }
});
