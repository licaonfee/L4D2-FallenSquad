"""Soldado y animaciones en Blender, para revisarlos a ojo (py tareas.py blender).

Importa con Blender Source Tools el soldado (decompilado/fs_soldier.qc, con el cuerpo por defecto
visible y las texturas recoloreadas de texturas/) y, como acciones de su armadura, las animaciones
de Bill que usa el addon: las bases y los gestos de cuerpo entero de las secuencias FS_* de
fs_skeleton.qc, y las de moverse, trepar, empujar y morir. Deja en decompilado/blender/:

- fs_soldier.blend: el soldado con sus animaciones como slots de una accion (asi las guarda Source
  Tools en Blender 4.4 y posteriores): se cambia de una a otra con el slot del editor de acciones.
- fs_soldier_galeria.blend: un soldado por animacion, en rejilla, rotulados y en bucle: se abre y
  se reproduce (espacio). Las que desplazan al soldado se dejan en el sitio.
- fs_soldier.glb: el soldado de pie, sin animaciones, en pulgadas (1 unidad de Source = 1 pulgada)
  y con y hacia arriba, para visores y herramientas que leen glTF.

En el .blend, la posicion de reposo (Rest Position) muestra al soldado tumbado: asi esta el SMD de
referencia del comun, y lo ponen de pie las animaciones.

Blender no combina capas como el motor (addlayer, blendlayer, matrices de apuntado): cada accion es
la animacion suelta tal como esta en su SMD. Los gestos delta (disparar y recargar de pie: el SMD
guarda solo la diferencia con la pose de debajo) no se importan porque solos deshacen el cuerpo, y
del culatazo se importa su capa (Melee_Shove_Standing_Rifle_layer), que es la que mueve los brazos.
Las secuencias FS_* completas solo se ven en el juego o en bin\\hlmv.exe (Authoring Tools).

Necesita Blender (4.1 o posterior) con el complemento Blender Source Tools activado. Blender se
busca con --blender, en la variable de entorno BLENDER, en el PATH o en la carpeta de instalacion
por defecto.
"""

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
DEC = HERE / "decompilado"
TEX = HERE / "texturas"

# Cuerpo por defecto de cada grupo de fs_soldier.qc; el resto de piezas queda oculto.
VISIBLES = ("fs_H01_Head_male_01", "U01_UpperBody_military_male_01", "L01_LowerBody_military_male_01", "fs_gear")
# Material del SMD -> textura recoloreada (fs_soldier.qc los renombra con $renamematerial).
TEXTURAS = {"common_military_upper_01": "fs_military_upper.png",
            "common_military_lower_01": "fs_military_lower.png"}
# Animaciones del addon que no salen de las secuencias FS_*: moverse, trepar, empujar y morir.
EXTRA = ("a_Run_RifleN", "a_Walk_RifleN", "a_CrouchWalk_RifleN", "a_Ladder_Ascend", "Idle_Falling",
         "Melee_Shove_Standing_Rifle_layer", "Die_Standing", "Heal_Incap_Crouching")
# Capas de las secuencias FS_* que no son un gesto que mirar (matrices de apuntado, brazos, ruido).
SIN_GESTO = re.compile(r"AimMatrix|_arms$|_layer$|^Idlenoise$")


def leer(path):
    return path.read_text(encoding="utf-8", errors="replace")


def definiciones(qc_text):
    """($animation nombre -> SMD, $sequence nombre -> primera animacion de su cuerpo, secuencias delta)."""
    anims = dict(re.findall(r'^\$animation "([^"]+)" "([^"]+\.smd)"', qc_text, re.M))
    seqs, deltas = {}, set()
    for name, body in re.findall(r'^\$sequence "([^"]+)" \{(.*?)^\}', qc_text, re.M | re.S):
        first = re.search(r'^\s*"([^"]+)"', body, re.M)
        if first:
            seqs[name] = first.group(1)
        if re.search(r"^\s*delta\b", body, re.M):
            deltas.add(name)
    return anims, seqs, deltas


def smd_de(name, anims, seqs, depth=0):
    if name.lower().endswith(".smd"):
        return name
    if name in anims:
        return anims[name]
    if name in seqs and depth < 4:
        return smd_de(seqs[name], anims, seqs, depth + 1)
    return None


