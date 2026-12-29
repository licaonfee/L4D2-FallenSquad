"""Soldado de Fallen Squad (models/fallen_squad/fs_soldier.mdl).

- El comun militar de L4D1 (decompilado/common_military_male01.qc) con
- casco y chaleco recortados del antidisturbios de L4D2 (cim_riot.smd), por hueso dominante,
- uniforme con un recolor de las texturas del juego: gris urbano y brazaletes rojos (VTFCmd), y
- una skin mas, la ultima, que no se dibuja: la del infectado oculto (FS.SKIN_HIDDEN en core.nut).

Escribe decompilado/fs_gear.smd (chaleco), fs_H01_*.smd (cabezas con casco) y fs_soldier.qc, las
texturas en texturas/ y los materiales en el addon; compila con studiomdl y mueve el modelo a
fallen_squad/models/fallen_squad/. Si faltan los PNG de las texturas del juego en texturas/, antes
los exporta de extraido/ con VTFCmd.
"""

import argparse
import math
import os
import re
import shutil
import subprocess
from pathlib import Path

import numpy as np
from PIL import Image

from juego import ROOT, Fallo, Juego, escribir_lineas, leer_lineas

HERE = Path(__file__).resolve().parent
DEC = HERE / "decompilado"
TEX = HERE / "texturas"
MOD = ROOT / "fallen_squad"
ORIGEN_TEXTURAS = HERE / "extraido" / "materials" / "models" / "infected" / "common" / "military_national_guard"
GEAR_BONES = ("Bip01_Head1", "Bip01_Spine", "Bip01_Spine1", "Bip01_Spine2", "Bip01_Spine4",
              "Bip01_L_Clavicle", "Bip01_R_Clavicle")


def indice(lines, text):
    try:
        return lines.index(text)
    except ValueError:
        return -1


def es(a, b):
    return a.lower() == b.lower()


# ---------------------------------------------------------------- SMD

class Smd:
    def __init__(self, path):
        L = leer_lineas(path)
        self.lines, self.names, self.parent, self.pos, self.rot = L, {}, {}, {}, {}
        i = indice(L, "nodes") + 1
        while not es(L[i], "end"):
            m = re.match(r'^\s*(\d+)\s+"([^"]+)"\s+(-?\d+)', L[i])
            if m:
                self.names[int(m.group(1))] = m.group(2)
                self.parent[int(m.group(1))] = int(m.group(3))
            i += 1
        i = indice(L, "skeleton") + 2  # tras "time 0"
        while not es(L[i], "end") and not re.match(r"^\s*time", L[i], re.I):
            p = L[i].split()
            b = int(p[0])
            self.pos[b] = [float(p[1]), float(p[2]), float(p[3])]
            self.rot[b] = [float(p[4]), float(p[5]), float(p[6])]
            i += 1
        self.tri = indice(L, "triangles")

    def bone_id(self, name):
        for k, v in self.names.items():
            if es(v, name):
                return k
        raise Fallo(f"sin hueso {name}")

    def world_pos(self, b):
        """Posicion de un hueso en la pose de referencia (encadenando padres)."""
        chain = []
        x = b
        while x >= 0:
            chain.insert(0, x)
            x = self.parent[x]
        R = [1, 0, 0, 0, 1, 0, 0, 0, 1]
        P = [0.0, 0.0, 0.0]
        for c in chain:
            l = self.pos[c]
            P = [P[0] + R[0] * l[0] + R[1] * l[1] + R[2] * l[2],
                 P[1] + R[3] * l[0] + R[4] * l[1] + R[5] * l[2],
                 P[2] + R[6] * l[0] + R[7] * l[1] + R[8] * l[2]]
            R = mul3(R, euler(self.rot[c]))
        return P

    def tris(self):
        """Triangulos: material, hueso dominante y por vertice posicion y UV."""
        L, out = self.lines, []
        j = self.tri + 1
        while not es(L[j], "end"):
            w, v = {}, []
            for k in range(1, 4):
                p = L[j + k].split()
                v.append((float(p[1]), float(p[2]), float(p[3]), float(p[7]), float(p[8])))
                n = int(p[9]) if len(p) > 9 else 0
                if n == 0:
                    w[int(p[0])] = w.get(int(p[0]), 0.0) + 1.0
                else:
                    for q in range(n):
                        b = int(p[10 + 2 * q])
                        w[b] = w.get(b, 0.0) + float(p[11 + 2 * q])
            top = max(w, key=w.get)
            out.append({"mat": L[j].strip(), "bone": self.names[top], "v": v, "line": j})
            j += 4
        return out


