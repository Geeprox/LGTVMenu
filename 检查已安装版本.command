#!/bin/bash
set -eu
# Read-only. No Apple events to LG TV, no network access, no app launch.
/usr/bin/python3 - <<'PY'
from pathlib import Path
import hashlib
import json
import plistlib
import subprocess
import sys

if sys.platform != 'darwin':
    sys.exit('请在安装 LG TV 的 Mac 上运行。')

support = Path.home() / 'Library/Application Support/LGTVMenu'
installed = Path('/Applications/LG TV.app')

def read_json(path):
    try:
        return json.loads(path.read_bytes())
    except (ValueError, OSError):
        return {}

def build(path):
    try:
        data = plistlib.loads((path / 'Contents/Info.plist').read_bytes())
        if data.get('CFBundleIdentifier') == 'local.friday.LGTVMenu':
            return str(data.get('CFBundleVersion', '?'))
    except (OSError, ValueError, plistlib.InvalidFileException):
        pass
    return '未知'

def query(args):
    return subprocess.run(args, capture_output=True, text=True).stdout.strip()

diagnostics = read_json(support / 'audio-diagnostics.json')
print('应用程序目录中的 Build', build(installed))
print('最近一次诊断的 Build', diagnostics.get('app_build', '未知'))
receipts = sorted((support / 'install-receipts').glob('*.json'))
if receipts:
    latest = read_json(receipts[-1])
    print('最近一次安装回执的 Build', latest.get('installed_build', '未知'))
    try:
        digest = hashlib.sha256((installed / 'Contents/MacOS/LGTVMenu').read_bytes()).hexdigest()
        print('当前程序与安装回执一致', '是' if digest == latest.get('binary_sha256') else '否')
    except OSError:
        print('无法读取应用程序目录中的可执行文件')
else:
    print('未找到安装回执')

selected = query(['/usr/bin/osascript', '-l', 'JavaScript', '-e',
    'ObjC.import("AppKit"); ObjC.unwrap($.NSWorkspace.sharedWorkspace.URLForApplicationWithBundleIdentifier("local.friday.LGTVMenu").path)'])
if selected.startswith('/'):
    print('macOS 当前默认副本的 Build', build(Path(selected)))
    print('默认副本位于 /Applications/LG TV.app', '是' if Path(selected).resolve() == installed.resolve() else '否')
else:
    print('未查到 macOS 默认副本')

copies = query(['/usr/bin/mdfind', 'kMDItemCFBundleIdentifier == "local.friday.LGTVMenu"'])
others = set()
for name in copies.splitlines():
    path = Path(name)
    if path.suffix == '.app' and path.resolve() != installed.resolve():
        if 'install-receipts' in path.parts or '.artifacts' in path.parts:
            continue
        others.add(path.resolve())
print('Spotlight 中的其他副本（不计已知备份和 .artifacts）', len(others))
for path in sorted(others):
    print('其他副本 Build', build(path))
print('以上检查没有启动或修改应用。')
PY
