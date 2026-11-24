import {test} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
const source=await readFile(new URL('../supabase/functions/send-order-updates/index.ts',import.meta.url),'utf8');
function handler(secrets){let run;const mock={env:{get:(name)=>secrets[name]},serve:(callback)=>{run=callback;}};new Function('Deno',source)(mock);return run;}
test('Worker denies missing and incorrect dedicated secrets',async()=>{
 const run=handler({ORDER_PUSH_WORKER_SECRET:'private-worker-secret'});
 assert.equal((await run(new Request('https://worker',{method:'POST'}))).status,401);
 assert.equal((await run(new Request('https://worker',{method:'POST',headers:{'x-worker-secret':'wrong'}}))).status,401);
 assert.equal((await handler({})(new Request('https://worker',{method:'POST',headers:{'x-worker-secret':'anything'}}))).status,401);
});
test('Worker refuses GET and redacts server setup failures',async()=>{
 const run=handler({ORDER_PUSH_WORKER_SECRET:'private-worker-secret'});
 assert.equal((await run(new Request('https://worker',{headers:{'x-worker-secret':'private-worker-secret'}}))).status,405);
 const result=await run(new Request('https://worker',{method:'POST',headers:{'x-worker-secret':'private-worker-secret'},body:JSON.stringify({token:'attacker-token',message:'ignore'})}));
 assert.equal(result.status,503);assert.equal(await result.text(),'Order update worker unavailable');
});

test('Return push labels cover each supported language',()=>{
 const labels=new Function('Deno',source+';return returnLabels;')({serve:()=>{}});
 for(const status of ['approved','rejected','collection_scheduled','received','refunded']) {
  assert.equal(labels[status].length,3);
  assert.ok(labels[status].every(label=>typeof label==='string'&&label.length>0));
 }
});

test('Chat push carries exact conversation without a null order ID',async()=>{
 let run;const calls=[];
 const env={ORDER_PUSH_WORKER_SECRET:'test',SUPABASE_URL:'https://db',SUPABASE_SERVICE_ROLE_KEY:'server',FIREBASE_SERVICE_ACCOUNT:'{"project_id":"project"}'};
 const fetch=async(url,options={})=>{
  calls.push([url,options.body&&JSON.parse(options.body)]);
  if(url.includes('claim_order_push_batch'))return Response.json([{id:'job',notification_id:'note',attempts:1}]);
  if(url.includes('/notifications?'))return Response.json([{id:'note',user_id:'buyer',conversation_id:'thread',order_id:null,event_key:'product_message',title:{en:'New message'},read_at:null}]);
  if(url.includes('/profiles?'))return Response.json([{locale:'en',order_updates:true}]);
  if(url.includes('/push_devices?'))return Response.json([{token:'buyer-device'}]);
  return Response.json([]);
 };
 new Function('Deno','fetch',source.replace('const bearer=await accessToken(account);',"const bearer='test';"))({env:{get:n=>env[n]},serve:f=>run=f},fetch);
 assert.equal((await run(new Request('https://worker',{method:'POST',headers:{'x-worker-secret':'test'}}))).status,200);
 const send=calls.find(([url])=>url.includes('fcm.googleapis.com'))[1].message;
 assert.equal(send.data.conversation_id,'thread');assert.equal(send.data.order_id,undefined);
 assert.equal(send.notification.body,'New message');assert.equal(send.token,'buyer-device');
});
