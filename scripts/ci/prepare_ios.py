"""Prepare only client-side configuration. Never print values or accept server keys."""
import base64
import json
import os
import pathlib
import plistlib
import sys

app = os.environ['APP_DIR']
bundle = os.environ['BUNDLE_ID']
root = pathlib.Path(app)
required = ['GOOGLE_SERVICE_INFO_PLIST_BASE64', 'SUPABASE_URL', 'SUPABASE_PUBLISHABLE_KEY', 'APP_STORE_APPLE_ID']
for name in required:
    if not os.environ.get(name):
        sys.exit(f'Missing Codemagic variable: {name}')
key = os.environ['SUPABASE_PUBLISHABLE_KEY']
if key.startswith('sb_secret_'):
    sys.exit('Use the public client key, never a secret Supabase key')
if key.count('.') == 2:
    payload = key.split('.')[1]
    claims = json.loads(base64.urlsafe_b64decode(payload + '=' * (-len(payload) % 4)))
    if claims.get('role') != 'anon':
        sys.exit('Only an anon/public Supabase key may be embedded')
if not os.environ['SUPABASE_URL'].startswith('https://'):
    sys.exit('SUPABASE_URL must be HTTPS')
raw = base64.b64decode(os.environ['GOOGLE_SERVICE_INFO_PLIST_BASE64'], validate=True)
firebase = plistlib.loads(raw)
if firebase.get('BUNDLE_ID') != bundle or ':ios:' not in firebase.get('GOOGLE_APP_ID', ''):
    sys.exit('Firebase plist is not the matching iOS application')
for name in ['API_KEY','GOOGLE_APP_ID','GCM_SENDER_ID','PROJECT_ID']:
    if not firebase.get(name): sys.exit(f'Firebase plist lacks {name}')
(root/'ios/Runner/GoogleService-Info.plist').write_bytes(raw)
plist_path = root/'ios/Runner/Info.plist'
info = plistlib.loads(plist_path.read_bytes())
# Firebase phone-auth reCAPTCHA callback (Google client scheme where available).
schemes = ['app-' + firebase['GOOGLE_APP_ID'].replace(':', '-')]
if firebase.get('REVERSED_CLIENT_ID'): schemes.append(firebase['REVERSED_CLIENT_ID'])
info.setdefault('CFBundleURLTypes', []).append({'CFBundleURLSchemes': schemes})
# Do not guess export-compliance classification: require owner confirmation.
exempt = os.environ.get('USES_NON_EXEMPT_ENCRYPTION', '')
if exempt not in ('true','false'):
    sys.exit('Set USES_NON_EXEMPT_ENCRYPTION to true/false after Apple export-compliance review')
info['ITSAppUsesNonExemptEncryption'] = exempt == 'true'
plist_path.write_bytes(plistlib.dumps(info, sort_keys=False))
(root/'config').mkdir(exist_ok=True)
(root/'config/ci.ios.json').write_text(json.dumps({
    'SUPABASE_URL': os.environ['SUPABASE_URL'],
    'SUPABASE_PUBLISHABLE_KEY': key,
}), encoding='utf-8')
print(f'Prepared {app} iOS configuration; values not logged.')
