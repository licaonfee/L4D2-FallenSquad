"""Bateria de pruebas de la IA de los soldados (herramientas/bateria.nut).

Pruebas: puertas, escalada, retirada, combate (con los parados bajo fuego), coste de los scripts,
rush, partida natural y campana (los bots juegan una campana entera, solo si se pide). Abre Left 4 Dead 2, recorre los mapas, guarda los resultados en CSV, los
compara con una ejecucion anterior y cierra el juego dejando todo como estaba. Usa el addon
instalado (compila antes) y el config.txt del mod tal como este. Con --registrar copia los CSV a
pruebas/<version>/ (la de fallen_squad/addoninfo.txt), el registro por version del repositorio;
los graficos salen de ahi con py tareas.py graficos. Ver docs/pruebas.md y docs/desarrollo.md.

Ejemplos:
  py tareas.py bateria                                     completa: ~2-3 h
  py tareas.py bateria --rapida                            puertas, retirada y combate en c1m2: ~15 min
  py tareas.py bateria --pruebas puertas retirada --mapas c1m2_streets
  py tareas.py bateria --referencia pruebas/0.5/bateria_20270101_1200_resumen.csv
  py tareas.py bateria --registrar                         completa y guardada en pruebas/<version>/
  py tareas.py bateria --rehacer resultados/0.5/bateria_20270101_1200_registro.txt
  py tareas.py bateria --pruebas campana --campana c2          Dark Carnival entera: ~45-75 min

Los resultados van a resultados/<version>/ (fuera del repositorio).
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
                   juego_abierto, num, steam_exe, tabla, version_addon)
from metricas import META, VIDA_GRUPO

PRUEBAS = ("puertas", "escalada", "retirada", "combate", "coste", "rush", "natural", "campana")
# La campana no entra en la bateria completa: dura una hora y no usa --mapas, sino sus mapas en orden.
CAMPANAS = {
    "c2": ("c2m1_highway", "c2m2_fairground", "c2m3_coaster", "c2m4_barns", "c2m5_concert"),
    "c6": ("c6m1_riverbank", "c6m2_bedlam", "c6m3_port"),
    "c8": ("c8m1_apartment", "c8m2_subway", "c8m3_sewers", "c8m4_interior", "c8m5_rooftop"),
}
CAMP_MIN = 20       # minutos como mucho por mapa
CAMP_MIN_FINAL = 35  # en el final de la campana
WORKSHOP_ESPERA = 90    # s tras el primer mapa antes de cargarlo otra vez (ver open_map)
WORKSHOP_ESPERA2 = 60   # s mas si Left 4 Bots 2 esta activo y aun no aparece
L4B2 = "3022416274"     # Left 4 Bots 2 en el Workshop
# Addons que necesita la prueba campana (solo para desarrollar: el mod no los usa) y los que no
# pueden estar activos a la vez (Left 4 Bots v1 trae los mismos scripts que Left 4 Bots 2).
CAMP_ADDONS = {L4B2: "Left 4 Bots 2", "2634208272": "Left 4 Lib"}
CAMP_CHOCAN = {"2279814689": "Left 4 Bots (v1)"}
MAPAS = ("c1m2_streets", "c2m1_highway", "c8m1_apartment")
SQUAD = '[["granadero", "lanzagranadas"], ["francotirador", "caza"], ["asalto", "escopeta"], ["fusilero", "m16"]]'
ECO = re.compile(r"^FSB (EMPIEZA|PUERTAS|ESCALADA|AVISO|ERROR|PARADO|PUERTA PROTEGIDA|CADAVER|EMPUJON|CAMPANA|BOTON|FRANCO|"
                 r"PUERTA REFUGIO)|^FSM (ZONA|PRUEBA|ERROR)")
# try: tras cargar un mapa puede no estar cargado alguno de los dos scripts.
FIN = ("script try { FSBStop() } catch (e) {}\r\nscript try { FSMStop() } catch (e) {}\r\nsb_stop 0\r\n"
       "sb_all_bot_game 0\r\nsv_infinite_ammo 0\r\ndirector_no_specials 0\r\ndirector_start\r\nsv_cheats 0\r\n")

# Metricas de combate que van a la prueba "parados" (bots quietos bajo fuego).
PARADOS = ("vida_soldados_s", "parados", "parados_por10min", "sin_disparar_pct", "puertas_en_combate", "enganches")


def mediana(v):
    v = sorted(v)
    n = len(v)
    if n == 0:
        return None
    return v[n // 2] if n % 2 else (v[n // 2 - 1] + v[n // 2]) / 2


class Bateria:
    def __init__(self, args, juego=True):
        self.a = args
        # Sin juego solo sirve para rows() y summary() sobre un registro ya guardado (--rehacer).
        self.game = Juego(args.juego) if juego else None
        self.con = self.game.consola() if juego else None
        self.all = []           # (mapa, prueba, linea) de todo lo leido de la consola
        self.last = []
        self.map = ""
        self.test = ""
        self.launched = False
        self.files = {}         # archivos que se dejan al juego: se borran al final
        self.workshop = []      # addons del Workshop activos al lanzar el juego
        self.l4b = None         # Left 4 Bots 2: -1 no esta, 0/1 su ajuste automation (ver FSBHola)
        reps = args.repeticiones
        self.plan = {
            "puertas": ("director_stop\r\nscript FSBPuertas(12)", 400),
            "escalada": ("director_stop\r\nscript FSBEscalada(8)", 300),
            "retirada": (f"director_stop\r\nscript FSBRetirada({reps})", 60 + 420 * reps),
            "combate": ("director_stop\r\nscript_execute fs_bat_medir\r\nscript FSMSetup(30)\r\n"
                        + ("script ::FSB.hold <- false\r\nscript ::FSM.follow <- true\r\n" if args.sin_devolver else "")
                        + "script_execute fs_bat_cola\r\nscript FSBCombate()", 240 + 135 * reps),
            "coste": ("director_stop\r\nscript_execute fs_bat_medir\r\nscript FSMSetup(30)\r\nscript FSBCoste(180)", 420),
            "rush": (f"director_start\r\nsb_stop 0\r\nscript FSBRush({reps})", 60 + 270 * reps),
            "natural": ("director_start\r\nsb_stop 0\r\nscript FSBNatural(18)", 18 * 60 + 120),
        }
        self.typical = {"puertas": 200, "escalada": 160, "retirada": 280 * reps, "combate": 125 * reps,
                        "coste": 260, "rush": 200 * reps, "natural": 720}

    # ------------------------------------------------------------ juego

    def write_files(self):
        here = Path(__file__).resolve().parent
        combat = ",\n\t".join(f'{{ mode = "escuadra", soldiers = {SQUAD}, len = 120.0 }}'
                              for _ in range(self.a.repeticiones))
        vs, cfg = self.game.vscripts, self.game.cfg
        self.files = {
            vs / "fs_bat.nut": (here / "bateria.nut").read_text(encoding="utf-8"),
            vs / "fs_bat_medir.nut": (here / "medir_dano.nut").read_text(encoding="utf-8"),
            vs / "fs_bat_cola.nut": f"FSMRun([\n\t{combat}\n]);\n",
            cfg / "fs_bat_hola.cfg": "script_execute fs_bat\r\nscript FSBHola()\r\n",
            cfg / "fs_bat_espectador.cfg": "jointeam 1\r\n",
            cfg / "fs_bat_fin.cfg": FIN,
            cfg / "fs_bat_salir.cfg": "exec fs_bat_fin\r\nquit\r\n",
        }
        for path, text in self.files.items():
            escribir_ascii(path, text)

    def write_cfg(self, name, text):
        path = self.game.cfg / name
        escribir_ascii(path, text + "\r\n")
        self.files[path] = None

    def get_lines(self):
        if not juego_abierto():
            raise Fallo("El juego se ha cerrado.")
        out = []
        for line in self.con.leer():
            if line == "":
                continue
            self.all.append((self.map, self.test, line))
            if ECO.search(line):
                print("    " + line)
            out.append(line)
        self.last = out

    def wait_line(self, pattern, seconds, allow_map=False):
        """Espera una linea que cumpla pattern; devuelve la linea, "reinicio" si se carga un mapa o se
        reinicia la ronda (al caer todos el juego vuelve a empezar el mapa sin cargarlo: solo se ve que
        se inicializan otra vez los scripts), o None."""
        rx = re.compile(pattern)
        deadline = time.monotonic() + seconds
        while time.monotonic() < deadline:
            time.sleep(2)
            self.get_lines()
            for line in self.last:
                if rx.search(line):
                    return line
                if not allow_map and (line.startswith("Map: ") or line.startswith("Enabled ScriptMode for ")):
                    return "reinicio"
        return None

    def open_map(self, m):
        self.map, self.test = m, "(carga)"
        workshop = set()
        if not self.launched:
            workshop = self.game.addons_workshop()
            self.workshop = sorted(workshop)
            self.game.lanzar("-insecure", "-windowed", "-novid", "-condebug", "+sv_cheats", "1",
                             "+sb_all_bot_game", "1", "+z_difficulty", self.a.dificultad, "+map", m)
            self.launched = True
            wait = 240
        else:
            self.write_cfg("fs_bat_mapa.cfg", f"sb_all_bot_game 1\r\nmap {m}")
            self.game.enviar("fs_bat_mapa.cfg")
            wait = 150
        t0 = time.monotonic()
        active = ready = False
        while not ready and time.monotonic() < t0 + wait:
            time.sleep(3)
            if not juego_abierto():
                if time.monotonic() - t0 > 90:
                    raise Fallo("El juego no arranca (o se ha cerrado).")
                continue
            self.get_lines()
            for line in self.last:
                if re.match(r"\[FallenSquad\] modo \w+: activo", line):
                    active = True
                if line.startswith(f"Map: {m}"):
                    ready = True
                if re.search(r"map load failed|not found", line, re.I) and m.lower() in line.lower():
                    return f"El mapa {m} no existe."
        if not ready:
            return f"El mapa {m} no cargó a tiempo."
        if not active:
            return f"El mod no está activo en {m} (busca '[FallenSquad] modo' en console.log)."
        if workshop:
            # El mapa de +map carga antes de que el juego monte los addons del Workshop (lo hace un
            # rato despues, sin avisar en la consola): se espera y se carga el mapa otra vez.
            print(f"    espero {WORKSHOP_ESPERA} s a que el juego monte los addons del Workshop ({len(workshop)}) "
                  "y vuelvo a cargar el mapa")
            time.sleep(WORKSHOP_ESPERA)
            return self.open_map(m)
        time.sleep(15)
        return None

    def hello(self):
        self.game.enviar("fs_bat_hola.cfg")
        line = self.wait_line(r"^FSB HOLA", 20, allow_map=True)
        m = re.search(r"supervivientes=(\d+) bots=(\d+)", line or "")
        k = re.search(r"l4b=(-?\d+)", line or "")
        if k:
            self.l4b = int(k.group(1))
        return (int(m.group(1)), int(m.group(2)), line) if m else (0, 0, "")

    def ready_map(self, m):
        """Carga el mapa y deja la partida lista: 4 bots supervivientes y el jugador de espectador (con
        un humano en la partida, el juego lleva junto a el a los bots que se quedan lejos)."""
        retry = True
        for _ in range(3):
            err = self.open_map(m)
            if err:
                return err
            s, b, line = self.hello()
            if self.l4b == -1 and L4B2 in self.workshop and retry:
                retry = False
                print(f"    Left 4 Bots 2 aún no está montado: espero {WORKSHOP_ESPERA2} s y vuelvo a cargar el mapa")
                time.sleep(WORKSHOP_ESPERA2)
                continue
            if s < 4:
                print(f"    solo hay {s} supervivientes; vuelvo a cargar el mapa")
                continue
            if "especiales_en_emboscada=1" in line:
                print("    AVISO: specials_in_ambush = 1 en config.txt: la retirada no mide los especiales.")
            # Al cambiar de mapa el jugador puede seguir de espectador o volver a jugar.
            if b == 4:
                return None
            self.game.enviar("fs_bat_espectador.cfg")
            time.sleep(5)
            s, b, line = self.hello()
            if b == 4 and s >= 4:
                return None
            print(f"    quedan {s} supervivientes y {b} bots (se esperaban 4); vuelvo a cargar el mapa")
        return f"No consigo 4 supervivientes en {m}."

    def after_transition(self, m):
        """Tras el cambio de mapa del juego (llegaron al refugio): deja la partida lista sin cargarlo."""
        self.map, self.test = m, "(carga)"
        time.sleep(15)
        for _ in range(2):
            s, b, _line = self.hello()
            if s >= 4 and b == 4:
                return None
            self.game.enviar("fs_bat_espectador.cfg")
            time.sleep(5)
        return self.ready_map(m)  # sin 4 bots: se carga el mapa de nuevo

    def camp_data(self, m, attempt):
        """Datos que ha escrito FSBCampana para este mapa e intento."""
        out = {}
        for mapa, test, line in self.all:
            f = line.split(";")
            if test == "campana" and mapa == m and line.startswith("FSB DATO;campana;") and f[2] == str(attempt):
                out[f[3]] = float(f[4])
        return out

    def wait_map(self, m, seconds):
        """Espera a que el juego cargue el mapa m (puede haber llegado ya con la ultima linea leida)."""
        # Por el comienzo: en la lista de la campana puede faltar el final del nombre (c2m2_fairground).
        return self.last_map().startswith(m) or self.wait_line(rf"^Map: {m}", seconds, allow_map=True) is not None

    def last_map(self):
        for line in reversed(self.last):
            if line.startswith("Map: "):
                return line[5:].split()[0]
        return ""

    def camp_maps(self):
        """Mapas de la campana, desde --desde (nombre o su comienzo, p. ej. c8m5) si se indica."""
        maps = CAMPANAS[self.a.campana]
        if not self.a.desde:
            return maps
        for i, m in enumerate(maps):
            if m.startswith(self.a.desde):
                return maps[i:]
        raise Fallo(f"--desde {self.a.desde}: no es un mapa de {self.a.campana} ({', '.join(maps)}).")

    def run_campaign(self, status):
        """Campana: cada mapa en orden con FSBCampana, una vez. Al llegar sigue con el cambio de mapa del
        juego (conserva vida y objetos). Si caen los cuatro, lo apunta (caen_todos, y cuanto del dano
        recibido hizo el escuadron) y carga el siguiente; tambien si no llegan a tiempo o no cambia de
        mapa. El final tiene mas tiempo (CAMP_MIN_FINAL): los de bidones son lentos con bots."""
        maps = self.camp_maps()
        here = None  # mapa ya cargado por el juego
        for i, m in enumerate(maps):
            nxt = maps[i + 1] if i + 1 < len(maps) else None
            limit = CAMP_MIN if nxt else CAMP_MIN_FINAL
            print(f"[{datetime.now():%H:%M}] {m} / campana")
            err = self.after_transition(m) if here == m else self.ready_map(m)
            here = None
            if err:
                print(f"    ERROR: {err}")
                status.append({"Mapa": m, "Prueba": "campana", "Resultado": err})
                continue
            self.test = "campana"
            self.write_cfg("fs_bat_prueba.cfg", f"director_start\r\nsb_stop 0\r\nscript FSBCampana({limit}, 1)")
            self.game.enviar("fs_bat_prueba.cfg")
            line = self.wait_line(r"^FSB FIN campana", limit * 60 + 120)
            d = self.camp_data(m, 1)
            if line == "reinicio":
                # Sin el final de la prueba: cambio de mapa o ronda reiniciada (caen todos). En un cambio
                # de mapa los scripts se inicializan antes de la linea "Map:": se espera por ella (90 s).
                cur = self.last_map()
                if not cur:
                    got = self.wait_line(r"^Map: ", 90, allow_map=True)
                    cur = got[5:].split()[0] if got else ""
                if nxt and cur.startswith(nxt):
                    status.append({"Mapa": m, "Prueba": "campana", "Resultado": "ok (llegan; sin datos del final)"})
                    here = nxt
                else:
                    print("    el mapa se reinició a media prueba (¿caen todos?): paso al siguiente")
                    status.append({"Mapa": m, "Prueba": "campana", "Resultado": "el mapa se reinició"})
                continue
            if line is None:
                print(f"    ERROR: no terminó en {limit} min")
                status.append({"Mapa": m, "Prueba": "campana", "Resultado": f"no terminó en {limit} min"})
                continue
            if d.get("llegan") == 1:
                status.append({"Mapa": m, "Prueba": "campana", "Resultado": "ok"})
                if nxt and self.wait_map(nxt, 90):
                    here = nxt
                continue
            if d.get("caen_todos") == 1:
                pct = d.get("dano_escuadron_pct")
                print("    caen los cuatro" + (f" (el escuadrón hizo el {pct:.0f} % del daño que recibieron)" if pct is not None else "")
                      + ("; paso al siguiente" if nxt else ""))
                status.append({"Mapa": m, "Prueba": "campana", "Resultado": "caen los cuatro"})
                continue
            status.append({"Mapa": m, "Prueba": "campana", "Resultado": f"no llegan en {limit} min"})

    def run(self, order):
        runs = [(m, t) for m in self.a.mapas for t in order if t != "campana"
                for _ in range(self.a.repeticiones_natural if t == "natural" else 1)]
        est = sum(45 + min(self.plan[t][1], self.typical[t]) for _, t in runs)
        if "campana" in order:
            est += 60 * 60
        where = f" en {', '.join(self.a.mapas)}, {len(runs)} tandas" if runs else ""
        print(f"Batería: {', '.join(order)}{where} ({self.a.dificultad}), unos {math.ceil(est / 60)} min."
              + (f" Campaña {self.a.campana}: {', '.join(self.camp_maps())}." if "campana" in order else ""))
        status = []
        try:
            self.write_files()
            for m, test in runs:
                cfg, max_s = self.plan[test]
                print(f"[{datetime.now():%H:%M}] {m} / {test}")
                err = self.ready_map(m)
                if err:
                    print(f"    ERROR: {err}")
                    status.append({"Mapa": m, "Prueba": test, "Resultado": err})
                    continue
                self.test = test
                self.write_cfg("fs_bat_prueba.cfg", cfg)
                self.game.enviar("fs_bat_prueba.cfg")
                end = r"^FSB FIN combate|^FSM FIN" if test == "combate" else rf"^FSB FIN {test}"
                line = self.wait_line(end, max_s)
                if line == "reinicio":
                    res = "el mapa se reinició a media prueba"
                elif line is None:
                    res = f"no terminó en {max_s} s"
                else:
                    res = "ok"
                    if test == "combate":
                        self.wait_line(r"^FSB FIN combate", 8)
                if res != "ok":
                    print(f"    ERROR: {res}")
                status.append({"Mapa": m, "Prueba": test, "Resultado": res})
            if "campana" in order:
                self.run_campaign(status)
        except (Exception, KeyboardInterrupt) as e:
            # El juego se cerro (o fallo otra cosa): se resume lo medido hasta aqui.
            msg = "cancelada" if isinstance(e, KeyboardInterrupt) else str(e) or type(e).__name__
            print(f"    ERROR: {msg}")
            status.append({"Mapa": self.map, "Prueba": self.test, "Resultado": f"interrumpida: {msg}"})
        finally:
            self.test = "(fin)"
            if self.launched and juego_abierto():
                if self.a.dejar_abierto:
                    self.game.enviar("fs_bat_fin.cfg")
                    time.sleep(3)
                else:
                    self.game.enviar("fs_bat_salir.cfg")
                    esperar_cierre(40)
            for line in self.con.leer(final=True):
                if line != "":
                    self.all.append((self.map, "(fin)", line))
            for path in self.files:
                path.unlink(missing_ok=True)
        return status

    # ------------------------------------------------------------ resultados

    def rows(self):
        rows = []

        def add(prueba, mapa, rep, metrica, valor):
            if valor < 0:  # -1 = no aplica
                return
            rows.append({"Prueba": prueba, "Mapa": mapa, "Rep": rep, "Metrica": metrica, "Valor": round(valor, 3)})

        for mapa, _, line in self.all:
            if not line.startswith("FSB DATO;"):
                continue
            f = line.split(";")
            prueba = "parados" if f[1] == "combate" and f[3] in PARADOS else f[1]
            add(prueba, mapa, f[2], f[3], float(f[4]))

        # Combate (P1): por prueba de medir_dano.nut.
        groups = {}
        for mapa, prueba, line in self.all:
            if prueba != "combate" or not line.startswith("FSM DATO;"):
                continue
            f = line.split(";")
            groups.setdefault((mapa, int(f[1])), []).append({
                "Dur": float(f[3]), "Rol": f[5].split("/")[0], "First": float(f[6]), "Vivo": float(f[7]),
                "Muere": f[8] == "1", "Hecho": float(f[9]), "Real": float(f[12]), "Bruto": float(f[14])})
        for (mapa, n), x in groups.items():
            dur = max(s["Dur"] for s in x)
            hecho, real = sum(s["Hecho"] for s in x), sum(s["Real"] for s in x)
            add("combate", mapa, n, "dps_escuadra", hecho / max(dur, 1))
            add("combate", mapa, n, "vida_grupo_pct_min", 100 * hecho / max(dur, 1) * 60 / VIDA_GRUPO)
            # Reparto entre los papeles del dano hecho y del recibido, en %.
            for s in x:
                if hecho > 0:
                    add("combate", mapa, n, f"reparto_dano_{s['Rol']}", 100 * s["Hecho"] / hecho)
                if real > 0:
                    add("combate", mapa, n, f"reparto_fuego_{s['Rol']}", 100 * s["Real"] / real)
            add("combate", mapa, n, "duracion_s", dur)
            add("combate", mapa, n, "soldados_muertos", sum(1 for s in x if s["Muere"]))
            first = [s["First"] for s in x if s["First"] >= 0]
            if first:
                add("combate", mapa, n, "primer_disparo_s", min(first))
            for s in x:
                add("combate", mapa, n, f"dps_{s['Rol']}", s["Hecho"] / max(s["Vivo"], 0.1))
            a = next((s for s in x if s["Rol"] == "asalto"), None)
            o = [s["Real"] / max(s["Vivo"], 0.1) for s in x if s["Rol"] != "asalto"]
            if a and o:
                om = sum(o) / len(o)
                if om > 0:
                    add("combate", mapa, n, "asalto_fuego_x", (a["Real"] / max(a["Vivo"], 0.1)) / om)
                if a["Bruto"] > 0:
                    add("combate", mapa, n, "asalto_absorbido_pct", max(0, 100 * (1 - a["Real"] / a["Bruto"])))

        # Campana: nidos que elige el francotirador en cada mapa (lineas del mod).
        nests = {}
        for mapa, prueba, line in self.all:
            m = re.search(r"elige nido: (-?\d+) u por encima, rodeo a pie (\d+) u", line)
            if prueba == "campana" and m:
                nests.setdefault(mapa, []).append((int(m.group(1)), int(m.group(2))))
        for mapa, v in nests.items():
            add("campana", mapa, 1, "nidos", len(v))
            add("campana", mapa, 1, "nido_altura_u", mediana([h for h, _ in v]))
            add("campana", mapa, 1, "nido_rodeo_u", mediana([r for _, r in v]))
        # Francotiradores que aparecen ya en un nido, y en que se les va el tiempo (FSB FRANCO).
        snipers, spawn_nests = {}, {}
        for mapa, prueba, line in self.all:
            if prueba != "campana":
                continue
            if re.search(r"aparece soldado #\d+ \(francotirador", line):
                snipers[mapa] = snipers.get(mapa, 0) + 1
            if re.search(r"#\d+ aparece en nido:", line):
                spawn_nests[mapa] = spawn_nests.get(mapa, 0) + 1
            m = re.match(r"FSB FRANCO vivo=(\d+) s; estado \(pct\):(.*); motivo \(pct\):(.*)", line)
            if m:
                state = {k.strip(): float(v) for k, v in re.findall(r"(\S[^=]*?)=(\d+)", m.group(2))}
                why = {k.strip(): float(v) for k, v in re.findall(r"(\S[^=]*?)=(\d+)", m.group(3))}
                add("campana", mapa, 1, "franco_vivo_s", float(m.group(1)))
                add("campana", mapa, 1, "franco_nido_pct", sum(v for k, v in state.items() if "nido_inicial" in k or "en_nido" in k))
                add("campana", mapa, 1, "franco_no_lo_ve_pct", why.get("no lo ve", 0.0))
        for mapa, n in snipers.items():
            add("campana", mapa, 1, "franco_aparece_en_nido_pct", 100.0 * spawn_nests.get(mapa, 0) / n)

        # Coste (P7): avisos de rendimiento de scripts en cada tramo.
        by_map = {}
        for mapa, prueba, line in self.all:
            if prueba == "coste":
                by_map.setdefault(mapa, []).append(line)
        for mapa, lines in by_map.items():
            # Solo cuenta si llego a FSB COSTE FIN: un reinicio del mapa a medias mete el coste de
            # cargarlo. Entre SOLDADOS y el primer soldado, medir_dano prepara la prueba (busca sitios
            # en la malla): eso es de la herramienta y no cuenta.
            zone, done = "", False
            c = {"base": [], "preparacion": [], "aparicion": [], "soldados": []}
            for line in lines:
                if line.startswith("FSB COSTE BASE"):
                    zone = "base"
                elif line.startswith("FSB COSTE SOLDADOS"):
                    zone = "preparacion"
                elif zone == "preparacion" and line.startswith("[FallenSquad] aparece soldado"):
                    zone = "aparicion"
                elif line.startswith("FSB COSTE MARCHA"):
                    zone = "soldados"
                elif line.startswith("FSB COSTE FIN"):
                    zone, done = "", True
                elif line.startswith("Map: "):
                    zone = ""
                elif zone:
                    m = re.search(r"SCRIPT PERF WARNING.*?([\d.]+)\s*ms", line)
                    if m:
                        c[zone].append(float(m.group(1)))
            if not done:
                continue
            soldados = sorted(c["soldados"])
            add("coste", mapa, 1, "avisos_min_base", len(c["base"]) / 1.0)
            add("coste", mapa, 1, "avisos_min", len(c["soldados"]) / (175 / 60.0))
            add("coste", mapa, 1, "max_ms_base", max(c["base"], default=0))
            add("coste", mapa, 1, "max_ms_aparicion", max(c["aparicion"], default=0))
            add("coste", mapa, 1, "max_ms", max(c["soldados"], default=0))
            add("coste", mapa, 1, "p95_ms", soldados[math.floor(0.95 * (len(soldados) - 1))] if soldados else 0)
        return rows

    def summary(self, rows):
        ref = {}
        if self.a.referencia:
            with open(self.a.referencia, encoding="utf-8-sig", newline="") as f:
                refrows = list(csv.DictReader(f))
            ref = {f"{x['Prueba']}.{x['Metrica']}": x for x in refrows if x["Mapa"] == "todos"}
            ref_maps = ",".join(sorted({x["Mapa"] for x in refrows if x["Mapa"] != "todos"}))
            if ref_maps != ",".join(sorted(self.a.mapas)):
                print(f"AVISO: la referencia se midió en otros mapas ({ref_maps}): la comparación es orientativa.")
        groups = {}
        for r in rows:
            groups.setdefault((r["Prueba"], r["Metrica"]), []).append(r)
        out = []
        for (prueba, metrica), g in groups.items():
            key = f"{prueba}.{metrica}"
            sets = [("todos", [r["Valor"] for r in g])]
            per_map = {}
            for r in g:
                per_map.setdefault(r["Mapa"], []).append(r["Valor"])
            sets += list(per_map.items())
            for mapa, v in sets:
                med, lo, hi = mediana(v), min(v), max(v)
                m = META.get(key)
                state, crit = "OK", ""
                if m:
                    if "max" in m:
                        crit = f"<= {m['max']}"
                        if hi > m["max"]:
                            state = "FALLA"
                    if "min" in m:
                        crit = f">= {m['min']}"
                        if lo < m["min"]:
                            state = "FALLA"
                    if "med" in m:
                        crit = f"mediana <= {m['med']}"
                        if med > m["med"]:
                            state = "FALLA"
                    if "lo" in m:
                        crit = f"{m['lo']}-{m['hi']}"
                        if lo < m["lo"] or hi > m["hi"]:
                            state = "FALLA"
                r = ref.get(key) if mapa == "todos" else None
                ref_text = ""
                if r:
                    rmin, rmax = float(r["Min"]), float(r["Max"])
                    ref_text = f"{r['Mediana']} ({r['Min']}-{r['Max']})"
                    d = m["d"] if m else 0
                    if state == "OK":
                        if (d < 0 and med > rmax) or (d > 0 and med < rmin):
                            state = "PEOR"
                        elif d == 0 and (med < rmin or med > rmax):
                            state = "CAMBIA"
                out.append({"Prueba": prueba, "Metrica": metrica, "Mapa": mapa, "N": len(v), "Mediana": num(med),
                            "Min": num(lo), "Max": num(hi), "Referencia": ref_text, "Criterio": crit, "Estado": state})
        return out


def write_csv(path, rows, cols):
    with open(path, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols, extrasaction="ignore", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)


def write_results(base, rows, summary):
    # Decimales con punto: los lee herramientas/graficos.py.
    write_csv(f"{base}_datos.csv", [dict(r, Valor=num(r["Valor"], 3)) for r in rows],
              ["Prueba", "Mapa", "Rep", "Metrica", "Valor"])
    write_csv(f"{base}_resumen.csv", summary,
              ["Prueba", "Metrica", "Mapa", "N", "Mediana", "Min", "Max", "Referencia", "Criterio", "Estado"])


def print_summary(summary):
    print("\nResumen (todos los mapas):")
    todos = sorted((s for s in summary if s["Mapa"] == "todos"), key=lambda s: (s["Prueba"], s["Metrica"]))
    for s in todos:
        s["Rango"] = s["Min"] if s["Min"] == s["Max"] else f"{s['Min']} - {s['Max']}"
    print(tabla(todos, ["Prueba", "Metrica", "N", "Mediana", "Rango", "Referencia", "Criterio", "Estado"]))
    bad = [s for s in todos if s["Estado"] != "OK"]
    if bad:
        print("A revisar: " + ", ".join(f"{s['Prueba']}.{s['Metrica']} ({s['Estado']})" for s in bad))


def register(base, version):
    """Copia los CSV y el _info.json de una ejecucion a pruebas/<version>/."""
    dest = ROOT / "pruebas" / version
    dest.mkdir(parents=True, exist_ok=True)
    for x in ("datos.csv", "resumen.csv", "info.json"):
        shutil.copy2(f"{base}_{x}", dest)
    print(f"Registrada en pruebas/{version}/{Path(base).name}_*. Gráficos: py tareas.py graficos")


def rehacer(a):
    """Vuelve a calcular _datos.csv y _resumen.csv desde el _registro.txt de una ejecucion (por
    ejemplo, tras anadir una metrica que sale de lineas que ya estaban en la consola)."""
    reg = a.rehacer
    if not reg.name.endswith("_registro.txt") or not reg.exists():
        raise Fallo(f"No encuentro el registro {reg} (un bateria_<fecha>_registro.txt).")
    base = str(reg)[: -len("_registro.txt")]
    info_path = Path(f"{base}_info.json")
    info = json.loads(info_path.read_text(encoding="utf-8")) if info_path.exists() else {}
    a.mapas = info.get("mapas") or a.mapas or list(MAPAS)
    a.repeticiones = info.get("repeticiones") or a.repeticiones or 5
    bat = Bateria(a, juego=False)
    for line in reg.read_text(encoding="utf-8").splitlines():
        f = line.split("\t", 2)
        if len(f) == 3:
            bat.all.append(tuple(f))
    rows = bat.rows()
    summary = bat.summary(rows)
    write_results(base, rows, summary)
    print_summary(summary)
    print(f"Rehechos {base}_datos.csv y _resumen.csv.")
    version = info.get("version")
    if a.registrar:
        if not version or version == "?" or not info_path.exists():
            raise Fallo("Sin versión en el _info.json de la ejecución: no se registra.")
        register(base, version)


def comprobar_addons_campana(game):
    """La prueba campana necesita Left 4 Bots 2 y Left 4 Lib activos (docs/pruebas.md)."""
    activos = game.addons_workshop()
    faltan = [n for i, n in CAMP_ADDONS.items() if i not in activos]
    chocan = [n for i, n in CAMP_CHOCAN.items() if i in activos]
    if faltan:
        raise Fallo(f"La prueba campana necesita {' y '.join(faltan)} (Workshop): suscríbete y actívalo "
                    "en el menú de complementos del juego (docs/pruebas.md).")
    if chocan:
        raise Fallo(f"Desactiva {' y '.join(chocan)} en el menú de complementos: choca con Left 4 Bots 2.")


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py bateria", description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--pruebas", nargs="+", choices=PRUEBAS, help="por defecto todas")
    ap.add_argument("--mapas", nargs="+", help=f"por defecto {' '.join(MAPAS)}")
    ap.add_argument("--repeticiones", type=entero_entre(1, 20),
                    help="de retirada, combate y rush (5; 1 con --rapida). La natural tiene las suyas")
    ap.add_argument("--repeticiones-natural", type=entero_entre(1, 10), default=2,
                    help="cada una recorre el capítulo (2)")
    ap.add_argument("--rapida", action="store_true", help="puertas, retirada y una ronda de combate en c1m2")
    ap.add_argument("--referencia", type=Path, help="un *_resumen.csv de una ejecución anterior con el que comparar")
    ap.add_argument("--salida", type=Path, help="carpeta de resultados (por defecto resultados/<versión>/)")
    ap.add_argument("--dificultad", choices=("easy", "normal", "hard", "impossible"), default="normal")
    ap.add_argument("--campana", choices=sorted(CAMPANAS), default="c2",
                    help="campaña de la prueba campana (c2 = Dark Carnival)")
    ap.add_argument("--desde", metavar="MAPA", help="campana: empieza en este mapa (p. ej. c8m5) en vez del primero")
    ap.add_argument("--sin-devolver", action="store_true",
                    help="combate: no devuelve a la zona a los bots que se alejan (siguen el capítulo como en una partida)")
    ap.add_argument("--registrar", action="store_true", help="copia los CSV y el _info.json a pruebas/<version>/")
    ap.add_argument("--rehacer", type=Path, metavar="REGISTRO",
                    help="sin abrir el juego: recalcula los CSV desde un bateria_<fecha>_registro.txt")
    ap.add_argument("--dejar-abierto", action="store_true", help="no cierra el juego al terminar")
    ap.add_argument("--juego", help="carpeta de Left 4 Dead 2")
    a = ap.parse_args(argv)

    if a.referencia and not a.referencia.exists():
        raise Fallo(f"No existe la referencia {a.referencia}.")
    if a.rehacer:
        return rehacer(a)
    if a.rapida:
        a.pruebas = a.pruebas or ["puertas", "retirada", "combate"]
        a.mapas = a.mapas or ["c1m2_streets"]
        a.repeticiones = a.repeticiones or 1
    a.pruebas = a.pruebas or [t for t in PRUEBAS if t != "campana"]
    a.mapas = a.mapas or list(MAPAS)
    a.repeticiones = a.repeticiones or 5
    # Con que se mide: la version del addon, que ordena tambien los resultados.
    version = version_addon()
    a.salida = a.salida or ROOT / "resultados" / (version or "sin_version")

    bat = Bateria(a)
    bat.game.comprobar_addon()
    if juego_abierto():
        raise Fallo("Cierra Left 4 Dead 2: la batería abre su propia partida.")
    steam_exe()  # antes de tocar nada
    a.salida.mkdir(parents=True, exist_ok=True)

    # Orden: las puertas primero (rompen puertas), la natural al final (la mas larga).
    order = [t for t in PRUEBAS if t in a.pruebas]
    if "campana" in order:
        comprobar_addons_campana(bat.game)
    backup = bat.game.respaldo_cfg("bateria")
    stamp = datetime.now().strftime("%Y%m%d_%H%M")
    started = datetime.now()
    status = bat.run(order)
    print(f"Duración: {round((datetime.now() - started).total_seconds() / 60)} min.")

    rows = bat.rows()
    summary = bat.summary(rows)
    base = a.salida / f"bateria_{stamp}"
    write_results(base, rows, summary)
    info = {
        "version": version or "?", "fecha": started.strftime("%Y-%m-%d %H:%M"),
        "duracion_min": round((datetime.now() - started).total_seconds() / 60),
        "pruebas": order, "mapas": a.mapas, "dificultad": a.dificultad, "repeticiones": a.repeticiones,
        "repeticiones_natural": a.repeticiones_natural, "rapida": a.rapida, "devolver_bots": not a.sin_devolver,
        "campana": a.campana if "campana" in order else None,
        "campana_desde": a.desde if "campana" in order else None,
        "left4bots2": None if bat.l4b is None else bat.l4b >= 0,
        "addons_workshop": bat.workshop,
        "tandas": [{"mapa": s["Mapa"], "prueba": s["Prueba"], "resultado": s["Resultado"]} for s in status],
    }
    Path(f"{base}_info.json").write_text(json.dumps(info, indent=2, ensure_ascii=False) + "\n",
                                         encoding="utf-8", newline="\n")
    keep = re.compile(r"^FSB |^FSM |SCRIPT PERF|^\[FallenSquad\]|AN ERROR|CALLSTACK|line \[|^Map: ")
    Path(f"{base}_registro.txt").write_text(
        "".join(f"{m}\t{p}\t{line}\n" for m, p, line in bat.all if keep.search(line)), encoding="utf-8")

    # Errores de script, con las lineas que los siguen.
    imprimir_errores(errores([line for _, _, line in bat.all], r"\[FallenSquad\] ERROR|AN ERROR HAS OCCURED|^FSB ERROR"))
    print("\nTandas:")
    print(tabla(status, ["Mapa", "Prueba", "Resultado"]))
    print_summary(summary)
    print(f"Resultados en {base}_resumen.csv (por mapa), _datos.csv (cada valor), _info.json (versión y "
          "parámetros) y _registro.txt (consola).")
    if a.registrar:
        if not version:
            print("AVISO: no encuentro addonversion en fallen_squad/addoninfo.txt: no se registra.")
        else:
            register(base, version)
            if any(s["Resultado"] != "ok" for s in status):
                print("AVISO: alguna tanda no terminó bien (ver _info.json): revisa antes de subirla.")
    backup.comparar()
