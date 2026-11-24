// Keep gateway JWT verification enabled and require the dedicated worker secret below.
const env=(name)=>{const value=Deno.env.get(name);if(!value)throw new Error(`Missing ${name}`);return value;};
const encode=(bytes)=>btoa(String.fromCharCode(...bytes)).replace(/=/g,'').replace(/\+/g,'-').replace(/\//g,'_');
const json64=(value)=>encode(new TextEncoder().encode(JSON.stringify(value)));
async function accessToken(account){
 const now=Math.floor(Date.now()/1000);
 const unsigned=`${json64({alg:'RS256',typ:'JWT'})}.${json64({iss:account.client_email,scope:'https://www.googleapis.com/auth/firebase.messaging',aud:'https://oauth2.googleapis.com/token',iat:now,exp:now+3600})}`;
 const pem=account.private_key.replace(/-----[^-]+-----/g,'').replace(/\s/g,'');
 const key=await crypto.subtle.importKey('pkcs8',Uint8Array.from(atob(pem),c=>c.charCodeAt(0)),{name:'RSASSA-PKCS1-v1_5',hash:'SHA-256'},false,['sign']);
 const signature=await crypto.subtle.sign('RSASSA-PKCS1-v1_5',key,new TextEncoder().encode(unsigned));
 const response=await fetch('https://oauth2.googleapis.com/token',{method:'POST',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion:`${unsigned}.${encode(new Uint8Array(signature))}`}),signal:AbortSignal.timeout(15000)});
 if(!response.ok)throw new Error('Firebase authorization unavailable');return (await response.json()).access_token;
}
const sellerLabels={
'New order':['New order','طلب جديد','داواکاریی نوێ'],
'Order updated':['Order updated','تم تحديث الطلب','داواکاری نوێکرایەوە'],
'Product approved':['Product approved','تمت الموافقة على المنتج','کاڵا پەسەندکرا'],
'Product needs changes':['Product needs changes','المنتج يحتاج تعديلات','کاڵا پێویستی بە گۆڕانکارییە'],
'New product question':['New product question','سؤال جديد عن منتج','پرسیاری نوێ دەربارەی کاڵا']};
Deno.serve(async(request)=>{
 // No caller-supplied recipient, token or payload is accepted.
 const expected=Deno.env.get('ORDER_PUSH_WORKER_SECRET');
 if(!expected||request.headers.get('x-worker-secret')!==expected)return new Response('Unauthorized',{status:401});
 if(request.method!=='POST')return new Response('Method not allowed',{status:405});
 try{
  const base=env('SUPABASE_URL')+'/rest/v1/';const service=env('SUPABASE_SERVICE_ROLE_KEY');
  const db=async(path,method='GET',body=null)=>{
   const result=await fetch(base+path,{method,headers:{apikey:service,Authorization:`Bearer ${service}`,'Content-Type':'application/json',Prefer:'return=representation'},body:body===null?undefined:JSON.stringify(body),signal:AbortSignal.timeout(15000)});
   if(!result.ok)throw new Error('Order update storage unavailable');return result.status===204?null:result.json();
  };
  const account=JSON.parse(env('FIREBASE_SERVICE_ACCOUNT'));
  const bearer=await accessToken(account);
  const jobs=await db('rpc/claim_seller_push_batch','POST',{});let delivered=0;
  for(const job of jobs){
   try{
    const [note]=await db(`seller_notifications?id=eq.${job.notification_id}&select=*`);
    const [shop]=await db(`seller_applications?user_id=eq.${note.seller_id}&select=status`);
    if(note.read_at || shop?.status!=='approved'){await db(`seller_push_outbox?id=eq.${job.id}`,'PATCH',{sent_at:new Date().toISOString(),last_error:'Read or store inactive'});continue;}
    const devices=await db(`seller_push_devices?seller_id=eq.${note.seller_id}&select=token,locale`);
    for(const device of devices){
     const result=await fetch(`https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,{method:'POST',headers:{Authorization:`Bearer ${bearer}`,'Content-Type':'application/json'},signal:AbortSignal.timeout(15000),body:JSON.stringify({message:{token:device.token,notification:{title:'ZibaExpress Sellers',body:(sellerLabels[note.title]??[note.title,note.title,note.title])[Math.max(0,['en','ar','ckb'].indexOf(device.locale))]},data:{notification_id:note.id,kind:note.kind,target_id:note.target_id},android:{priority:'high',ttl:'86400s',notification:{tag:note.id}}}})});
     if(!result.ok){
      const failure=await result.json().catch(()=>({}));
      const unregistered=failure.error?.details?.some(detail=>detail.errorCode==='UNREGISTERED');
      if(unregistered){await db(`seller_push_devices?token=eq.${encodeURIComponent(device.token)}`,'DELETE');continue;}
      throw new Error(`Push provider HTTP ${result.status}`);
     }
    }
    await db(`seller_push_outbox?id=eq.${job.id}`,'PATCH',{sent_at:new Date().toISOString(),last_error:null});delivered++;
   }catch(error){await db(`seller_push_outbox?id=eq.${job.id}`,'PATCH',{last_error:String(error.message).slice(0,120),available_at:new Date(Date.now()+Math.min(3600,60*2**job.attempts)*1000).toISOString()});}
  }
  return Response.json({processed:jobs.length,delivered});
 }catch(_){return new Response('Order update worker unavailable',{status:503});}
});