def animaciones(dec):
    """(SMD a importar, en orden y sin repetir; nombres sin SMD; gestos delta que se saltan)."""
    skel = leer(dec / "fs_skeleton.qc")
    anims, seqs, deltas = definiciones(skel)
    namvet = dec / "anim_namvet.qc"
    full_anims, full_seqs, full_deltas = definiciones(leer(namvet)) if namvet.exists() else ({}, {}, set())
    full_anims.update(anims)
    full_seqs.update(seqs)
    full_deltas |= deltas
    names = []
    for name, body in re.findall(r'^\$sequence "(FS_[^"]+)" \{(.*?)^\}', skel, re.M | re.S):
        for ref in re.findall(r'"([^"]+)"', body):
            if not SIN_GESTO.search(ref) and ref not in names:
                names.append(ref)
    names += [n for n in EXTRA if n not in names]
    files, missing, skipped = [], [], []
    for n in names:
        if n in full_deltas:  # el SMD guarda solo la diferencia con la pose de debajo
            skipped.append(n)
            continue
        smd = smd_de(n, full_anims, full_seqs)
        path = dec / smd.replace("\\", "/") if smd else None
        if not path or not path.exists():
            missing.append(n)
        elif path not in files:
            files.append(path)
    return files, missing, skipped


def buscar_blender(ruta=None):
    for cand in (ruta, os.environ.get("BLENDER"), shutil.which("blender")):
        if cand and Path(cand).is_file():
            return Path(cand)
    base = Path(os.environ.get("ProgramFiles", r"C:\Program Files")) / "Blender Foundation"
    found = sorted(base.glob("Blender */blender.exe"),
                   key=lambda p: [int(x) for x in re.findall(r"\d+", p.parent.name)])
    if found:
        return found[-1]
    return None


