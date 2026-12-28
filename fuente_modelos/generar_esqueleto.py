"""Esqueleto de los soldados (models/fallen_squad/fs_skeleton.mdl).

Escribe decompilado/fs_skeleton.qc: el esqueleto del superviviente (survivor_namvet) con
secuencias de cuerpo entero para disparar y recargar. Un prop_dynamic no puede poner gestos en
capas, asi que cada secuencia nueva ya lleva dentro la pose de reposo del arma, la matriz de
apuntado y el gesto (addlayer). Una capa sigue el ciclo de la secuencia que la contiene: la pose
base se recorta para que dure lo mismo que el gesto. Las definiciones que usan se copian de
anim_namvet.qc (addlayer no ve las de $includemodel). Despues compila con studiomdl y mueve el
modelo a fallen_squad/models/fallen_squad/.
"""

import argparse
import re
from pathlib import Path

from juego import ROOT, Fallo, Juego, escribir_lineas, leer_lineas

HERE = Path(__file__).resolve().parent

# familia del mod -> pose de reposo, gesto de disparo, gesto de recarga (y si se repite)
FAMILIAS = (
    {"fam": "Rifle", "idle": "Rifle", "shoot": "Shoot_Standing_RIFLE", "reload": "Reload_Standing_Rifle"},
    {"fam": "SMG", "idle": "SMG", "shoot": "Shoot_Standing_SMG", "reload": "Reload_Standing_SMG"},
    {"fam": "Sniper", "idle": "Sniper", "shoot": "Shoot_Standing_RIFLE", "reload": "Reload_Standing_Sniper"},
    {"fam": "Pistol", "idle": "Pistol", "shoot": "Shoot_Standing_PISTOL", "reload": "Reload_Standing_Pistol"},
    {"fam": "PumpShotgun", "idle": "PumpShotgun", "shoot": "Shoot_Standing_PumpShotgun",
     "reload": "Reload_Standing_PumpShotgun_loop1", "loop": True},
    {"fam": "AutoShotgun", "idle": "PumpShotgun", "shoot": "Shoot_Standing_XM1014",
     "reload": "Reload_Standing_Shotgun_loop1", "loop": True},
)


def numero(x):
    """Como escribe .NET un double: hasta 15 cifras significativas, sin ceros sobrantes."""
    return format(x, ".15g")


def redondear(x, dec):
    """Redondeo al par en la cifra dec (el de Math.Round)."""
    p = 10 ** dec
    return round(x * p) / p


class Qc:
    """Bloques con nombre de anim_namvet.qc: $animation / $sequence / $weightlist "nombre" ... hasta
    "}" en la columna 0. Los nombres no distinguen mayusculas."""

    def __init__(self, dec):
        self.dec = dec
        src = leer_lineas(dec / "anim_namvet.qc")
        self.blocks, self.order = {}, []
        i = 0
        while i < len(src):
            m = re.match(r'^\$(animation|sequence|weightlist) "([^"]+)"', src[i], re.I)
            if m:
                j = i
                while j < len(src) and src[j] != "}":
                    j += 1
                self.blocks[m.group(2).lower()] = src[i:j + 1]
                self.order.append(m.group(2))
                i = j
            i += 1
        self.need = set()

    def has(self, name):
        return name.lower() in self.blocks

    def block(self, name):
        if not self.has(name):
            raise Fallo(f"anim_namvet.qc: falta {name}")
        return self.blocks[name.lower()]

    def add_need(self, name):
        if name.lower() in self.need:
            return
        self.need.add(name.lower())
        for line in self.block(name)[1:]:
            for r in re.findall(r'"([^"]+)"', line):
                if self.has(r):
                    self.add_need(r)

    def frames(self, smd):
        return sum(1 for line in leer_lineas(self.dec / smd) if re.match(r"^\s*time\s", line, re.I))

    @staticmethod
    def fps(lines):
        for line in lines:
            m = re.match(r"^\s*fps\s+([\d.]+)", line, re.I)
            if m:
                return float(m.group(1))
        return 30.0

    def source(self, seq):
        """SMD y fps de lo que reproduce una secuencia (primera linea: un SMD o un $animation)."""
        lines = self.block(seq)
        m = re.match(r'^\s*"([^"]+)"', lines[1], re.I)
        if not m:
            raise Fallo(f"sin animación: {seq}")
        first = m.group(1)
        if first.lower().endswith(".smd"):
            return first, self.fps(lines)
        a = self.block(first)
        m = re.match(r'^\$animation "[^"]+" "([^"]+)"', a[0], re.I)
        if not m:
            raise Fallo(f"animación rara: {first}")
        return m.group(1), self.fps(a)


