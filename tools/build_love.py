#!/usr/bin/env python3
"""Empaqueta el juego en un .love.  Uso: python tools/build_love.py [salida]"""
import os, sys, zipfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
INCLUDE = ["main.lua", "conf.lua", "LEEME.md", "assets", "base", "lib", "src", "states"]

out = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "dist", "FNF-Simple-Project-Legacy.love")
os.makedirs(os.path.dirname(os.path.abspath(out)), exist_ok=True)

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for item in INCLUDE:
        path = os.path.join(ROOT, item)
        if os.path.isfile(path):
            z.write(path, item)
            continue
        for folder, dirs, files in os.walk(path):
            dirs.sort()
            for name in sorted(files):
                full = os.path.join(folder, name)
                z.write(full, os.path.relpath(full, ROOT).replace(os.sep, "/"))
print("Creado", out)
