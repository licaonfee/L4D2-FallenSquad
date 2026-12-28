"""Mide en el juego el dano que hacen los soldados y lo que aguantan contra los cuatro bots.

Usa herramientas/medir_dano.nut. Abre Left 4 Dead 2 en el mapa, pasa a espectador, lanza las
pruebas, resume los resultados por soldado y cierra el juego dejando todo como estaba. Usa el addon
instalado (compila antes) y el config.txt del mod tal como este. Ver docs/desarrollo.md.

Modos:
  fijo      bots quietos que no responden: dano por segundo de cada soldado, sin mas.
  duelo     cada soldado solo contra los bots, que se defienden: cuanto aguanta.
  escuadra  todos los soldados a la vez, ocultos y con el ataque preparado, como en una
            emboscada: quien dispara primero, quien recibe el fuego y cuanto dura cada uno.

Ejemplos:
  py tareas.py medir                                       3 emboscadas de la escuadra
  py tareas.py medir --modo fijo --soldados fusilero/ak47 asalto/escopeta
  py tareas.py medir --modo duelo --soldados asalto/escopeta --repeticiones 5
  py tareas.py medir --dificultad impossible --salida resultados/medida.csv
  py tareas.py medir --modo duelo --registrar               guardada tambien en pruebas/<version>/

Guarda una fila por soldado y prueba en resultados/<version>/medir_<fecha>_<modo>.csv, con su
_info.json (version del addon y parametros). Con --registrar los copia a pruebas/<version>/, de
donde los lee py tareas.py graficos.
"""

import argparse
import csv
import json
import math
import re
import shutil
import time
from datetime import datetime
from pathlib import Path

from juego import (ROOT, Fallo, Juego, entero_entre, errores, escribir_ascii, esperar_cierre, imprimir_errores,
                   juego_abierto, steam_exe, tabla, version_addon)

SOLDADOS = ["granadero/lanzagranadas", "francotirador/caza", "asalto/escopeta", "fusilero/m16"]
DURACION = {"fijo": 30, "duelo": 90, "escuadra": 120}
COLS = ["Prueba", "Modo", "Duracion", "Ataque", "Soldado", "PrimerDisparo", "Vivo", "Muere", "DanoHecho",
        "Impactos", "Disparos", "DanoHechoSeg", "Recibido", "Vida", "Bruto", "RecibidoSeg", "Absorbido"]


