"""Tareas del proyecto Fallen Squad: compilar, probar, medir, graficos, imagenes y modelos.

    py tareas.py <orden> [opciones]       (py tareas.py <orden> -h para ver sus opciones)

La primera vez, `py tareas.py entorno` crea el entorno de Python en .venv e instala
requirements.txt. Las ordenes que necesitan paquetes de fuera se ejecutan solas con el Python de
.venv; las demas funcionan con cualquier Python 3.12 o posterior.
"""

import importlib
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
VENV = ROOT / ".venv"
VENV_PY = VENV / "Scripts" / "python.exe"
MIN_PY = (3, 12)

# orden: (carpeta, modulo, usa .venv, descripcion)
ORDENES = {
    "entorno":   (None, None, False, "crea .venv e instala requirements.txt"),
    "compilar":  ("herramientas", "compilar", False, "empaqueta el addon y lo instala en el juego"),
    "bateria":   ("herramientas", "bateria", False, "batería de pruebas de la IA en el juego"),
    "medir":     ("herramientas", "medir_dano", False, "daño y aguante de los soldados en el juego"),
    "limpiar":   ("herramientas", "limpiar_pruebas", False, "borra lo que deja una prueba cortada"),
    "graficos":  ("herramientas", "graficos", True, "gráficos del registro de pruebas (pruebas/)"),
    "ascii":     ("herramientas", "a_ascii", False, "textos del Workshop en ASCII para el gestor"),
    "miniatura": ("herramientas", "componer_imagen", True, "miniatura cuadrada del addon"),
    "preview":   ("herramientas", "componer_imagen", True, "imagen principal del Workshop (16:9)"),
    "esqueleto": ("fuente_modelos", "generar_esqueleto", False, "QC y modelo del esqueleto (fs_skeleton.mdl)"),
    "soldado":   ("fuente_modelos", "generar_soldado", True, "modelos y materiales del soldado"),
    "blender":   ("fuente_modelos", "ver_en_blender", False, "soldado y animaciones en Blender (.blend y .glb)"),
}


def ayuda():
    print(__doc__.strip())
    print("\nÓrdenes:")
    for name, (_, _, venv, desc) in ORDENES.items():
        print(f"  {name:<10} {desc}{' (.venv)' if venv else ''}")


def en_venv():
    return Path(sys.prefix).resolve() == VENV.resolve()


def entorno():
    if sys.version_info < MIN_PY:
        sys.exit(f"Hace falta Python {MIN_PY[0]}.{MIN_PY[1]} o posterior (este es {sys.version.split()[0]}). "
                 "Instálalo desde https://www.python.org/downloads/")
    if not VENV_PY.exists():
        print(f"Creando el entorno en .venv con Python {sys.version.split()[0]}...")
        subprocess.run([sys.executable, "-m", "venv", str(VENV)], check=True)
    print("Instalando requirements.txt...")
    pip = [str(VENV_PY), "-m", "pip", "install", "--disable-pip-version-check", "--quiet"]
    subprocess.run(pip + ["--upgrade", "pip"], check=True)
    if subprocess.run(pip + ["-r", str(ROOT / "requirements.txt")]).returncode != 0:
        sys.exit("pip no pudo instalar requirements.txt.")
    subprocess.run([str(VENV_PY), "-c", "import pandas, matplotlib, PIL, numpy; print('Listo: pandas', "
                    "pandas.__version__, '- matplotlib', matplotlib.__version__, '- pillow', PIL.__version__, "
                    "'- numpy', numpy.__version__)"], check=True)


def main():
    argv = sys.argv[1:]
    if not argv or argv[0] in ("-h", "--help", "ayuda"):
        ayuda()
        return 0
    name, rest = argv[0], argv[1:]
    if name not in ORDENES:
        print(f"Orden desconocida: {name}\n")
        ayuda()
        return 2
    if name == "entorno":
        entorno()
        return 0
    folder, module, venv, _ = ORDENES[name]
    if venv and not en_venv():
        if not VENV_PY.exists():
            print("Falta el entorno de Python: ejecuta antes py tareas.py entorno", file=sys.stderr)
            return 1
        return subprocess.run([str(VENV_PY), str(Path(__file__).resolve()), *argv]).returncode
    if sys.version_info < MIN_PY:
        print(f"Hace falta Python {MIN_PY[0]}.{MIN_PY[1]} o posterior.", file=sys.stderr)
        return 1

    sys.stdout.reconfigure(line_buffering=True)  # el progreso se ve aunque la salida vaya a un archivo
    sys.path[:0] = [str(ROOT / "herramientas"), str(ROOT / folder)]
    from juego import Fallo

    mod = importlib.import_module(module)
    try:
        if module == "componer_imagen":
            rest = [name, *rest]
        mod.main(rest)
    except Fallo as e:
        print(f"ERROR: {e}", file=sys.stderr)
        return 1
    except KeyboardInterrupt:
        print("\nCancelado.", file=sys.stderr)
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main())
