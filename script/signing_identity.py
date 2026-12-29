"""Resolve the installed app's code signing identity without matching its name."""
import hashlib
from pathlib import Path
import re
import subprocess
import sys
import tempfile


def installed_identity(app):
    # codesign0 is the leaf certificate, not an intermediate or the root.
    # Use a private working directory so stale files cannot influence selection.
    with tempfile.TemporaryDirectory() as directory:
        result = subprocess.run(
            ['/usr/bin/codesign', '-d', '--verbose=4', '--extract-certificates', str(app.absolute())],
            cwd=directory, capture_output=True, text=True)
        if result.returncode:
            raise SystemExit('无法读取旧版签名，旧版未修改。\n' + result.stderr)
        if 'Signature=adhoc' in result.stderr.splitlines():
            return '-'
        leaf = Path(directory) / 'codesign0'
        if not leaf.is_file() or not leaf.stat().st_size:
            raise SystemExit('无法提取旧版的签名证书，旧版未修改。')
        # codesign -s accepts the full SHA-1 identifier used by security find-identity.
        fingerprint = hashlib.sha1(leaf.read_bytes()).hexdigest().upper()

    identities = subprocess.run(
        ['/usr/bin/security', 'find-identity', '-v', '-p', 'codesigning'],
        capture_output=True, text=True, check=True)
    if not re.search(r'\b' + fingerprint + r'\b', identities.stdout, re.IGNORECASE):
        raise SystemExit('钥匙串中没有旧版对应的有效签名身份（指纹末 8 位 ' + fingerprint[-8:] +
                         '）。请确认原证书有效，且包含对应私钥。旧版未修改。')
    return fingerprint


if __name__ == '__main__':
    print(installed_identity(Path(sys.argv[1])))
