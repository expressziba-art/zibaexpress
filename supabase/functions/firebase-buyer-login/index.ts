import { createClient } from 'npm:@supabase/supabase-js@2';
import { createRemoteJWKSet, jwtVerify } from 'npm:jose@5';
import { verifiedPhone } from '../verify-firebase-phone/claims.ts';

const keys = createRemoteJWKSet(new URL('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'));
const headers = {'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'authorization, apikey, content-type, x-client-info','Access-Control-Allow-Methods':'POST, OPTIONS','Cache-Control':'no-store','Content-Type':'application/json'};
const reply = (status:number, data:unknown) => new Response(JSON.stringify(data), {status, headers});

Deno.serve(async req => {
  if (req.method === 'OPTIONS') return new Response(null,{headers});
  if (req.method !== 'POST') return reply(405,{error:'method'});
  try {
    const {idToken, mode, name, password} = await req.json();
    if (typeof idToken !== 'string' || idToken.length > 12000 || !['signin','signup','reset_password'].includes(mode)) return reply(400,{error:'invalid_request'});
    if ((mode === 'reset_password' || (mode === 'signup' && password !== undefined)) && (typeof password !== 'string' || password.length < 8 || password.length > 128)) return reply(400,{error:'invalid_password'});
    const project = 'zibaexpress';
    const {payload} = await jwtVerify(idToken, keys, {algorithms:['RS256'],issuer:'https://securetoken.google.com/'+project,audience:project});
    const phone = verifiedPhone(payload, Math.floor(Date.now()/1000));
    if (!phone) return reply(401,{error:'verify_again'});
    const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {auth:{persistSession:false,autoRefreshToken:false}});
    const lookup = () => admin.rpc('firebase_buyer_identity',{p_phone:phone}).maybeSingle<{id:string,email:string,eligible:boolean}>();
    let {data: buyer, error} = await lookup();
    if (error) return reply(503,{error:'unavailable'});
    if (!buyer) {
      if (mode !== 'signup') return reply(404,{error:'register_first'});
      if (typeof name !== 'string' || name.trim().length < 2 || name.length > 150) return reply(400,{error:'invalid_name'});
      // Internal, non-deliverable email enables a one-use Supabase session exchange.
      // A random identifier avoids leaking the phone number or claiming a real mailbox.
      const {error: createError} = await admin.auth.admin.createUser({phone, phone_confirm:true, ...(password ? {password} : {}),
        email:crypto.randomUUID()+'@phone.invalid',email_confirm:true,user_metadata:{full_name:name.trim()}});
      const checked = await lookup();
      if (checked.error || !checked.data) return reply(createError ? 409 : 503,{error:'unavailable'});
      buyer = checked.data;
    }
    if (!buyer.eligible || !buyer.email) return reply(403,{error:'use_original_signin'});
    if (mode === 'reset_password') {
      const {error: passwordError} = await admin.auth.admin.updateUserById(buyer.id, {password});
      if (passwordError) return reply(400,{error:'password_update_failed'});
    }
    const {data:link,error:linkError} = await admin.auth.admin.generateLink({type:'magiclink',email:buyer.email});
    if (linkError || link.user?.id !== buyer.id || !link.properties?.hashed_token) return reply(503,{error:'unavailable'});
    return reply(200,{token_hash:link.properties.hashed_token});
  } catch { return reply(401,{error:'verify_again'}); }
});