def main(argv):
    from juego import Fallo

    ap = argparse.ArgumentParser(prog="tareas.py blender", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--blender", help="ruta de blender.exe")
    ap.add_argument("--dir", type=Path, default=DEC, help="carpeta de los QC y SMD descompilados")
    ap.add_argument("--salida", type=Path, help="carpeta de salida (por defecto, <dir>/blender)")
    ap.add_argument("--sin-animaciones", action="store_true", help="solo el soldado, sin acciones")
    ap.add_argument("--abrir", action="store_true", help="abre el .blend en Blender al terminar")
    a = ap.parse_args(argv)

    blender = buscar_blender(a.blender)
    if not blender:
        raise Fallo("No se encuentra Blender: pasa --blender ruta\\blender.exe o define BLENDER.")
    qc = a.dir / "fs_soldier.qc"
    if not qc.exists():
        raise Fallo(f"Falta {qc.name} en {a.dir}: genera antes el soldado (py tareas.py soldado).")
    out = a.salida or a.dir / "blender"
    out.mkdir(parents=True, exist_ok=True)
    files, missing, skipped = ([], [], []) if a.sin_animaciones else animaciones(a.dir)
    for n in missing:
        print(f"aviso: sin SMD para {n}")
    if skipped:
        print(f"sin importar {len(skipped)} gestos delta (se suman a otra pose; solo se ven en el juego "
              f"o en hlmv): {', '.join(skipped)}")

    job = {"qc": str(qc), "salida": str(out), "texturas": str(TEX), "visibles": VISIBLES,
           "materiales": TEXTURAS, "animaciones": [str(f) for f in files]}
    job_path = out / "trabajo.json"
    job_path.write_text(json.dumps(job, indent=1), encoding="utf-8")
    print(f"Blender: {blender}")
    print(f"importando el soldado y {len(files)} animaciones...")
    r = subprocess.run([str(blender), "-b", "--python-exit-code", "1", "--python", str(Path(__file__).resolve()),
                        "--", str(job_path)], capture_output=True, text=True, encoding="utf-8", errors="replace")
    # Solo las lineas del script; Source Tools deja trazas de sus handlers al cerrar Blender en -b.
    print("\n".join(ln[3:] for ln in r.stdout.splitlines() if ln.startswith("FS ")))
    if r.returncode != 0:
        (out / "blender.log").write_text(r.stdout + r.stderr, encoding="utf-8")
        raise Fallo(f"Blender fallo (codigo {r.returncode}); salida completa en {out / 'blender.log'}")
    job_path.unlink()
    (out / "fs_soldier.blend1").unlink(missing_ok=True)  # copia de Blender al sobrescribir
    if a.abrir:
        subprocess.Popen([str(blender), str(out / "fs_soldier.blend")])


# --- Dentro de Blender -------------------------------------------------------------------------

def en_blender(job_path):
    import addon_utils
    import bpy

    job = json.loads(Path(job_path).read_text(encoding="utf-8"))
    out = Path(job["salida"])
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    if not addon_utils.enable("io_scene_valvesource", default_set=False):
        raise SystemExit("Error: falta el complemento Blender Source Tools (io_scene_valvesource).")

    bpy.ops.import_scene.smd(filepath=job["qc"], doAnim=False, boneMode="NONE")
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.name = "fs_soldier"
    for o in [o for o in bpy.data.objects if o.type == "MESH" and re.search(r"_lod\d+$", o.name)]:
        bpy.data.objects.remove(o)
    visibles = set(job["visibles"])
    for o in bpy.data.objects:
        if o.type == "MESH":
            hidden = o.name not in visibles
            o.hide_set(hidden)
            o.hide_render = hidden

    for mat_name, png in job["materiales"].items():
        mat, img = bpy.data.materials.get(mat_name), Path(job["texturas"]) / png
        if not mat or not img.exists():
            print(f"FS aviso: sin textura para {mat_name}")
            continue
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(str(img))
        mat.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    ok = 0
    for smd in job["animaciones"]:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = arm
        arm.select_set(True)
        try:
            bpy.ops.import_scene.smd(filepath=smd, append="VALIDATE", boneMode="NONE")
            ok += 1
        except RuntimeError as e:
            print(f"FS aviso: {Path(smd).name}: {e}")
    # Source Tools en Blender 4.4+ guarda cada animacion como un slot de una sola accion.
    ad = arm.animation_data
    slots = list(ad.action.slots) if ad and ad.action else []
    if slots:
        bpy.ops.object.mode_set(mode="OBJECT")
        ad.action_slot = slots[0]
        bag = ad.action.layers[0].strips[0].channelbag(slots[0])
        end = max((k.co.x for fc in bag.fcurves for k in fc.keyframe_points), default=1)
        bpy.context.scene.frame_start, bpy.context.scene.frame_end = 0, int(end)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.wm.save_as_mainfile(filepath=str(out / "fs_soldier.blend"))
    shown = [o.name for o in bpy.data.objects if o.type == "MESH" and o.name in visibles]
    print(f"FS armadura: {len(arm.data.bones)} huesos; piezas visibles: {', '.join(shown)}")
    print(f"FS animaciones: {ok} de {len(job['animaciones'])}, como slots de la accion "
          f"{ad.action.name if slots else '-'}: {', '.join(s.name_display for s in slots)}")
    if slots:
        n = galeria(arm, visibles, out / "fs_soldier_galeria.blend")
        print(f"FS galeria: {n} soldados, uno por animacion, en {out / 'fs_soldier_galeria.blend'}")
        bpy.ops.wm.open_mainfile(filepath=str(out / "fs_soldier.blend"))
        arm = bpy.data.objects["fs_soldier"]
    de_pie = exportar_glb(arm, visibles, out / "fs_soldier.glb")
    print(f"FS glb: {de_pie}")
    print(f"FS escrito: {out / 'fs_soldier.blend'} y {out / 'fs_soldier.glb'}")


def galeria(arm, visibles, path, cols=5, paso=100.0, deriva=30.0):
    """Guarda en path una copia con un soldado por animacion, en rejilla, rotulado y en bucle.

    Las animaciones que desplazan al soldado (correr, andar, trepar) se dejan en el sitio: a la
    pelvis se le quita el avance lineal entre el primer y el ultimo fotograma.
    """
    import math

    import bpy

    sc = bpy.context.scene
    sc.render.fps = 30
    for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name not in visibles]:
        bpy.data.objects.remove(o)
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    act = arm.animation_data.action
    strip = act.layers[0].strips[0]
    pelvis = 'pose.bones["ValveBiped.Bip01_Pelvis"].location'
    largo = 1
    slots = list(act.slots)
    for i, slot in enumerate(slots):
        bag = strip.channelbag(slot)
        keys = [k.co.x for fc in bag.fcurves for k in fc.keyframe_points]
        t0, t1 = min(keys, default=0), max(keys, default=1)
        largo = max(largo, int(t1))
        en_sitio = False
        loc = [fc for fc in bag.fcurves if fc.data_path == pelvis]
        drift = [fc.evaluate(t1) - fc.evaluate(t0) for fc in loc]
        if t1 > t0 and math.sqrt(sum(d * d for d in drift)) > deriva:
            en_sitio = True
            for fc, d in zip(loc, drift):
                for k in fc.keyframe_points:
                    s = d * (k.co.x - t0) / (t1 - t0)
                    k.co.y -= s
                    k.handle_left.y -= s
                    k.handle_right.y -= s
        for fc in bag.fcurves:
            fc.modifiers.new("CYCLES")

        a = arm if i == 0 else arm.copy()
        if i:
            sc.collection.objects.link(a)
            for m in meshes:
                c = m.copy()
                sc.collection.objects.link(c)
                c.parent = a
                for md in c.modifiers:
                    if md.type == "ARMATURE":
                        md.object = a
        a.animation_data.action = act
        a.animation_data.action_slot = slot
        a.location = ((i % cols) * paso, -(i // cols) * paso * 1.2, 0)
        a.hide_set(True)

        txt = bpy.data.curves.new(f"rotulo_{i}", "FONT")
        txt.body = slot.name_display + (" (en el sitio)" if en_sitio else "") + f"\n{int(t1) + 1} fotogramas"
        txt.size, txt.align_x = 6.0, "CENTER"
        label = bpy.data.objects.new(f"rotulo_{slot.name_display}", txt)
        sc.collection.objects.link(label)
        label.location = (a.location.x, a.location.y - 35, 0.5)  # en el suelo, delante de los pies
        label.rotation_euler = (0, 0, 0)

    sc.frame_start, sc.frame_end = 0, largo
    filas = (len(slots) + cols - 1) // cols
    centro = ((cols - 1) * paso / 2, -(filas - 1) * paso * 1.2 / 2, 25)
    from mathutils import Euler
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type == "VIEW_3D":
                sp = area.spaces[0]
                sp.shading.type, sp.shading.color_type = "SOLID", "TEXTURE"
                sp.region_3d.view_perspective = "PERSP"
                sp.region_3d.view_location = centro
                sp.region_3d.view_rotation = Euler((math.radians(55), 0, 0)).to_quaternion()
                sp.region_3d.view_distance = cols * paso * 1.7
                sp.clip_end = 10000
    bpy.ops.wm.save_as_mainfile(filepath=str(path))
    return len(slots)


def exportar_glb(arm, visibles, path):
    """Exporta el cuerpo por defecto de pie, sin animaciones (se llama despues de guardar el .blend).

    El SMD de referencia del comun esta tumbado a lo largo de -Y con la pelvis en el origen: lo ponen
    de pie las animaciones. Para el glTF se pone de pie la pelvis como en el primer fotograma de la
    pose de reposo de pie, se dejan brazos y piernas en la pose de referencia y eso pasa a ser la
    pose de reposo de la armadura (malla y huesos).
    """
    import bpy

    ad = arm.animation_data
    pelvis = arm.pose.bones["ValveBiped.Bip01_Pelvis"]
    base = next((s for s in (ad.action.slots if ad and ad.action else [])
                 if s.name_display == "a_NamVet_Reload_Rifle_Standing"), None)
    if not base:
        return "sin pose de pie (falta a_NamVet_Reload_Rifle_Standing): se exporta tumbado"
    ad.action_slot = base
    bpy.context.scene.frame_set(0)
    m = pelvis.matrix.copy()
    ad.action = None
    for pb in arm.pose.bones:
        pb.matrix_basis.identity()
    m.translation.x = m.translation.y = 0
    pelvis.matrix = m
    bpy.context.view_layer.update()

    meshes = [o for o in bpy.data.objects if o.type == "MESH" and o.name in visibles]
    for o in meshes:
        o.hide_set(False)
        bpy.context.view_layer.objects.active = o
        for md in [md for md in o.modifiers if md.type == "ARMATURE"]:
            bpy.ops.object.modifier_apply(modifier=md.name)
        o.modifiers.new("Armature", "ARMATURE").object = arm
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    bpy.ops.pose.armature_apply(selected=False)
    bpy.ops.object.mode_set(mode="OBJECT")

    bpy.ops.object.select_all(action="DESELECT")
    for o in [arm, *meshes]:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(path), use_selection=True, export_animations=False,
                              export_yup=True)
    zs = [(o.matrix_world @ v.co).z for o in meshes for v in o.data.vertices]
    return f"de pie, {max(zs) - min(zs):.1f} pulgadas de alto (de {min(zs):.1f} a {max(zs):.1f})"


if __name__ == "__main__" and "bpy" in sys.modules:
    en_blender(sys.argv[sys.argv.index("--") + 1])
