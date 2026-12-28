"""Lo comun a las herramientas que usan Left 4 Dead 2.

Busca el juego y Steam, sabe si el juego esta abierto, le manda cfg con -hijack, lee console.log
segun crece, guarda y compara los cfg que una prueba no debe cambiar, y escribe tablas en la
consola.
"""

import argparse
import difflib
import os
import re
import shutil
import subprocess
import tempfile
import time
import winreg
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

_STEAM_KEYS = (
    (winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam"),
    (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\WOW6432Node\Valve\Steam"),
    (winreg.HKEY_LOCAL_MACHINE, r"SOFTWARE\Valve\Steam"),
)


class Fallo(Exception):
    """Error para quien usa la herramienta: tareas.py lo muestra sin traza."""


def _registro(hive, key, name):
    try:
        with winreg.OpenKey(hive, key) as k:
            return winreg.QueryValueEx(k, name)[0]
    except OSError:
        return None


def buscar_juego(ruta=None):
    """Carpeta de Left 4 Dead 2: la ruta dada, la variable L4D2_DIR o las bibliotecas de Steam."""
    if ruta:
        cands = [Path(ruta)]
    elif os.environ.get("L4D2_DIR"):
        cands = [Path(os.environ["L4D2_DIR"])]
    else:
        cands = []
        for hive, key in _STEAM_KEYS:
            steam = _registro(hive, key, "SteamPath") or _registro(hive, key, "InstallPath")
            if not steam:
                continue
            libs = [Path(steam)]
            vdf = Path(steam) / "steamapps" / "libraryfolders.vdf"
            if vdf.exists():
                text = vdf.read_text(encoding="utf-8", errors="replace")
                libs += [Path(m.group(1).replace("\\\\", "\\")) for m in re.finditer(r'"path"\s+"([^"]+)"', text)]
            cands += [lib / "steamapps" / "common" / "Left 4 Dead 2" for lib in libs]
    for d in cands:
        if (d / "left4dead2").is_dir():
            return d.resolve()
    raise Fallo("No encuentro Left 4 Dead 2. Indica la ruta con --juego o con la variable de entorno L4D2_DIR.")


def steam_exe():
    exe = _registro(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam", "SteamExe")
    if not exe or not Path(exe).exists():
        raise Fallo("No encuentro steam.exe en el registro. Abre Steam y vuelve a probar.")
    return exe


def juego_abierto():
    r = subprocess.run(["tasklist", "/FI", "IMAGENAME eq left4dead2.exe", "/FO", "CSV", "/NH"],
                       capture_output=True, text=True, errors="replace")
    return "left4dead2.exe" in r.stdout.lower()


def esperar_cierre(segundos):
    """Espera a que el juego se cierre; devuelve True si se ha cerrado."""
    for _ in range(segundos):
        if not juego_abierto():
            return True
        time.sleep(1)
    return not juego_abierto()


def version_addon():
    ai = ROOT / "fallen_squad" / "addoninfo.txt"
    if ai.exists():
        m = re.search(r'addonversion\s+"([^"]+)"', ai.read_text(encoding="utf-8", errors="replace"))
        if m:
            return m.group(1)
    return None


def leer_lineas(path):
    """Lineas de un archivo de texto, sin el salto final (como las lee .NET)."""
    with open(path, encoding="utf-8-sig", errors="replace", newline="") as f:
        lines = re.split(r"\r\n|\r|\n", f.read())
    if lines and lines[-1] == "":
        lines.pop()
    return lines


def escribir_lineas(path, lines):
    """Una linea por elemento, con CRLF, en UTF-8 sin BOM (los QC y SMD que lee studiomdl)."""
    Path(path).write_bytes("".join(f"{x}\r\n" for x in lines).encode("utf-8"))


def escribir_ascii(path, text):
    """Los cfg y scripts que se dejan al juego van en ASCII, tal cual (sin cambiar los saltos)."""
    Path(path).write_bytes(text.encode("ascii", errors="replace"))


class Juego:
    """Una copia de Left 4 Dead 2: rutas, envio de cfg al juego abierto y lectura de la consola."""

    def __init__(self, ruta=None):
        self.dir = buscar_juego(ruta)
        self.gd = self.dir / "left4dead2"
        self.exe = self.dir / "left4dead2.exe"
        self.vscripts = self.gd / "scripts" / "vscripts"
        self.cfg = self.gd / "cfg"
        self.addon = self.gd / "addons" / "fallen_squad.vpk"

    def comprobar_addon(self):
        if not self.addon.exists():
            raise Fallo("El addon no está instalado: compila con py tareas.py compilar.")

    def enviar(self, cfg):
        """Ejecuta un cfg de la carpeta cfg en el juego abierto."""
        subprocess.run([str(self.exe), "-hijack", "+exec", cfg], stdout=subprocess.DEVNULL,
                       stderr=subprocess.DEVNULL, timeout=60)

    def addons_workshop(self):
        """Ids de los addons del Workshop activos: los .vpk de addons/workshop que addonlist.txt no
        marca con "0". Al arrancar, el juego quita de la lista los activos y los vuelve a poner al
        montarlos; si se cierra antes, la lista se queda sin ellos (no basta con buscar los "1")."""
        d = self.gd / "addons" / "workshop"
        if not d.exists():
            return set()
        p = self.gd / "addonlist.txt"
        text = p.read_text(encoding="utf-8", errors="replace") if p.exists() else ""
        off = set(re.findall(r'"workshop[\\/](\d+)\.vpk"\s+"0"', text))
        return {f.stem for f in d.glob("*.vpk")} - off

    def lanzar(self, *args):
        """Abre el juego con Steam (steam -applaunch 550 ...), sin esperar."""
        subprocess.Popen([steam_exe(), "-applaunch", "550", *args],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    def consola(self):
        return Consola(self.gd / "console.log")

    def studiomdl(self, qc_dir, name, log_dir, destino):
        """Compila qc_dir/<name>.qc y mueve el modelo de la carpeta del juego a destino."""
        tool = self.dir / "bin" / "studiomdl.exe"
        if not tool.exists():
            raise Fallo(f"No encuentro {tool}. Instala las Left 4 Dead 2 Authoring Tools desde Steam.")
        r = subprocess.run([str(tool), "-game", str(self.gd), "-nop4", f"{name}.qc"], cwd=qc_dir,
                           stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
        log = r.stdout.splitlines()
        Path(log_dir).mkdir(parents=True, exist_ok=True)
        log_path = Path(log_dir) / f"compilar_{name}.log"
        log_path.write_text("\n".join(log) + "\n", encoding="utf-8")
        for line in [x for x in log if re.search(r"ERROR|WARNING", x, re.I)][:10]:
            print(line)
        if r.returncode != 0 or not any(re.search(r"Completed", x, re.I) for x in log):
            raise Fallo(f"studiomdl falló con {name} (código {r.returncode}); registro en {log_path}.")
        # Se mueve (no se copia): una copia suelta en el juego taparia la del addon.
        built = self.gd / "models" / "fallen_squad"
        Path(destino).mkdir(parents=True, exist_ok=True)
        for f in built.glob(f"{name}.*"):
            (Path(destino) / f.name).unlink(missing_ok=True)
            shutil.move(f, Path(destino) / f.name)
        if built.exists() and not any(built.iterdir()):
            built.rmdir()

    def respaldo_cfg(self, nombre):
        return RespaldoCfg(self.cfg, nombre)


class Consola:
    """Lee lo que el juego escribe en console.log desde que se crea (lineas completas)."""

    def __init__(self, path):
        self.path = Path(path)
        self.pos = self.path.stat().st_size if self.path.exists() else 0
        self.resto = b""

    def leer(self, final=False):
        if not self.path.exists():
            return []
        with open(self.path, "rb") as f:
            size = os.fstat(f.fileno()).st_size
            if size < self.pos:  # el juego lo ha vaciado al arrancar
                self.pos, self.resto = 0, b""
            f.seek(self.pos)
            data = self.resto + f.read()
            self.pos = f.tell()
        lines = data.split(b"\n")
        self.resto = b"" if final else lines.pop()
        return [line.rstrip(b"\r").decode("utf-8", errors="replace") for line in lines]


class RespaldoCfg:
    """Copia config.cfg y video.txt antes de una prueba para avisar si cambian."""

    ARCHIVOS = ("config.cfg", "video.txt")

    def __init__(self, cfg_dir, nombre):
        self.cfg = Path(cfg_dir)
        self.dir = Path(tempfile.gettempdir()) / f"fallen_squad_{nombre}"
        self.dir.mkdir(parents=True, exist_ok=True)
        for f in self.ARCHIVOS:
            if (self.cfg / f).exists():
                shutil.copy2(self.cfg / f, self.dir / f)

    def comparar(self):
        for f in self.ARCHIVOS:
            a, b = self.dir / f, self.cfg / f
            if not a.exists() or not b.exists():
                continue
            old = a.read_text(encoding="utf-8", errors="replace").splitlines()
            new = b.read_text(encoding="utf-8", errors="replace").splitlines()
            diff = [d for d in difflib.unified_diff(old, new, lineterm="", n=0)
                    if d[:1] in "+-" and not d.startswith(("+++", "---"))]
            if diff:
                print(f"AVISO: cfg\\{f} ha cambiado (copia de antes en {a}):")
                for d in diff:
                    print(f"  {d[0]} {d[1:]}")


def errores(lines, pattern, siguientes=4):
    """Bloques de la consola que empiezan en una linea de error, con las que la siguen (sin repetir)."""
    out = []
    rx = re.compile(pattern)
    for i, line in enumerate(lines):
        if rx.search(line):
            block = "\n    ".join(x for x in lines[i:i + siguientes + 1] if x != "")
            if block not in out:
                out.append(block)
    return out


def imprimir_errores(blocks):
    if blocks:
        print("\nERRORES en la consola:")
        for b in blocks:
            print(f"  {b}")
    else:
        print("\nSin errores de script en la consola.")


def tabla(rows, cols):
    """Tabla de texto: rows es una lista de dict; cols, las claves (o pares clave, titulo)."""
    cols = [(c, c) if isinstance(c, str) else c for c in cols]
    cells = [[str(r.get(k, "")) for k, _ in cols] for r in rows]
    widths = [max([len(t)] + [len(c[i]) for c in cells]) for i, (_, t) in enumerate(cols)]
    lines = [" ".join(t.ljust(w) for (_, t), w in zip(cols, widths)).rstrip(),
             " ".join("-" * w for w in widths)]
    lines += [" ".join(c.ljust(w) for c, w in zip(row, widths)).rstrip() for row in cells]
    return "\n".join(lines)


def num(x, decimales=2):
    """Numero con punto decimal y sin ceros sobrantes (3, 2.5, 0.25)."""
    s = f"{round(x, decimales):.{decimales}f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


def entero_entre(lo, hi):
    """Tipo de argparse: entero entre lo y hi."""
    def check(v):
        v = int(v)
        if not lo <= v <= hi:
            raise argparse.ArgumentTypeError(f"entre {lo} y {hi}")
        return v
    return check
