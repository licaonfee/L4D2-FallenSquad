"""Empaqueta fallen_squad con el vpk.exe de las Authoring Tools y lo copia a addons del juego."""

import argparse
import shutil
import subprocess

from juego import ROOT, Fallo, Juego, juego_abierto

# Los modelos y materiales del soldado no estan en el repositorio: sin ellos el VPK se crearia
# igual, pero los soldados no se verian en el juego.
NECESARIOS = (
    "models/fallen_squad/fs_skeleton.mdl",
    "models/fallen_squad/fs_soldier.mdl",
    "models/fallen_squad/fs_soldier_oculto.mdl",
    "materials/models/fallen_squad/fs_military_upper.vtf",
    "materials/models/fallen_squad/fs_military_lower.vtf",
    "materials/models/fallen_squad/fs_invisible.vmt",
)


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py compilar", description=__doc__)
    ap.add_argument("--juego", help="carpeta de Left 4 Dead 2 (sin ella: L4D2_DIR o las bibliotecas de Steam)")
    args = ap.parse_args(argv)

    game = Juego(args.juego)
    src = ROOT / "fallen_squad"
    vpk = ROOT / "fallen_squad.vpk"
    tool = game.dir / "bin" / "vpk.exe"
    if not tool.exists():
        raise Fallo(f"No encuentro {tool}. Instala las Left 4 Dead 2 Authoring Tools desde Steam.")
    if juego_abierto():
        raise Fallo("Cierra Left 4 Dead 2 antes de compilar: tiene el addon abierto.")
    missing = [n for n in NECESARIOS if not (src / n).exists()]
    if missing:
        raise Fallo(f"Faltan modelos o materiales del soldado: {', '.join(missing)}. "
                    "Genéralos siguiendo fuente_modelos/README.md.")

    # Sin el VPK anterior, un fallo de vpk.exe no pasa por una compilacion buena.
    vpk.unlink(missing_ok=True)
    r = subprocess.run([str(tool), str(src)], stdout=subprocess.DEVNULL, cwd=ROOT)
    if r.returncode != 0 or not vpk.exists():
        raise Fallo(f"vpk.exe no generó {vpk} (código {r.returncode}).")
    shutil.copyfile(vpk, game.addon)
    print(f"Instalado en {game.addon} ({vpk.stat().st_size:,} bytes)".replace(",", "."))
