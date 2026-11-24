import { createClient } from 'npm:@supabase/supabase-js@2';
import { createRemoteJWKSet, jwtVerify } from 'npm:jose@5';
// Call only after signature, issuer, audience and expiry verification.
function verifiedPhone(payload: Record<string, unknown>, now: number): string | null {
  const firebase = payload.firebase as {sign_in_provider?: string} | undefined;
  if (typeof payload.sub !== 'string' || payload.sub.length === 0 ||
      firebase?.sign_in_provider !== 'phone' ||
      typeof payload.auth_time !== 'number' || now - payload.auth_time > 300 ||
      payload.auth_time > now + 30 || typeof payload.phone_number !== 'string' ||
      !/^\+[1-9]\d{7,14}$/.test(payload.phone_number)) return null;
  return payload.phone_number;
}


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
