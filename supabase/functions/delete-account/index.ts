import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

Deno.serve(async (req) => {
  try {
    const userClient=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_ANON_KEY')!,{global:{headers:{Authorization:req.headers.get('Authorization')??''}}});
    const {data:{user},error}=await userClient.auth.getUser();
    if(error||!user)return new Response('unauthorized',{status:401});
    const admin=createClient(Deno.env.get('SUPABASE_URL')!,Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
    const {count}=await admin.from('tenancies').select('id',{count:'exact',head:true}).eq('user_id',user.id).eq('status','aktif');
    if((count??0)>0)return Response.json({error:'Selesaikan sewa aktif sebelum menghapus akun.'},{status:409});
    const {error:deleteError}=await admin.auth.admin.deleteUser(user.id);
    if(deleteError)throw deleteError;
    return new Response(null,{status:204});
  } catch (_) { return new Response('request gagal',{status:400}); }
});
