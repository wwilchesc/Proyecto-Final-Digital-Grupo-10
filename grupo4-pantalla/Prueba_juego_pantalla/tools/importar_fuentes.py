#!/usr/bin/env python3
"""Importa copias exactas de CPU y motor G5 del repositorio local, sin modificarlo."""
import argparse, hashlib, pathlib, subprocess, sys
FILES = {
    'rtl/femtorv32_quark.v': '0cf3963753ce62f1b98f5dccb0c2430e4390c1f7',
    'firmware/console.c': '7f89b9f3f8d87632e637465c59f55a62d67852ba',
    'firmware/console.h': '5954b49016fda5555d4a180e5b487c821d2550ba',
    'firmware/controls.c': '842c7519a0780d041cb21bb1b843c8d7825e579a',
    'firmware/draw.c': '17b30f90cf3772e334fb9f51207ce920471ad840',
    'firmware/internal.h': '27bb369840598d64508f3b0c14143882a5acd5ee',
    'firmware/maze.c': '516b549dfc3d8cd9882bc54f8d40e3a42f7d410f',
    'firmware/platform.c': 'ccf8a4b1906fbc17d202b30a2e8b551aa9124a73',
    'firmware/platform.h': '2335d2c81960c9ea93ee1af954533157ea4f6575',
    'firmware/services.c': '66ec00fe492413593c82e6d99d34ff991dd2a6f0',
    'firmware/snake.c': '9ee2f76d4455c2abb75edb51d17326b83c1781d1',
}
root = pathlib.Path(__file__).resolve().parents[1]
a=argparse.ArgumentParser(); a.add_argument('repo',type=pathlib.Path); args=a.parse_args()
repo=args.repo.expanduser().resolve()
if not repo.is_dir(): sys.exit(f'No existe el repositorio: {repo}')
blobs={}
for name,sha in FILES.items():
    r=subprocess.run(['git','-C',str(repo),'cat-file','blob',sha],capture_output=True)
    if r.returncode:
        sys.exit(f'No se encuentra {name} ({sha}). Ejecuta git -C "{repo}" fetch origin y repite. No se ha escrito ningún archivo.')
    data=r.stdout
    assert hashlib.sha1(f'blob {len(data)}\0'.encode()+data).hexdigest()==sha
    blobs[name]=data
for name,data in blobs.items():
    dest=root/name
    if dest.exists() and dest.read_bytes()!=data: sys.exit(f'Archivo distinto, no se sobrescribe: {dest}')
for name,data in blobs.items():
    dest=root/name; dest.parent.mkdir(parents=True,exist_ok=True); dest.write_bytes(data)
print(f'OK: {len(blobs)} fuentes exactas importadas; no se modificó el repositorio de origen.')
