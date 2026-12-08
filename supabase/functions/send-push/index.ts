import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

Deno.serve(async (req) => {
  const auth = req.headers.get('Authorization');
  if (auth !== `Bearer ${Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')}`) return new Response('unauthorized', { status: 401 });
  try {
    const { user_id, title, body, data = {} } = await req.json();
    const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!);
    const { data: tokens } = await admin.from('device_tokens').select('token').eq('user_id',user_id);
    await admin.from('notifications').insert({user_id,title,body,data});
    const fcmToken = Deno.env.get('FCM_ACCESS_TOKEN'); const project = Deno.env.get('FCM_PROJECT_ID');
    if (fcmToken && project) for (const item of tokens ?? []) {
      await fetch(`https://fcm.googleapis.com/v1/projects/${project}/messages:send`,{method:'POST',headers:{Authorization:`Bearer ${fcmToken}`,'Content-Type':'application/json'},body:JSON.stringify({message:{token:item.token,notification:{title,body},data}})});
    }
    return Response.json({sent:tokens?.length??0});
  } catch (_) { return new Response('invalid payload',{status:400}); }
});
