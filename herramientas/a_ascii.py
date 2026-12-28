"""Copia en ASCII de un texto del Workshop, para pegarlo en el gestor de subida.

Quita los acentos (la n con tilde queda en n), los signos de apertura y las comillas, guiones y
puntos suspensivos tipograficos. Sin argumentos convierte workshop/descripcion.txt y
workshop/cambios.txt en sus *_gestor.txt.
"""

import argparse
import re
import unicodedata
from pathlib import Path

from juego import ROOT

CAMBIOS = {"\u00bf": "", "\u00a1": "", "\u2019": "'", "\u2018": "'", "\u201c": '"', "\u201d": '"',
           "\u2013": "-", "\u2014": "-", "\u2026": "..."}


def convertir(entrada, salida):
    with open(entrada, encoding="utf-8-sig", newline="") as f:
        t = f.read()
    t = "".join(ch for ch in unicodedata.normalize("NFD", t) if unicodedata.category(ch) != "Mn")
    for a, b in CAMBIOS.items():
        t = t.replace(a, b)
    bad = sorted(set(re.findall(r"[^\x09\x0A\x0D\x20-\x7E]", t)))
    Path(salida).write_bytes(t.encode("ascii", errors="replace"))
    print(f"{Path(salida).name}: no ASCII restantes: [{' '.join(bad)}]  caracteres: {len(t)}")


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py ascii", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("entrada", nargs="?", type=Path)
    ap.add_argument("salida", nargs="?", type=Path)
    args = ap.parse_args(argv)
    if args.entrada is None:
        for n in ("descripcion", "cambios"):
            convertir(ROOT / "workshop" / f"{n}.txt", ROOT / "workshop" / f"{n}_gestor.txt")
    elif args.salida is None:
        ap.error("falta la salida")
    else:
        convertir(args.entrada, args.salida)
