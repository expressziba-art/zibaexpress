"""Inspect the actual ZIP contents, executable mode and Mach-O ARM64 header."""
import plistlib
import stat
import struct
import sys
import zipfile

def validate(path, bundle):
    with zipfile.ZipFile(path) as archive:
        assert archive.testzip() is None, 'Corrupt IPA'
        names = archive.namelist()
        assert all(n.startswith('Payload/') and '..' not in n.split('/') for n in names)
        apps = {n.split('/')[1] for n in names if len(n.split('/')) > 1 and n.split('/')[1].endswith('.app')}
        assert len(apps) == 1, 'Expected exactly one application'
        prefix = 'Payload/' + apps.pop() + '/'
        info = plistlib.loads(archive.read(prefix + 'Info.plist'))
        assert info['CFBundleIdentifier'] == bundle
        assert info['DTPlatformName'] == 'iphoneos'
        exe = info['CFBundleExecutable']
        assert '/' not in exe and exe not in ('', '.', '..')
        entry = archive.getinfo(prefix + exe)
        assert (entry.external_attr >> 16) & stat.S_IXUSR, 'Executable mode lost'
        binary = archive.read(entry)
        assert binary[:4] == b'\xcf\xfa\xed\xfe', 'Expected thin 64-bit Mach-O device executable'
        assert struct.unpack_from('<I', binary, 4)[0] == 0x0100000c, 'Expected ARM64'
        assert any(n.startswith(prefix + 'Frameworks/') for n in names), 'Missing Flutter frameworks'
        assert not any(n.endswith('embedded.mobileprovision') for n in names)
    print('Validated unsigned ARM64 IPA:', path)

if __name__ == '__main__':
    validate(sys.argv[1], sys.argv[2])
