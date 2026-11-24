// Call only after signature, issuer, audience and expiry verification.
export function verifiedPhone(payload: Record<string, unknown>, now: number): string | null {
  const firebase = payload.firebase as {sign_in_provider?: string} | undefined;
  if (typeof payload.sub !== 'string' || payload.sub.length === 0 ||
      firebase?.sign_in_provider !== 'phone' ||
      typeof payload.auth_time !== 'number' || now - payload.auth_time > 300 ||
      payload.auth_time > now + 30 || typeof payload.phone_number !== 'string' ||
      !/^\+[1-9]\d{7,14}$/.test(payload.phone_number)) return null;
  return payload.phone_number;
}
