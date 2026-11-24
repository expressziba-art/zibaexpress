import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
const source=await readFile(new URL('../supabase/functions/send-seller-updates/index.ts',import.meta.url),'utf8');
function harness({inactive=false,read=false,fail=false}={}){
 let run;const calls=[];
 const env={ORDER_PUSH_WORKER_SECRET:'test',SUPABASE_URL:'https://db',SUPABASE_SERVICE_ROLE_KEY:'server',FIREBASE_SERVICE_ACCOUNT:'{"project_id":"project"}'};
 const fetch=async(url,options={})=>{
  calls.push([url,options.body&&JSON.parse(options.body)]);
  if(url.includes('claim_seller_push_batch'))return Response.json([{id:'job',notification_id:'note',attempts:1}]);
  if(url.includes('/seller_notifications?'))return Response.json([{id:'note',seller_id:'seller',kind:'order',target_id:'order',title:'New order',read_at:read?'now':null}]);
  if(url.includes('/seller_applications?'))return Response.json([{status:inactive?'suspended':'approved'}]);
  if(url.includes('/seller_push_devices?'))return Response.json([{token:'seller-device',locale:'ar'}]);
  if(url.includes('fcm.googleapis.com'))return Response.json({}, {status:fail?503:200});
  return Response.json([]);
 };
 new Function('Deno','fetch',source.replace('const bearer=await accessToken(account);',"const bearer='test';"))({env:{get:n=>env[n]},serve:f=>run=f},fetch);
 return {calls,run:()=>run(new Request('https://worker',{method:'POST',headers:{'x-worker-secret':'test'}}))};
}
test('seller push targets seller device and exact notification',async()=>{
 const h=harness();assert.equal((await h.run()).status,200);
 const send=h.calls.find(([u])=>u.includes('fcm.googleapis.com'))[1].message;
 assert.equal(send.token,'seller-device');assert.equal(send.data.target_id,'order');assert.equal(send.data.notification_id,'note');assert.equal(send.notification.body,'طلب جديد');
 assert.ok(h.calls.some(([u,b])=>u.includes('seller_push_outbox?')&&b.sent_at));
});
test('read notifications and suspended stores never push',async()=>{
 for(const options of [{read:true},{inactive:true}]){const h=harness(options);await h.run();assert.ok(!h.calls.some(([u])=>u.includes('fcm.googleapis.com')));}
});
test('provider failure schedules retry without marking sent',async()=>{
 const h=harness({fail:true});await h.run();const update=h.calls.filter(([u])=>u.includes('seller_push_outbox?')).at(-1)[1];assert.ok(update.available_at);assert.equal(update.sent_at,undefined);
});
