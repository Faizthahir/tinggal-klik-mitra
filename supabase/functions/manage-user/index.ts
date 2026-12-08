import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

Deno.serve(async (req)=>{
 try {
  const userClient=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_ANON_KEY')!,{global:{headers:{Authorization:req.headers.get('Authorization')??''}}});
  const {data:{user}}=await userClient.auth.getUser(); if(!user)return new Response('unauthorized',{status:401});
  const admin=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
  const {data:actor}=await admin.from('profiles').select('is_super_admin,role').eq('id',user.id).single();
  if(actor?.role!=='admin'||!actor.is_super_admin)return new Response('forbidden',{status:403});
  const {user_id,role,is_blocked}=await req.json();
  if(role!==undefined&&!['user','owner','admin'].includes(role))return new Response('invalid role',{status:400});
  const changes:Record<string,unknown>={}; if(role!==undefined)changes.role=role; if(is_blocked!==undefined)changes.is_blocked=Boolean(is_blocked);
  const {error}=await admin.from('profiles').update(changes).eq('id',user_id); if(error)throw error;
  return Response.json({ok:true});
 }catch(_){return new Response('request gagal',{status:400});}
});
