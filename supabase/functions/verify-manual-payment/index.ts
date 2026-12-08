import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

Deno.serve(async(req)=>{
 try {
  const client=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_ANON_KEY')!,{global:{headers:{Authorization:req.headers.get('Authorization')??''}}});
  const {data:{user}}=await client.auth.getUser(); if(!user)return new Response('unauthorized',{status:401});
  const admin=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const {payment_id,approve,reason}=await req.json();
  const {data:payment,error}=await client.from('payments').select('id,owner_id,payer_id,invoice_id,amount,status').eq('id',payment_id).single();
  if(error||payment.owner_id!==user.id||payment.status!=='pending')return new Response('forbidden',{status:403});
  if(approve&&payment.invoice_id){const {data:invoice}=await admin.from('invoices').select('total,paid_amount').eq('id',payment.invoice_id).single();if(Number(payment.amount)>Number(invoice.total)-Number(invoice.paid_amount))return Response.json({error:'nominal transfer melebihi sisa tagihan'},{status:409});}
  const {data:updated,error:updateError}=await admin.from('payments').update({status:approve?'paid':'rejected',rejection_reason:approve?null:String(reason??''),paid_at:approve?new Date().toISOString():null}).eq('id',payment.id).eq('status','pending').select('id').maybeSingle();
  if(updateError)throw updateError;
  if(!updated)return Response.json({ok:true,already_processed:true});
  if(approve&&payment.invoice_id){const {data:invoice}=await admin.from('invoices').select('paid_amount,total').eq('id',payment.invoice_id).single();const paid=Number(invoice.paid_amount)+Number(payment.amount);await admin.from('invoices').update({paid_amount:paid,status:paid>=Number(invoice.total)?'lunas':'sebagian'}).eq('id',payment.invoice_id);}
  return Response.json({ok:true});
 }catch(_){return new Response('request gagal',{status:400});}
});
