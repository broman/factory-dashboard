#!/usr/bin/env python3
"""Validate, back up computer 0, and deploy only this application's files."""
from pathlib import Path
import argparse, datetime, hashlib, json, os, shutil, subprocess, tempfile

ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / 'src'
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--target', help='Path to the ComputerCraft computer directory')
parser.add_argument('--dry-run', action='store_true', help='Validate and show target without writing')
args = parser.parse_args()
local_file = ROOT / 'deploy.local.json'
local = json.loads(local_file.read_text()) if local_file.exists() else {}
target = args.target or os.environ.get('FACTORY_COMPUTER_DIR') or local.get('target')
if not target:
    parser.error('Set --target, FACTORY_COMPUTER_DIR, or target in deploy.local.json')
TARGET = Path(target).expanduser().resolve()
if not TARGET.name.isdigit():
    parser.error('The target must be a numbered ComputerCraft computer directory')
computer_id = int(TARGET.name)
APP = TARGET / 'factory'
MARKER = APP / '.factory-dashboard-owned'

lua_files = sorted(SOURCE.rglob('*.lua'))
subprocess.run(['luac5.2', '-p', *map(str, lua_files)], check=True)
subprocess.run(['lua5.2', 'tests/run.lua'], cwd=ROOT, check=True)
if not TARGET.is_dir():
    raise SystemExit(f'Computer directory not found: {TARGET}')
if APP.exists() and not MARKER.is_file():
    raise SystemExit('Existing /factory directory is not owned by this project; nothing overwritten.')

if args.dry_run:
    print(f'Validated. Would deploy to computer {computer_id}: {TARGET}')
    raise SystemExit(0)

stamp = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S.%fZ')
backup = ROOT / 'backups' / (stamp + f'-computer-{computer_id}')
shutil.copytree(TARGET, backup)
APP.mkdir(exist_ok=True)

def atomic_write(dest, data):
    fd, temp = tempfile.mkstemp(prefix='.deploy-', dir=dest.parent)
    try:
        with os.fdopen(fd, 'wb') as handle:
            handle.write(data)
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(temp, 0o644)
        os.replace(temp, dest)
    finally:
        if os.path.exists(temp): os.unlink(temp)

manifest = {'computerId': computer_id, 'backup': str(backup), 'deployedUTC': stamp, 'files': {}}
# Write the startup entry last, after all modules are present.
for src in sorted(lua_files, key=lambda p: p.name == 'startup.lua'):
    relative = src.relative_to(SOURCE)
    dest = TARGET / 'startup.lua' if str(relative) == 'startup.lua' else APP / relative
    dest.parent.mkdir(parents=True, exist_ok=True)
    payload = src.read_bytes()
    atomic_write(dest, payload)
    assert dest.read_bytes() == payload
    manifest['files'][str(dest.relative_to(TARGET))] = hashlib.sha256(payload).hexdigest()
atomic_write(MARKER, b'factory-dashboard\n')
(ROOT / 'last-deployment.json').write_text(json.dumps(manifest, indent=2) + '\n')
print(f'Deployed {len(lua_files)} Lua files to computer {computer_id}.')
print(f'Backup: {backup}')
print('Existing programs preserved. In the computer shell run: factory/verify, then reboot.')
print('This script does not restart the computer or Minecraft.')
