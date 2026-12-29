#!/usr/bin/env python3
"""Install the already-built local app with signature validation and a retained backup.

Does not install the HAL component or change preferences. Run build_and_run.sh
--build-only first. A sandboxed runner needs permission to write Applications.
"""
from pathlib import Path
import hashlib
import json
import os
import plistlib
import shutil
import signal
import subprocess
import time
import uuid

root = Path(__file__).resolve().parents[1]
build_dir = Path(os.environ.get('LGTV_BUILD_DIR') or root / '.artifacts/lg-tv-menu').expanduser().resolve()
staged = build_dir / 'LG TV.app'
installed = Path('/Applications/LG TV.app')
output = Path(os.environ.get('LGTV_RECEIPTS_DIR') or build_dir / 'install-receipts').expanduser().resolve()
stamp = time.strftime('%Y%m%d-%H%M%S') + '-' + uuid.uuid4().hex[:8]
diagnostic = Path.home() / 'Library/Application Support/LGTVMenu/audio-diagnostics.json'

def run(*args):
    return subprocess.run(args, check=True, capture_output=True, text=True)

def requirement(path):
    result = run('codesign', '-d', '-r-', str(path))
    return next(line for line in (result.stdout + '\n' + result.stderr).splitlines()
                if line.startswith('designated =>'))

def verify(path):
    run('codesign', '--verify', '--deep', '--strict', str(path))
    info = plistlib.loads((path / 'Contents/Info.plist').read_bytes())
    if info['CFBundleIdentifier'] != 'local.friday.LGTVMenu' or info['CFBundleExecutable'] != 'LGTVMenu':
        raise RuntimeError('Unexpected application identifier or executable')
    return info

def adhoc(path):
    result = run('codesign', '-dv', '--verbose=4', str(path))
    return 'Signature=adhoc' in result.stderr.splitlines()

def digest(path):
    return hashlib.sha256((path / 'Contents/MacOS/LGTVMenu').read_bytes()).hexdigest()

def installed_pids():
    processes = subprocess.run(['pgrep', '-u', str(os.getuid()), '-x', 'LGTVMenu'], capture_output=True, text=True)
    for pid in processes.stdout.split():
        command = subprocess.run(['ps', '-ww', '-p', pid, '-o', 'comm='],
                                 capture_output=True, text=True).stdout.strip()
        if command == str(installed / 'Contents/MacOS/LGTVMenu'):
            yield int(pid)

def verify_launch(build, launched_at):
    # Only the process holding the app's single-instance lock writes this file.
    # Require a fresh record, the new build and a live PID at the installed path.
    for _ in range(40):
        time.sleep(0.25)
        try:
            if diagnostic.stat().st_mtime_ns < launched_at:
                continue
            status = json.loads(diagnostic.read_bytes())
        except (OSError, ValueError):
            continue
        if status.get('app_build') == build and status.get('process_id') in installed_pids():
            return status['process_id']
    raise RuntimeError('无法确认应用程序目录中的新版已启动。请退出其他位置的 LG TV 后重试。')

def stop_installed():
    for pid in installed_pids():
        try: os.kill(pid, signal.SIGTERM)
        except ProcessLookupError: continue
        for _ in range(60):
            try: os.kill(pid, 0)
            except ProcessLookupError: break
            time.sleep(0.05)
        else: raise RuntimeError('App did not exit')

info = verify(staged)
if installed.is_symlink():
    raise RuntimeError('Refusing to replace a symbolic link')
if installed.exists():
    verify(installed)
    if requirement(installed) != requirement(staged):
        # Ad hoc requirements can include a content hash unique to each build.
        if not (adhoc(installed) and adhoc(staged) and os.isatty(0)):
            raise RuntimeError('签名身份不一致，保留旧版。')
        if input('两个版本均为临时签名，更新后可能需要重新配对或授权麦克风。输入 YES 继续，其他输入保留旧版：') != 'YES':
            raise SystemExit('已取消，旧版未修改。')

fresh = installed.with_name('.LG-TV-update-' + uuid.uuid4().hex + '.app')
backup = output / stamp / 'previous/LG TV.app.backup'
backup.parent.mkdir(parents=True)
run('ditto', str(staged), str(fresh))
verify(fresh)
if digest(staged) != digest(fresh):
    raise RuntimeError('Staged binary mismatch')

if diagnostic.is_file():
    shutil.copy2(diagnostic, backup.parent / diagnostic.name)
stop_installed()
if installed.exists():
    installed.rename(backup)
try:
    fresh.rename(installed)
    verify(installed)
    if digest(staged) != digest(installed):
        raise RuntimeError('Installed binary mismatch')
    launched_at = time.time_ns()
    run('open', '-n', str(installed))
    time.sleep(2)
    pid = verify_launch(info['CFBundleVersion'], launched_at)
except BaseException:
    if backup.exists():
        if installed.exists():
            stop_installed()
            installed.rename(backup.parent.parent / 'failed-update.app.backup')
        backup.rename(installed)
        run('open', '-n', str(installed))
        print('已恢复旧版。')
    raise

receipt = dict(installed_build=info['CFBundleVersion'], running_pid=pid, binary_sha256=digest(installed),
               signature_verified=True, launch_verified=True, pairing_settings_modified=False,
               audio_component_install_attempted=False)
(output / (stamp + '.json')).write_text(json.dumps(receipt, indent=2) + '\n')
print(json.dumps(receipt))