def mul3(a, b):
    return [a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j] for i in range(3) for j in range(3)]


def euler(r):
    cx, sx, cy, sy, cz, sz = math.cos(r[0]), math.sin(r[0]), math.cos(r[1]), math.sin(r[1]), math.cos(r[2]), math.sin(r[2])
    return [cy * cz, sx * sy * cz - cx * sz, cx * sy * cz + sx * sz,
            cy * sz, sx * sy * sz + cx * cz, cx * sy * sz - sx * cz,
            -sy, sx * cy, cx * cy]


# ---------------------------------------------------------------- casco y chaleco

def casco_y_chaleco(gear_bones):
    """El chaleco va en un grupo propio (fs_gear.smd). El casco va dentro de cada cabeza normal y de
    sus LOD (fs_H01_*.smd): asi desaparece con ella cuando el juego la cambia por la destrozada
    (D1_H01_*), en vez de quedarse flotando sobre el cuello. Las poses de referencia de la cabeza
    coinciden en las dos mallas, asi que basta renumerar los huesos."""
    riot = Smd(DEC / "cim_riot.smd")
    keep = {f"valvebiped.{b}".lower() for b in gear_bones}
    L = riot.lines
    gear, helmet = L[:riot.tri + 1], []
    for t in riot.tris():
        if t["bone"].lower() not in keep:
            continue
        dst = helmet if es(t["bone"], "ValveBiped.Bip01_Head1") else gear
        dst += L[t["line"]:t["line"] + 4]
    n_vest = (len(gear) - riot.tri - 1) // 4
    escribir_lineas(DEC / "fs_gear.smd", gear + ["end"])

    heads = sorted(p for p in DEC.glob("H01_Head_*.smd"))
    for f in heads:
        h = Smd(f)
        by_name = {v.lower(): k for k, v in h.names.items()}
        head_bone = by_name["valvebiped.bip01_head1"]
        bone_map = {k: by_name.get(v.lower(), head_bone) for k, v in riot.names.items()}
        j = h.tri + 1
        while not es(h.lines[j], "end"):
            j += 1
        out = h.lines[:j]
        for i in range(0, len(helmet), 4):
            out.append(helmet[i])
            out += [convertir_vertice(helmet[i + k], bone_map) for k in range(1, 4)]
        escribir_lineas(DEC / f"fs_{f.name}", out + ["end"])
    print(f"chaleco: {n_vest} triángulos; casco: {len(helmet) // 4} triángulos en {len(heads)} cabezas (con LOD)")


def convertir_vertice(line, bone_map):
    """Renumera un vertice del casco (indices de cim_riot) a los huesos de otra malla, por nombre."""
    p = line.split()
    p[0] = str(bone_map[int(p[0])])
    if len(p) > 9:
        for q in range(int(p[9])):
            p[10 + 2 * q] = str(bone_map[int(p[10 + 2 * q])])
    return "  " + " ".join(p)


# ---------------------------------------------------------------- texturas

def fill_tri(mask, t, tt=None, lo=0.0, hi=0.0):
    """Marca en mask los pixeles del triangulo en UV (las UV se repiten: se toma la parte
    fraccionaria). Con tt (valor por vertice), solo donde el valor interpolado cae en [lo, hi]."""
    h, w = mask.shape
    x = [(v[3] - math.floor(v[3])) * w for v in t["v"]]
    y = [(1.0 - (v[4] - math.floor(v[4]))) * h for v in t["v"]]
    x0, x1 = max(0, math.floor(min(x))), min(w - 1, math.ceil(max(x)))
    y0, y1 = max(0, math.floor(min(y))), min(h - 1, math.ceil(max(y)))
    den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
    if abs(den) < 1e-9 or x1 < x0 or y1 < y0:
        return
    cx = np.arange(x0, x1 + 1)[None, :] + 0.5
    cy = np.arange(y0, y1 + 1)[:, None] + 0.5
    a = ((y[1] - y[2]) * (cx - x[2]) + (x[2] - x[1]) * (cy - y[2])) / den
    b = ((y[2] - y[0]) * (cx - x[2]) + (x[0] - x[2]) * (cy - y[2])) / den
    c = 1.0 - a - b
    ok = (a >= -0.02) & (b >= -0.02) & (c >= -0.02)
    if tt is not None:
        p = a * tt[0] + b * tt[1] + c * tt[2]
        ok &= (p >= lo) & (p <= hi)
    mask[y0:y1 + 1, x0:x1 + 1] |= ok


