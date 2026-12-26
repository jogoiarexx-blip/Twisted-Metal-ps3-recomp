#!/usr/bin/env python3
"""Optional local Calypso backend for the Twisted Metal recomp project."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys

SOURCE_FILES = ('README.md', 'play.bat', 'tools/setup.ps1', 'ps3recomp/CMakeLists.txt', 'twistedmetal/CMakeLists.txt')
EXE = 'twistedmetal/build-rust/twistedmetal.exe'
ELF = 'twistedmetal/input/EBOOT.ELF'
DISC = 'game/disc/PS3_GAME'


def inspect(root):
    root = Path(root).expanduser().resolve()
    missing = [p for p in SOURCE_FILES if not (root / p).is_file()]
    disc = root / DISC
    sfo = disc / 'PARAM.SFO'
    disc_status = 'ausente'
    if sfo.is_file() and (disc / 'USRDIR').is_dir():
        try:
            disc_status = 'BCUS98106' if b'BCUS98106' in sfo.read_bytes() else 'outro_ou_nao_identificado'
        except OSError:
            disc_status = 'ilegivel'
    return {'root': str(root), 'source_ready': not missing, 'missing_source': missing,
            'disc': disc_status, 'exe': (root / EXE).is_file(), 'elf': (root / ELF).is_file()}


def is_windows():
    return os.name == "nt"

def main(argv=None):
    p = argparse.ArgumentParser(description='Usa uma copia local do Calypso como motor opcional.')
    p.add_argument('action', choices=('status', 'setup', 'play'))
    p.add_argument('--calypso', required=True, help='Pasta do codigo-fonte Calypso extraido')
    p.add_argument('--evil-hd', action='store_true', help='Gerar texturas Evil HD durante o setup')
    args = p.parse_args(argv)
    state = inspect(args.calypso)
    if args.action == 'status':
        print(json.dumps(state, indent=2, ensure_ascii=False))
        return 0 if state['source_ready'] else 2
    if not state['source_ready']:
        print('Fonte Calypso incompleta: ' + ', '.join(state['missing_source']), file=sys.stderr)
        return 2
    if state['disc'] != 'BCUS98106':
        print('Necessario disco extraido BCUS98106 em game/disc/PS3_GAME.', file=sys.stderr)
        return 2
    if args.action == 'play' and not (state['exe'] and state['elf']):
        print('Executavel ou EBOOT local ausente. Execute setup primeiro.', file=sys.stderr)
        return 2
    if not is_windows():
        print('A integracao setup/play exige Windows. Use status neste sistema.', file=sys.stderr)
        return 2
    bridge = Path(__file__).resolve().with_name('invoke_calypso.ps1')
    command = ['powershell.exe', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', str(bridge),
               '-Root', state['root'], '-Action', args.action]
    if args.evil_hd and args.action == 'setup':
        command.append('-EvilHD')
    try:
        return subprocess.run(command, cwd=state['root'], check=False).returncode
    except OSError as exc:
        print('Falha ao iniciar PowerShell: ' + str(exc), file=sys.stderr)
        return 1

if __name__ == '__main__':
    sys.exit(main())