def rango_txt(values, dec=1):
    v = sorted(x for x in values if x >= 0)
    if not v:
        return "-"
    lo, hi = f"{v[0]:.{dec}f}", f"{v[-1]:.{dec}f}"
    return lo if lo == hi else f"{lo} - {hi}"


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py medir", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--modo", choices=("fijo", "duelo", "escuadra"), default="escuadra")
    ap.add_argument("--soldados", nargs="+", default=SOLDADOS,
                    help="rol/arma, con los nombres internos (Roles y Weapons de fallen_squad/loadout.nut)")
    ap.add_argument("--repeticiones", type=entero_entre(1, 50), default=3)
    ap.add_argument("--duracion", type=entero_entre(0, 600), default=0,
                    help="segundos por prueba; 0 = 30 en fijo, 90 en duelo, 120 en escuadra")
    ap.add_argument("--mapa", default="c1m2_streets")
    ap.add_argument("--dificultad", choices=("easy", "normal", "hard", "impossible"), default="normal")
    ap.add_argument("--flujo", type=entero_entre(0, 100), default=30, help="punto del recorrido del mapa (0-100)")
    ap.add_argument("--salida", type=Path, help="archivo CSV (por defecto resultados/<version>/medir_<fecha>_<modo>.csv)")
    ap.add_argument("--registrar", action="store_true", help="copia el CSV y su _info.json a pruebas/<version>/")
    ap.add_argument("--dejar-abierto", action="store_true", help="no cierra el juego (la prueba se para igualmente)")
    ap.add_argument("--juego", help="carpeta de Left 4 Dead 2")
    a = ap.parse_args(argv)

    game = Juego(a.juego)
    game.comprobar_addon()
    if juego_abierto():
        raise Fallo("Cierra Left 4 Dead 2: la prueba abre su propia partida.")
    steam_exe()
    for s in a.soldados:
        if not re.fullmatch(r"[a-z0-9_]+/[a-z0-9_]+", s):
            raise Fallo(f"Soldado mal escrito: '{s}' (usa rol/arma, por ejemplo asalto/escopeta).")
    dur = a.duracion or DURACION[a.modo]
    version = version_addon()
    started = datetime.now()
    if a.registrar and not version:
        raise Fallo("No encuentro addonversion en fallen_squad/addoninfo.txt: no se puede registrar.")
    out = a.salida or ROOT / "resultados" / (version or "sin_version") / f"medir_{started:%Y%m%d_%H%M}_{a.modo}.csv"

    # Cola de pruebas para FSMRun.
    items = ['["{}", "{}"]'.format(*s.split("/")) for s in a.soldados]
    groups = [", ".join(items)] if a.modo == "escuadra" else items
    tests = [f'{{ mode = "{a.modo}", soldiers = [{g}], len = {dur}.0 }}' for g in groups for _ in range(a.repeticiones)]
    total = len(tests) * dur

    # Archivos de la prueba: todos empiezan por fs_medir y se borran al final (o con py tareas.py limpiar).
    here = Path(__file__).resolve().parent
    files = {
        game.vscripts / "fs_medir.nut": (here / "medir_dano.nut").read_text(encoding="utf-8"),
        game.vscripts / "fs_medir_cola.nut": "FSMRun([\n\t" + ",\n\t".join(tests) + "\n]);\n",
        game.cfg / "fs_medir_0.cfg": "sb_all_bot_game 1\r\njointeam 1\r\n",
        game.cfg / "fs_medir_1.cfg": f"director_stop\r\nscript_execute fs_medir\r\nscript FSMSetup({a.flujo})\r\nscript_execute fs_medir_cola\r\n",
        game.cfg / "fs_medir_fin.cfg": "script FSMStop()\r\nsb_stop 0\r\nsb_all_bot_game 0\r\nsv_infinite_ammo 0\r\ndirector_start\r\nsv_cheats 0\r\n",
        game.cfg / "fs_medir_salir.cfg": "exec fs_medir_fin\r\nquit\r\n",
    }

    con = game.consola()
    backup = game.respaldo_cfg("medir")
    launched = False
    lines = []
    try:
        for path, text in files.items():
            escribir_ascii(path, text)
        print(f"Abriendo {a.mapa} ({a.dificultad}): {len(tests)} pruebas de {a.modo}, "
              f"unos {math.ceil((total + 120) / 60)} min en total.")
        game.lanzar("-insecure", "-windowed", "-novid", "-condebug", "+sv_cheats", "1",
                    "+z_difficulty", a.dificultad, "+map", a.mapa)
        launched = True
        # El mod avisa al cargar sus scripts; "Map:" sale despues, con el mapa ya cargado.
        deadline = time.monotonic() + 240
        active = ready = False
        while not ready and time.monotonic() < deadline:
            time.sleep(3)
            for line in con.leer():
                lines.append(line)
                if re.match(r"\[FallenSquad\] modo \w+: activo", line):
                    active = True
                if line.startswith("Map: "):
                    ready = True
        if not ready:
            raise Fallo("El mapa no cargó en 4 minutos.")
        if not active:
            raise Fallo("El mod no está activo (busca '[FallenSquad] modo' en console.log).")
        time.sleep(10)
        game.enviar("fs_medir_0.cfg")
        time.sleep(8)
        game.enviar("fs_medir_1.cfg")

        # Espera los resultados y los va mostrando.
        deadline = time.monotonic() + total + 180
        done = False
        while not done and time.monotonic() < deadline:
            time.sleep(5)
            if not juego_abierto():
                raise Fallo("El juego se ha cerrado durante la prueba.")
            for line in con.leer():
                lines.append(line)
                if re.match(r"FSM (ZONA|COLA|PRUEBA|ERROR)", line):
                    print("  " + line[4:])
                if line.startswith("Map: "):
                    raise Fallo("El mapa se ha reiniciado (murieron los bots o cambió la dificultad): la prueba se pierde.")
                if line.startswith("FSM FIN"):
                    done = True
        if not done:
            print("AVISO: la prueba no terminó a tiempo; se muestran los resultados que haya.")
    finally:
        if launched and juego_abierto():
            if a.dejar_abierto:
                game.enviar("fs_medir_fin.cfg")
                time.sleep(3)
            else:
                game.enviar("fs_medir_salir.cfg")
                esperar_cierre(30)
        lines += con.leer(final=True)
        for path in files:
            path.unlink(missing_ok=True)

    # Errores del mod o de la prueba, con las lineas que los siguen.
    imprimir_errores(errores(lines, r"\[FallenSquad\] ERROR|AN ERROR HAS OCCURED|line = "))

    # Resultados: una fila por soldado y prueba. Absorbido = % del dano que le llega y no le quita
    # vida (chaleco del asalto y topes por golpe de LimitDamage).
    rows = []
    for line in lines:
        if not line.startswith("FSM DATO;"):
            continue
        f = line.split(";")
        alive, real, raw = float(f[7]), float(f[12]), float(f[14])
        rows.append({
            "Prueba": int(f[1]), "Modo": f[2], "Duracion": float(f[3]), "Ataque": float(f[4]), "Soldado": f[5],
            "PrimerDisparo": float(f[6]), "Vivo": alive, "Muere": f[8] == "1", "DanoHecho": int(f[9]),
            "Impactos": int(f[10]), "Disparos": int(f[11]), "DanoHechoSeg": round(float(f[9]) / max(alive, 0.1), 2),
            "Recibido": real, "Vida": int(f[13]), "Bruto": raw, "RecibidoSeg": round(real / max(alive, 0.1), 1),
            "Absorbido": round(100 * (1 - real / raw)) if raw > real else 0})
    if not rows:
        print("No hay resultados.")
        backup.comparar()
        return
    # Una fila por soldado y prueba, y con que se midio (lo leen los graficos).
    out.parent.mkdir(parents=True, exist_ok=True)
    with open(out, "w", encoding="utf-8", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=COLS, lineterminator="\n")
        w.writeheader()
        w.writerows(rows)
    info = {"version": version or "?", "fecha": started.strftime("%Y-%m-%d %H:%M"), "modo": a.modo,
            "soldados": a.soldados, "repeticiones": a.repeticiones, "duracion_s": dur, "mapa": a.mapa,
            "dificultad": a.dificultad, "flujo": a.flujo}
    info_path = out.with_name(out.stem + "_info.json")
    info_path.write_text(json.dumps(info, indent=2, ensure_ascii=False) + "\n", encoding="utf-8", newline="\n")
    print(f"Filas guardadas en {out} (y {info_path.name})")
    if a.registrar:
        dest = ROOT / "pruebas" / version
        dest.mkdir(parents=True, exist_ok=True)
        shutil.copy2(out, dest)
        shutil.copy2(info_path, dest)
        print(f"Registrada en pruebas/{version}/{out.name}. Gráficos: py tareas.py graficos")

    print("\nPor prueba:")
    print(tabla([dict(r, **{
        "1er disparo": "-" if r["PrimerDisparo"] < 0 else r["PrimerDisparo"],
        "Vivo s": f"{r['Vivo']:.1f} s" + (" (muere)" if r["Muere"] else ""),
        "Impactos/disparos": f"{r['Impactos']}/{r['Disparos']}"}) for r in rows],
        ["Prueba", "Modo", "Soldado", "1er disparo", ("Vivo s", "Vivo"), ("DanoHechoSeg", "Hace/s"),
         "Impactos/disparos", ("RecibidoSeg", "Recibe/s"), ("Absorbido", "Absorbido %")]))
    print("\nResumen por soldado (mínimo - máximo):")
    groups = {}
    for r in rows:
        groups.setdefault((r["Modo"], r["Soldado"]), []).append(r)
    print(tabla([{
        "Modo": modo, "Soldado": soldado, "Pruebas": len(g),
        "1er disparo (s)": rango_txt([r["PrimerDisparo"] for r in g]),
        "Vivo (s)": rango_txt([r["Vivo"] for r in g], 0),
        "Hace/s": rango_txt([r["DanoHechoSeg"] for r in g], 2),
        "Recibe/s": rango_txt([r["RecibidoSeg"] for r in g], 0),
        "Absorbido %": rango_txt([r["Absorbido"] for r in g], 0)} for (modo, soldado), g in groups.items()],
        ["Modo", "Soldado", "Pruebas", "1er disparo (s)", "Vivo (s)", "Hace/s", "Recibe/s", "Absorbido %"]))

    # Lo que no debe cambiar una prueba.
    backup.comparar()
