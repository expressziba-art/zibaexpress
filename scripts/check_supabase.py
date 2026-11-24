"""Read-only hosted connection checks. Never uses a privileged key."""
import base64
import json
from pathlib import Path
import sys
import urllib.error
import urllib.parse
import urllib.request

path = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / 'mobile/config/supabase.local.json'
if not path.exists():
    raise SystemExit('Create mobile/config/supabase.local.json from the example first.')
config = json.loads(path.read_text(encoding='utf-8-sig'))
url = str(config.get('SUPABASE_URL', '')).strip().rstrip('/')
key = str(config.get('SUPABASE_PUBLISHABLE_KEY', '')).strip()
parsed = urllib.parse.urlparse(url)
if parsed.scheme != 'https' or not parsed.hostname or parsed.username or parsed.password or parsed.query or parsed.fragment or parsed.path:
    raise SystemExit('Use the HTTPS Project URL without a path, query or credentials.')
if not key.startswith('sb_publishable_'):
    try:
        parts = key.split('.')
        if len(parts) != 3:
            raise ValueError()
        payload = json.loads(base64.urlsafe_b64decode(parts[1] + '=' * (-len(parts[1]) % 4)))
        if payload.get('role') != 'anon':
            raise ValueError()
    except Exception:
        raise SystemExit('Use a publishable or legacy anon key, never a secret or service-role key.')

checks = [('Authentication', '/auth/v1/settings', None), ('Public catalog tables', '/rest/v1/categories?select=id&limit=1', None), ('Catalog function', '/rest/v1/rpc/catalog', b'{}')]
for label, endpoint, body in checks:
    request = urllib.request.Request(url + endpoint, data=body, headers={'apikey': key, 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            response.read()
            print(f'{label}: passed (HTTP {response.status})')
    except urllib.error.HTTPError as error:
        raise SystemExit(f'{label}: failed (HTTP {error.code}). Check the public key and run the schema setup SQL.')
    except urllib.error.URLError:
        raise SystemExit(f'{label}: connection failed. Check the Project URL and network access.')
print('Public connection checks passed. Sign-in and customer ownership checks still require live end-to-end testing.')
