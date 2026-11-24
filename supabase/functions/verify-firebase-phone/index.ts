import { createClient } from 'npm:@supabase/supabase-js@2';
import { createRemoteJWKSet, jwtVerify } from 'npm:jose@5';
import { verifiedPhone } from './claims.ts';

const keys = createRemoteJWKSet(new URL('https://www.googleapis.com/service_accounts/v1/jwk/securetoken@system.gserviceaccount.com'));
const cors = {'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info', 'Access-Control-Allow-Methods': 'POST, OPTIONS'};
const reply = (status: number, body: unknown) => new Response(JSON.stringify(body), {status, headers: {...cors, 'Content-Type': 'application/json'}});
Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', {headers: cors});
  if (request.method !== 'POST') return reply(405, {error: 'Method not allowed'});
  try {
    const admin = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, {auth: {persistSession: false}});
    const bearer = request.headers.get('Authorization')?.replace(/^Bearer /i, '');
    if (!bearer) return reply(401, {error: 'Sign in first'});
    const {data: {user}, error} = await admin.auth.getUser(bearer);
    if (error || !user) return reply(401, {error: 'Sign in first'});
    const {idToken} = await request.json();
    if (typeof idToken !== 'string' || idToken.length > 12000) return reply(400, {error: 'Invalid verification'});
    const project = 'zibaexpress';
    const {payload} = await jwtVerify(idToken, keys, {
      algorithms: ['RS256'], issuer: `https://securetoken.google.com/${project}`, audience: project,
    });
    const now = Math.floor(Date.now() / 1000);
    const phone = verifiedPhone(payload, now);
    if (!phone) {
      return reply(403, {error: 'A recent phone verification is required'});
    }
    // Supabase enforces phone uniqueness; never accept an owner or phone from the caller.
    const {error: updateError} = await admin.auth.admin.updateUserById(user.id, {
      phone, phone_confirm: true,
    });
    if (updateError) return reply(409, {error: 'This phone could not be linked to your account'});
    return reply(200, {verified: true});
  } catch {
    return reply(400, {error: 'Phone verification failed. Request a new code and try again.'});
  }
});