def generar(dec):
    q = Qc(dec)
    gen, report = [], []
    for f in FAMILIAS:
        for post in ("Standing", "Crouching"):
            idle = f"Idle_{post}_{f['idle']}"
            base_smd, _ = q.source(idle)
            nb = q.frames(base_smd)
            layers = [x for x in q.block(idle) if re.match(r'^\s*(addlayer|blendlayer)\s+"([^"]+)"', x, re.I)]
            for x in layers:
                q.add_need(re.search(r'"([^"]+)"', x).group(1))
            for act in ("Shoot", "Reload"):
                g = f["shoot"] if act == "Shoot" else f["reload"]
                q.add_need(g)
                g_smd, g_fps = q.source(g)
                ng = q.frames(g_smd)
                dur = (ng - 1) / g_fps
                if nb >= ng:
                    fps, last = g_fps, ng - 1
                else:
                    last = nb - 1
                    fps = redondear(last / dur, 3)
                name = f"FS_{act}_{f['fam']}_{post}"
                anim = f"fs_base_{f['fam']}_{post}_{act}"
                gen += [f'$animation "{anim}" "{base_smd}" {{', f"\tfps {numero(fps)}", f"\tframes 0 {last}", "}", ""]
                gen += [f'$sequence "{name}" {{', f'\t"{anim}"', "\tfadein 0.3", "\tfadeout 0.2"]
                if act == "Reload" and f.get("loop"):
                    gen.append("\tloop")
                gen += ["\t" + x.strip() for x in layers]
                gen += [f'\taddlayer "{g}"', "}", ""]
                report.append(f"{name:<34} {dur:5.2f} s  base {idle} ({nb} fot.)  gesto {g} ({ng} fot. a {numero(g_fps)})")

    # Copia de las definiciones necesarias, en el orden original (una weightlist antes de usarse).
    copy = []
    for n in q.order:
        if n.lower() in q.need:
            copy += q.blocks[n.lower()] + [""]
    qc = [re.sub(r'^\$modelname ".*"$', '$modelname "fallen_squad/fs_skeleton.mdl"', x, flags=re.I)
          for x in leer_lineas(dec / "survivor_namvet.qc")]
    out = (qc + ["", "// ---- Fallen Squad: definiciones copiadas de anim_namvet.qc ----", ""] + copy
           + ["// ---- Fallen Squad: disparar y recargar con el cuerpo entero ----", ""] + gen)
    escribir_lineas(dec / "fs_skeleton.qc", out)
    print(f"copiadas {len(q.need)} definiciones; {len(gen)} líneas nuevas")
    for line in report:
        print(line)


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py esqueleto", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dir", type=Path, default=HERE / "decompilado", help="carpeta de los QC descompilados")
    ap.add_argument("--registros", type=Path, help="registros de studiomdl (por defecto, junto a los QC)")
    ap.add_argument("--sin-compilar", action="store_true", help="solo escribe el QC")
    ap.add_argument("--juego", help="carpeta de Left 4 Dead 2")
    a = ap.parse_args(argv)
    game = None if a.sin_compilar else Juego(a.juego)
    generar(a.dir)
    if game:
        dst = ROOT / "fallen_squad" / "models" / "fallen_squad"
        game.studiomdl(a.dir, "fs_skeleton", a.registros or a.dir, dst)
        print("compilado: " + ", ".join(sorted(f.name for f in dst.glob("fs_skeleton.*"))))
