"""Prepare an isolated CI checkout for free-account device testing; no signing keys."""
import base64
import json
import os
from pathlib import Path
import plistlib
import re

app = os.environ['APP_DIR']
expected = {'mobile': 'com.zibaexpress.zibaexpress', 'seller': 'com.zibaexpress.zibaexpressSellers'}
assert app in expected and os.environ['BUNDLE_ID'] == expected[app], 'Unexpected app/bundle'
root = Path(app)
url = os.environ.get('SUPABASE_URL', '')
key = os.environ.get('SUPABASE_PUBLISHABLE_KEY', '')
assert url.startswith('https://') and key, 'Set Supabase HTTPS URL and public client key'
assert not key.startswith('sb_secret_'), 'Server credentials must never be embedded'
if key.count('.') == 2:
    payload = key.split('.')[1]
    assert json.loads(base64.urlsafe_b64decode(payload + '=' * (-len(payload) % 4))).get('role') == 'anon'
else:
    assert key.startswith('sb_publishable_'), 'Expected a publishable client key'
project = root / 'ios/Runner.xcodeproj/project.pbxproj'
source = project.read_text()
assert f'PRODUCT_BUNDLE_IDENTIFIER = {expected[app]};' in source
plist_path = root / 'ios/Runner/Info.plist'
info = plistlib.loads(plist_path.read_bytes())
info.pop('UIBackgroundModes', None)
info['FirebaseMessagingAutoInitEnabled'] = False
firebase_raw = os.environ.get('GOOGLE_SERVICE_INFO_PLIST_BASE64', '')
if firebase_raw:
    raw = base64.b64decode(firebase_raw, validate=True)
    firebase = plistlib.loads(raw)
    assert firebase.get('BUNDLE_ID') == expected[app], 'Firebase bundle mismatch'
    assert ':ios:' in firebase.get('GOOGLE_APP_ID', ''), 'An iOS Firebase plist is required'
    for field in ('API_KEY', 'PROJECT_ID', 'GCM_SENDER_ID'):
        assert firebase.get(field), f'Firebase plist missing {field}'
    (root / 'ios/Runner/GoogleService-Info.plist').write_bytes(raw)
    schemes = ['app-' + firebase['GOOGLE_APP_ID'].replace(':', '-')]
    if firebase.get('REVERSED_CLIENT_ID'):
        schemes.append(firebase['REVERSED_CLIENT_ID'])
    info.setdefault('CFBundleURLTypes', []).append({'CFBundleURLSchemes': schemes})
else:
    # Remove only the optional resource references, rather than bundle fake Firebase values.
    source = '\n'.join(line for line in source.splitlines() if 'GoogleService-Info.plist' not in line) + '\n'
source = re.sub(r'CODE_SIGN_ENTITLEMENTS = [^;]+;', 'CODE_SIGN_ENTITLEMENTS = "";\n                CODE_SIGNING_ALLOWED = NO;\n                CODE_SIGNING_REQUIRED = NO;', source)
project.write_text(source)
plist_path.write_bytes(plistlib.dumps(info, sort_keys=False))
entitlements = root / 'ios/Runner/Runner.entitlements'
entitlements.write_bytes(plistlib.dumps({}))
assert not list((root / 'ios').rglob('*.appex')), 'Review extensions before free signing'
(root / 'config').mkdir(exist_ok=True)
(root / 'config/ci.ios.json').write_text(json.dumps({
    'SUPABASE_URL': url, 'SUPABASE_PUBLISHABLE_KEY': key,
    'IOS_FREE_DEVICE_TESTING': True, 'IOS_FIREBASE_AVAILABLE': bool(firebase_raw),
}))
print(f'Prepared unsigned {app}; Firebase configured: {bool(firebase_raw)}. Push disabled.')