def recolor(img, skip, dark, light):
    """Camuflaje a escala de grises entre dark y light (RGB), salvo sangre y pixeles en skip."""
    rd, gr, bl = (img[..., i].astype(np.int64) for i in range(3))
    blood = (rd > 40) & (rd > 1.35 * gr) & (rd > 1.35 * bl)
    sel = ~blood if skip is None else ~blood & ~skip
    lum = 0.3 * rd + 0.59 * gr + 0.11 * bl
    g = np.minimum(1.0, np.maximum(0.0, (lum - 18.0) / 120.0))
    for i in range(3):
        img[..., i] = np.where(sel, (dark[i] + (light[i] - dark[i]) * g).astype(np.uint8), img[..., i])


def paint(img, mask, skip, col):
    """Pinta col (RGB) en los pixeles de mask que no estan en skip, conservando el sombreado."""
    sel = mask & ~skip
    rd, gr, bl = (img[..., i].astype(np.int64) for i in range(3))
    lum = 0.3 * rd + 0.59 * gr + 0.11 * bl
    k = np.minimum(1.25, np.maximum(0.55, 0.45 + lum / 110.0))
    for i in range(3):
        img[..., i] = np.where(sel, np.minimum(255, col[i] * k).astype(np.uint8), img[..., i])
    return int(sel.sum())


def cargar(path):
    return np.array(Image.open(path).convert("RGB"), dtype=np.uint8)


def vtfcmd(tool, *args):
    r = subprocess.run([tool, *args], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    return r.stdout.strip()


def texturas(a, tool):
    for n in ("common_military_upper_01", "common_military_lower_01"):
        if not (TEX / f"{n}.png").exists():
            src = ORIGEN_TEXTURAS / f"{n}.vtf"
            if not src.exists():
                raise Fallo(f"Falta {src}: extráelo del juego siguiendo fuente_modelos/README.md.")
            TEX.mkdir(exist_ok=True)
            out = vtfcmd(tool, "-file", str(src), "-output", str(TEX), "-exportformat", "png")
            if not (TEX / f"{n}.png").exists():
                raise Fallo(f"VTFCmd no exportó {n}.png: {out}")
            print(f"exportada {n}.png")

    # Mallas que usan la textura del torso: la normal y las danadas (sin LOD).
    up_tris = []
    for f in sorted(DEC.glob("*U01_*military_male_01.smd")):
        if re.search(r"_lod\d", f.name, re.I):
            continue
        up_tris += [t for t in Smd(f).tris() if es(t["mat"], "common_military_upper_01")]
    ref = Smd(DEC / "U01_UpperBody_military_male_01.smd")
    arms = {}
    for side in "LR":
        p = ref.world_pos(ref.bone_id(f"ValveBiped.Bip01_{side}_UpperArm"))
        e = ref.world_pos(ref.bone_id(f"ValveBiped.Bip01_{side}_Forearm"))
        arms[f"valvebiped.bip01_{side}_upperarm".lower()] = (p, [e[0] - p[0], e[1] - p[1], e[2] - p[2]])

    up = cargar(TEX / "common_military_upper_01.png")
    hands = np.zeros(up.shape[:2], dtype=bool)
    band = np.zeros(up.shape[:2], dtype=bool)
    for t in up_tris:
        if re.search(r"Hand|Finger", t["bone"], re.I):
            fill_tri(hands, t)
            continue
        arm = arms.get(t["bone"].lower())
        if arm:
            p, ax = arm
            len2 = ax[0] * ax[0] + ax[1] * ax[1] + ax[2] * ax[2]
            tt = [((v[0] - p[0]) * ax[0] + (v[1] - p[1]) * ax[1] + (v[2] - p[2]) * ax[2]) / len2 for v in t["v"]]
            fill_tri(band, t, tt, a.brazalete[0], a.brazalete[1])
    recolor(up, hands, a.oscuro, a.claro)
    nb = paint(up, band, hands, a.color_brazalete)
    Image.fromarray(up).save(TEX / "fs_military_upper.png")
    print(f"torso: brazaletes {nb} píxeles, manos {int(hands.sum())} píxeles sin tocar")

    lo = cargar(TEX / "common_military_lower_01.png")
    recolor(lo, None, a.oscuro, a.claro)
    Image.fromarray(lo).save(TEX / "fs_military_lower.png")

    mat_dir = MOD / "materials" / "models" / "fallen_squad"
    mat_dir.mkdir(parents=True, exist_ok=True)
    for nm in ("fs_military_upper", "fs_military_lower"):
        (mat_dir / f"{nm}.vtf").unlink(missing_ok=True)
        out = vtfcmd(tool, "-file", str(TEX / f"{nm}.png"), "-output", str(mat_dir), "-format", "DXT1")
        if not (mat_dir / f"{nm}.vtf").exists():
            raise Fallo(f"VTFCmd no generó {nm}.vtf: {out}")
        vmt = ('patch\n{\ninclude "materials/models/infected/common/common_infected_shared.vmt"\ninsert\n{\n'
               f'$baseTexture "models\\fallen_squad\\{nm}"\n}}\n}}\n')
        (mat_dir / f"{nm}.vmt").write_bytes(vmt.encode("utf-8"))
    print(f"materiales en {mat_dir}")
    return mat_dir


# ---------------------------------------------------------------- QC

def qc_soldado():
    qc, done_gear, done_mat = [], False, False
    src = leer_lineas(DEC / "common_military_male01.qc")
    i = 0
    while i < len(src):
        line = src[i]
        if re.match(r"^\$modelname", line, re.I):
            qc.append('$modelname "fallen_squad/fs_soldier.mdl"')
            i += 1
            continue
        if not done_mat and re.match(r"^\$cdmaterials", line, re.I):
            qc += ['$renamematerial "common_military_upper_01" "fs_military_upper"',
                   '$renamematerial "common_military_lower_01" "fs_military_lower"',
                   '$cdmaterials "models\\fallen_squad\\"',
                   '$cdmaterials "models\\infected\\common\\l4d2\\"']
            done_mat = True
        line = re.sub(r'"H01_Head_', '"fs_H01_Head_', line, flags=re.I)  # cabezas con casco (y sus LOD)
        qc.append(line)
        # Tras el ultimo grupo de cuerpo ("LowerBody"): el equipo, como grupo aparte al final (no
        # cambia la numeracion de los demas, que el juego usa para desmembrar).
        if not done_gear and re.match(r'^\$bodygroup "LowerBody"', line, re.I):
            i += 1
            while src[i] != "}":
                qc.append(src[i])
                i += 1
            qc += ["}", '$bodygroup "Gear"', "{", '\tstudio "fs_gear.smd"', "}"]
            done_gear = True
        i += 1
    if not done_gear or not done_mat:
        raise Fallo("QC: no encontré LowerBody o $cdmaterials")
    qc = skin_invisible(qc)
    escribir_lineas(DEC / "fs_soldier.qc", qc)
    return qc


def materiales(qc):
    """Materiales de las mallas del QC (todas: cabezas, danadas y LOD), con los nombres que les deja
    $renamematerial, en el orden en que aparecen."""
    renames = {m.group(1).lower(): m.group(2) for m in
               (re.match(r'^\$renamematerial "([^"]+)" "([^"]+)"', x, re.I) for x in qc) if m}
    mats = {}
    for line in qc:
        for name in re.findall(r'"([^"]+\.smd)"', line):
            f = DEC / name
            if not f.exists():
                continue
            L = leer_lineas(f)
            j = indice(L, "triangles") + 1
            while j < len(L) and not es(L[j], "end"):
                m = L[j].strip()
                m = renames.get(m.lower(), m)
                mats.setdefault(m.lower(), m)
                j += 4
    return list(mats.values())


def skin_invisible(qc):
    """Anade al final de las skins del militar (las 16 variantes de cara) una con todos los
    materiales cambiados por fs_invisible ($no_draw): es la del infectado oculto, que asi usa el
    mismo modelo que el soldado visible y su cadaver. Con el desvanecido por distancia solo, con la
    camara pegada a el (cuerpo a cuerpo) el motor lo dibujaba y se veia un segundo soldado dando
    punetazos. Cada fila de $texturegroup tiene que nombrar todos los materiales: las variantes de
    cara solo cambiaban los de la cabeza, el resto se completa con los suyos."""
    start = next((i for i, x in enumerate(qc) if re.match(r'^\$texturegroup', x, re.I)), None)
    if start is None:
        raise Fallo("QC: no encontré $texturegroup")
    end = start + 1
    while qc[end] != "}":
        end += 1
    rows = [re.findall(r'"([^"]+)"', x) for x in qc[start + 2:end]]
    rows = [r for r in rows if r]
    cols = rows[0] + [m for m in materiales(qc) if m.lower() not in {c.lower() for c in rows[0]}]
    rows = [r + cols[len(r):] for r in rows] + [["fs_invisible"] * len(cols)]
    hidden = len(rows) - 1
    core = (ROOT / "fallen_squad" / "scripts" / "vscripts" / "fallen_squad" / "core.nut").read_text(encoding="utf-8")
    m = re.search(r"FS\.SKIN_HIDDEN\s*<-\s*(\d+)", core)
    if not m or int(m.group(1)) != hidden:
        raise Fallo(f"La skin invisible es la {hidden}: pon FS.SKIN_HIDDEN <- {hidden} en core.nut.")
    table = ['$texturegroup "skinfamilies"', "{"]
    table += ["\t{ " + " ".join(f'"{x}"' for x in r) + " }" for r in rows]
    print(f"skins: {len(rows)} ({len(cols)} materiales); la invisible es la {hidden}")
    return qc[:start] + table + qc[end:]


def material_invisible(mat_dir):
    vmt = '"VertexLitGeneric"\n{\n\t"$basetexture" "models\\fallen_squad\\fs_military_lower"\n\t"$no_draw" "1"\n}\n'
    (mat_dir / "fs_invisible.vmt").write_bytes(vmt.encode("utf-8"))


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py soldado", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--juego", help="carpeta de Left 4 Dead 2 (sin ella: L4D2_DIR o las bibliotecas de Steam)")
    ap.add_argument("--vtfcmd", default=os.environ.get("VTFCMD"),
                    help="VTFCmd.exe (sin ella: la variable de entorno VTFCMD o el PATH)")
    ap.add_argument("--registros", type=Path, default=DEC, help="registros de studiomdl (decompilado/)")
    ap.add_argument("--brazalete", type=float, nargs=2, default=[0.22, 0.42], metavar=("DESDE", "HASTA"),
                    help="tramo del brazo con el brazalete (0 hombro, 1 codo)")
    ap.add_argument("--color-brazalete", type=int, nargs=3, default=[175, 28, 24], metavar=("R", "G", "B"))
    ap.add_argument("--oscuro", type=int, nargs=3, default=[26, 28, 31], metavar=("R", "G", "B"),
                    help="uniforme: tono para las zonas oscuras")
    ap.add_argument("--claro", type=int, nargs=3, default=[128, 132, 137], metavar=("R", "G", "B"),
                    help="uniforme: tono para las zonas claras")
    ap.add_argument("--huesos-equipo", nargs="+", default=list(GEAR_BONES),
                    help="huesos del antidisturbios cuyo equipo se recorta")
    ap.add_argument("--sin-compilar", action="store_true", help="solo SMD, QC, texturas y materiales")
    a = ap.parse_args(argv)

    game = None if a.sin_compilar else Juego(a.juego)
    tool = a.vtfcmd or shutil.which("VTFCmd.exe")
    if not tool or not Path(tool).exists():
        raise Fallo("No encuentro VTFCmd.exe: indícalo con --vtfcmd, con la variable de entorno VTFCMD o ponlo en el PATH.")
    casco_y_chaleco(a.huesos_equipo)
    mat_dir = texturas(a, tool)
    material_invisible(mat_dir)
    qc_soldado()
    if not game:
        return
    dst = MOD / "models" / "fallen_squad"
    game.studiomdl(DEC, "fs_soldier", a.registros, dst)
    # El modelo oculto aparte de versiones anteriores ya no se usa: que no acabe en el addon.
    for f in dst.glob("fs_soldier_oculto.*"):
        f.unlink()
        print(f"borrado {f.name} (ya no se usa)")
    print("compilado: " + ", ".join(sorted(f.name for f in dst.glob("fs_soldier*"))))
