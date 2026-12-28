"""Graficos del registro de pruebas por version.

Lee lo guardado en pruebas/<version>/:
- la bateria (py tareas.py bateria --registrar): bateria_<fecha>_datos.csv, _resumen.csv e _info.json;
- la medicion de dano (py tareas.py medir --registrar): medir_<fecha>_<modo>.csv e _info.json.

Y genera en resultados/graficos/:
- <prueba>.png: una figura por prueba de la bateria, un panel por metrica, con la version en el eje
  horizontal para ver como cambia. Cada panel dice que mide, en que unidad, si mas o menos es mejor, el
  objetivo (si lo hay), si la ultima version lo cumple y cuanto cambia respecto a la anterior.
- combate.png: el dano de la escuadra: vida que quita, dano por segundo de cada papel, reparto del
  dano hecho y del recibido (%), lo que para el asalto y cuanto aguantan.
- medicion.png: la medicion de dano por soldado, un bloque por modo (fijo, duelo, escuadra).
- informe.md: las ejecuciones de cada version, lo que no cumple su criterio en la ultima (de cada prueba y mapa,
  su ejecucion mas reciente), lo que falta por medir y una tabla por version.

Por defecto no cuenta las ejecuciones --rapida (solo c1m2 y una repeticion: no se comparan con una
completa). Se ejecuta con py tareas.py graficos, que usa el Python de .venv.
"""

import argparse
import json
import logging
import math
import re
import textwrap
from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import pandas as pd  # noqa: E402

from metricas import PRUEBAS, ROLES, criterio, direccion, texto  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent

# Tintas y colores. Una sola serie: azul. Papeles: los cuatro primeros colores categoricos, siempre
# en el mismo orden (el de ROLES). Estado: verde / rojo, siempre con su signo y su texto.
SERIES = "#257de0"
ROLE_COLOR = dict(zip(ROLES, ("#257de0", "#f47230", "#00b894", "#f2a600")))
ROLE_INK = {r: ("#0b0b0b" if r == "francotirador" else "#ffffff") for r in ROLES}
TEXT = "#191919"
TEXT_2 = "#666666"
GRID = "#e7e7e7"
AXIS = "#c2c2c2"
CRITERION = "#8c8c8c"
SURFACE = "#ffffff"
GOOD = "#006c10"
BAD = "#dc3c3d"

COLS = 3
PANEL_W, PANEL_H = 4.6, 3.5

# Segoe UI Symbol (los signos ✓ ✗ ▲ ▼) no tiene negrita: sin el aviso de cada vez.
logging.getLogger("matplotlib.font_manager").setLevel(logging.ERROR)
plt.rcParams.update({
    "font.family": ["Segoe UI", "Segoe UI Symbol", "DejaVu Sans"],
    "axes.edgecolor": AXIS, "axes.labelcolor": TEXT_2, "xtick.color": TEXT_2, "ytick.color": TEXT_2,
})

# Unidad corta para poner junto a un valor.
SHORT = {"segundos": " s", "milisegundos": " ms", "minutos": " min", "vida": "/s"}


def version_key(v):
    return tuple(int(x) for x in re.findall(r"\d+", v)) or (0,)


def read_csv(path):
    # UTF-8 con o sin BOM.
    return pd.read_csv(path, encoding="utf-8-sig", dtype=str)


def to_number(series):
    # Los registros antiguos pueden traer coma decimal.
    return pd.to_numeric(series.str.replace(",", ".", regex=False), errors="coerce")


def fmt(v, unit=""):
    """Numero corto con coma decimal, y la unidad abreviada si la tiene."""
    if v is None or (isinstance(v, float) and math.isnan(v)):
        return ""
    s = f"{v:.0f}" if abs(v) >= 100 else f"{v:.3g}"
    s = s.replace(".", ",")
    if unit.startswith("%"):
        return s + " %"
    if unit.startswith("vida por segundo"):
        return s + "/s"
    return s + SHORT.get(unit.split(" ")[0], "")


def fmt_diff(v, unit):
    """Una diferencia: entre porcentajes, en puntos."""
    return fmt(v) + " puntos" if unit.startswith("%") else fmt(v, unit)


def criterion_text(crit, unit, binary):
    """El criterio en palabras: "Objetivo: ≤ 6 s."."""
    if not crit:
        return ""
    if binary:
        return "Objetivo: 100 %."
    m = re.fullmatch(r"(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)", crit)
    if m:
        return f"Objetivo: entre {fmt(float(m.group(1)))} y {fmt(float(m.group(2)), unit)}."
    y = float(re.search(r"-?\d+(?:\.\d+)?", crit).group(0))
    sign = "≤" if "<=" in crit else "≥"
    # Espacios duros: el objetivo no se parte entre lineas.
    return ("Objetivo: mediana " if crit.startswith("mediana") else "Objetivo: ") + f"{sign}\u00a0{fmt(y, unit)}.".replace(" ", "\u00a0")


def wrap(text, width):
    return "\n".join(textwrap.wrap(text, width)) if text else ""


# ---------------------------------------------------------------- datos


def load_runs(base, include_quick):
    runs, values = [], []
    for info_path in sorted(base.glob("*/bateria_*_info.json")):
        info = json.loads(info_path.read_text(encoding="utf-8-sig"))
        stem = info_path.name[: -len("_info.json")]
        version = info.get("version") or info_path.parent.name
        quick = bool(info.get("rapida"))
        runs.append({"version": version, "ejecucion": stem, "info": info, "rapida": quick,
                     "resumen": info_path.with_name(stem + "_resumen.csv")})
        datos = info_path.with_name(stem + "_datos.csv")
        if quick and not include_quick:
            continue
        if not datos.exists():
            print(f"AVISO: falta {datos.relative_to(ROOT)}")
            continue
        d = read_csv(datos)
        d["Valor"] = to_number(d["Valor"])
        d["version"] = version
        d["ejecucion"] = stem
        values.append(d.dropna(subset=["Valor"]))
    data = pd.concat(values, ignore_index=True) if values else pd.DataFrame()
    return runs, data


def load_medir(base):
    runs, values = [], []
    for info_path in sorted(base.glob("*/medir_*_info.json")):
        info = json.loads(info_path.read_text(encoding="utf-8-sig"))
        stem = info_path.name[: -len("_info.json")]
        csv_path = info_path.with_name(stem + ".csv")
        version = info.get("version") or info_path.parent.name
        runs.append({"version": version, "ejecucion": stem, "info": info})
        if not csv_path.exists():
            print(f"AVISO: falta {csv_path.relative_to(ROOT)}")
            continue
        d = read_csv(csv_path)
        for c in ("DanoHechoSeg", "RecibidoSeg", "Vivo", "Absorbido", "Duracion", "Vida"):
            d[c] = to_number(d[c])
        # En %: lo que quita por minuto de la vida de un superviviente (100) y de la suya propia.
        d["HacePct"] = d["DanoHechoSeg"] * 60
        d["RecibePct"] = 100 * d["RecibidoSeg"] * 60 / d["Vida"].where(d["Vida"] > 0)
        d["version"] = version
        values.append(d)
    data = pd.concat(values, ignore_index=True) if values else pd.DataFrame()
    return runs, data


def version_stats(data):
    """Por prueba, metrica y version: mediana, minimo, maximo, numero y media."""
    return (data.groupby(["Prueba", "Metrica", "version"])["Valor"]
            .agg(mediana="median", min="min", max="max", n="count", media="mean").reset_index())


def criterion_ok(crit, med, lo, hi):
    """Si cumple el criterio (como en bateria.py: sobre el peor valor o la mediana)."""
    if not crit:
        return None
    if crit.startswith("mediana <="):
        return med <= float(crit.split()[-1])
    if crit.startswith("<="):
        return hi <= float(crit[2:])
    if crit.startswith(">="):
        return lo >= float(crit[2:])
    m = re.fullmatch(r"(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)", crit)
    return bool(m) and lo >= float(m.group(1)) and hi <= float(m.group(2))


# ---------------------------------------------------------------- paneles


def style_axes(ax, versions, unit):
    ax.set_facecolor(SURFACE)
    ax.set_xticks(range(len(versions)), [f"v{v}" for v in versions], fontsize=8.5)
    ax.set_xlim(-0.6, len(versions) - 0.4)
    ax.set_ylabel(unit, fontsize=8)
    ax.tick_params(axis="y", labelsize=8, length=0)
    ax.tick_params(axis="x", length=0)
    ax.grid(axis="y", color=GRID, lw=0.8)
    ax.set_axisbelow(True)
    for side in ("top", "right", "left"):
        ax.spines[side].set_visible(False)
    ax.spines["bottom"].set_color(AXIS)


HEAD_PAD = 46  # puntos sobre el panel: titulo y hasta tres lineas de explicacion


def head(ax, title, desc, d, badge=None, extra=""):
    """Titulo; debajo, que mide, si mas o menos es mejor y el objetivo; a la derecha, si lo cumple."""
    hint = {1: "Más es mejor.", -1: "Menos es mejor."}.get(d, "")
    sub = wrap(" ".join(x for x in (desc, hint, extra) if x), 70)
    ax.set_title(title, fontsize=10.5, color=TEXT, loc="left", pad=HEAD_PAD, fontweight="bold")
    ax.annotate(sub, xy=(0, 1), xycoords="axes fraction", xytext=(0, HEAD_PAD - 5), textcoords="offset points",
                fontsize=7.8, color=TEXT_2, va="top", ha="left", linespacing=1.3)
    # Abajo a la derecha, en la linea del cambio respecto a la version anterior: arriba choca con los
    # titulos largos.
    if badge is not None:
        ax.text(1, -0.2, "✓ cumple el objetivo" if badge else "✗ no cumple el objetivo", transform=ax.transAxes,
                fontsize=8.5, color=GOOD if badge else BAD, ha="right", va="top", fontweight="bold")


def draw_criterion(ax, crit, binary):
    """Linea (o franja) del objetivo, sin texto (va en la explicacion); devuelve los valores que ocupa."""
    if not crit:
        return []
    m = re.fullmatch(r"(\d+(?:\.\d+)?)-(\d+(?:\.\d+)?)", crit)
    if binary:
        y = 100.0
    elif m:
        lo, y = float(m.group(1)), float(m.group(2))
        ax.axhspan(lo, y, color=CRITERION, alpha=0.13, lw=0, zorder=0)
        return [lo, y]
    else:
        y = float(re.search(r"-?\d+(?:\.\d+)?", crit).group(0))
    ax.axhline(y, color=CRITERION, lw=1.2, ls=(0, (4, 3)), zorder=1)
    return [y]


def delta_note(ax, s, unit, d, binary):
    """Cambio de la ultima version respecto a la anterior, en verde si mejora y en rojo si empeora."""
    if len(s) < 2:
        return
    key = "pct" if binary else "mediana"
    prev, last = s.iloc[-2], s.iloc[-1]
    diff = last[key] - prev[key]
    if abs(diff) < 1e-9:
        text, color = f"= que v{prev['version']}", TEXT_2
    else:
        arrow = "▲" if diff > 0 else "▼"
        better = d != 0 and (diff > 0) == (d > 0)
        color = TEXT_2 if d == 0 else (GOOD if better else BAD)
        word = "" if d == 0 else (" (mejor)" if better else " (peor)")
        text = f"{arrow} {'+' if diff > 0 else '−'}{fmt_diff(abs(diff), '%' if binary else unit)} respecto a v{prev['version']}{word}"
    ax.text(0, -0.2, text, transform=ax.transAxes, fontsize=7.8, color=color, ha="left", va="top")


def metric_panel(ax, test, metric, s, versions):
    """Un panel: la metrica en cada version (mediana y rango; o % de repeticiones si es binaria)."""
    title, unit, desc, binary = texto(test, metric)
    d = direccion(test, metric)
    crit = criterio(test, metric)
    xs = {v: i for i, v in enumerate(versions)}
    s = s.assign(x=s["version"].map(xs)).sort_values("x")
    if binary:
        s = s.assign(pct=100 * s["media"])
        ax.plot(s["x"], s["pct"], color=SERIES, lw=2, alpha=0.6, zorder=2)
        ax.scatter(s["x"], s["pct"], s=70, color=SERIES, edgecolor=SURFACE, linewidth=2, zorder=3)
        last_y = s.iloc[-1]["pct"]
        span = [0, 100]
        ok = (s.iloc[-1]["min"] >= 1) if crit else None
    else:
        ax.vlines(s["x"], s["min"], s["max"], color=SERIES, lw=2, alpha=0.45, zorder=2)
        ax.plot(s["x"], s["mediana"], color=SERIES, lw=2, zorder=2)
        ax.scatter(s["x"], s["mediana"], s=70, color=SERIES, edgecolor=SURFACE, linewidth=2, zorder=3)
        last_y = s.iloc[-1]["mediana"]
        span = [s["min"].min(), s["max"].max()]
        last = s.iloc[-1]
        ok = criterion_ok(crit, last["mediana"], last["min"], last["max"])
    span += draw_criterion(ax, crit, binary)
    ax.annotate(fmt(last_y, "%" if binary else unit), xy=(s.iloc[-1]["x"], last_y), xytext=(8, 0),
                textcoords="offset points", va="center", fontsize=9, color=TEXT, fontweight="bold",
                bbox={"boxstyle": "square,pad=0.15", "facecolor": SURFACE, "edgecolor": "none"}, zorder=4)
    # Con todo en positivo, desde 0: las diferencias se ven en su tamano real.
    if min(span) >= 0:
        top = max(span) or 1
        ax.set_ylim(0, 105 if binary else top * 1.18)
    style_axes(ax, versions, "% de repeticiones" if binary else unit)
    head(ax, title, desc, d, ok, criterion_text(crit, unit, binary))
    delta_note(ax, s, unit, d, binary)


def role_bars(ax, stats, prefix, versions, unit, title, desc, factor=1.0):
    """Barras agrupadas por version, una por papel (mediana, por factor)."""
    width = 0.8 / len(ROLES)
    top = 0
    for i, role in enumerate(ROLES):
        s = stats[stats["Metrica"] == f"{prefix}{role}"]
        for _, r in s.iterrows():
            x = versions.index(r["version"]) - 0.4 + width * (i + 0.5)
            y = r["mediana"] * factor
            ax.bar(x, y, width * 0.88, color=ROLE_COLOR[role], zorder=2,
                   label=role if r["version"] == versions[0] else None)
            ax.text(x, y, fmt(y, unit), ha="center", va="bottom", fontsize=7.5, color=TEXT)
            top = max(top, y)
    ax.set_ylim(0, (top or 1) * 1.25)
    style_axes(ax, versions, unit)
    head(ax, title, desc, 0)
    ax.legend(loc="upper left", fontsize=7.5, frameon=False, ncol=4, handlelength=1, columnspacing=1)


def role_shares(ax, stats, prefix, versions, title, desc):
    """Columna 100 % por version: que parte se lleva cada papel (media de las repeticiones)."""
    for v_i, v in enumerate(versions):
        shares = []
        for role in ROLES:
            s = stats[(stats["Metrica"] == f"{prefix}{role}") & (stats["version"] == v)]
            shares.append(float(s["media"].iloc[0]) if len(s) else 0.0)
        total = sum(shares) or 1
        bottom = 0.0
        for role, share in zip(ROLES, shares):
            h = 100 * share / total
            ax.bar(v_i, h, 0.55, bottom=bottom, color=ROLE_COLOR[role], edgecolor=SURFACE, linewidth=2, zorder=2,
                   label=role if v_i == 0 else None)
            if h >= 6:
                ax.text(v_i, bottom + h / 2, f"{role}  {fmt(h, '%')}", ha="center", va="center", fontsize=7.8,
                        color=ROLE_INK[role])
            bottom += h
    ax.set_ylim(0, 100)
    style_axes(ax, versions, "%")
    head(ax, title, desc, 0)
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.12), fontsize=7.5, frameon=False, ncol=4,
              handlelength=1, columnspacing=1)


def new_figure(n_panels, title, subtitle):
    rows = math.ceil(n_panels / COLS)
    cols = min(COLS, n_panels)
    fig, axes = plt.subplots(rows, cols, figsize=(PANEL_W * cols, PANEL_H * rows + 1.0), squeeze=False,
                             facecolor=SURFACE)
    for ax in axes.flat[n_panels:]:
        ax.set_visible(False)
    fig.suptitle(title, x=0.01, ha="left", fontsize=14, color=TEXT, fontweight="bold")
    fig.text(0.01, 0.005, subtitle, fontsize=8, color=TEXT_2)
    return fig, axes


def save(fig, path, rows):
    fig.tight_layout(rect=(0, 0.02, 1, 1 - 0.35 / (PANEL_H * rows + 1.0)), h_pad=2.2)
    fig.savefig(path, dpi=110, facecolor=SURFACE)
    plt.close(fig)
    return path


FOOT = ("Punto: mediana de todas las mediciones de la versión; barra clara: del mínimo al máximo. "
        "En las métricas de sí o no, % de repeticiones que lo cumplen.")


def plot_test(test, stats, versions, out):
    metrics = sorted(stats["Metrica"].unique(), key=lambda m: (criterio(test, m) == "", texto(test, m)[0]))
    fig, axes = new_figure(len(metrics), PRUEBAS.get(test, test), FOOT)
    for ax, metric in zip(axes.flat, metrics):
        metric_panel(ax, test, metric, stats[stats["Metrica"] == metric], versions)
    return save(fig, out / f"{test}.png", axes.shape[0])


COMBATE = ["vida_grupo_pct_min", "dps", "soldados_muertos", "reparto_dano", "reparto_fuego",
           "asalto_absorbido_pct", "asalto_fuego_x", "primer_disparo_s", "bots_devueltos"]


def plot_combat(stats, versions, out):
    fig, axes = new_figure(len(COMBATE), PRUEBAS["combate"],
                           "Emboscadas de la escuadra completa contra los cuatro bots, 120 s cada una. " + FOOT)
    for ax, key in zip(axes.flat, COMBATE):
        if key == "dps":
            role_bars(ax, stats, "dps_", versions, "% de la vida de un superviviente por minuto",
                      "Daño que hace cada soldado",
                      "Vida que quita a los supervivientes por minuto que sigue vivo, en % de la de un superviviente "
                      "(100). Mediana de las emboscadas.", factor=60)
        elif key == "reparto_dano":
            role_shares(ax, stats, "reparto_dano_", versions, "Quién hace el daño",
                        "Parte del daño a los supervivientes que hace cada soldado (media de las emboscadas).")
        elif key == "reparto_fuego":
            role_shares(ax, stats, "reparto_fuego_", versions, "Quién recibe el fuego",
                        "Parte del daño a la escuadra que se lleva cada soldado: el asalto hace de distracción.")
        else:
            s = stats[stats["Metrica"] == key]
            if len(s):
                metric_panel(ax, "combate", key, s, versions)
            else:
                ax.set_visible(False)
    return save(fig, out / "combate.png", axes.shape[0])


# Medicion por modo: que se grafica y como se llama.
MEDIR_COLS = {
    "HacePct": ("Daño que hace", "% de la vida de un superviviente por minuto",
                "Vida que quita a los supervivientes por minuto que sigue vivo, en % de la de uno (100)."),
    "RecibePct": ("Daño que recibe", "% de su vida por minuto", "Vida que pierde por minuto, en % de la suya."),
    "Vivo": ("Cuánto aguanta", "segundos", "Segundos que sigue vivo (como mucho, lo que dura la prueba)."),
    "Absorbido": ("Daño que para", "% del daño que le llega", "Chaleco del asalto (de frente) y topes por golpe."),
}
MEDIR_MODOS = {
    "fijo": ("Fijo: bots quietos que no responden", ["HacePct"]),
    "duelo": ("Duelo: cada soldado solo contra los bots", ["HacePct", "Vivo", "RecibePct", "Absorbido"]),
    "escuadra": ("Escuadra: los cuatro a la vez", ["HacePct", "Vivo", "RecibePct", "Absorbido"]),
}


def plot_medir(data, out):
    modes = [m for m in MEDIR_MODOS if m in set(data["Modo"])]
    if not modes:
        return None
    versions = sorted(data["version"].unique(), key=version_key)
    rows = len(modes)
    fig, axes = plt.subplots(rows, 4, figsize=(PANEL_W * 4, PANEL_H * rows + 1.0), squeeze=False, facecolor=SURFACE)
    fig.suptitle("Medición del daño por soldado (py tareas.py medir)", x=0.01, ha="left", fontsize=14, color=TEXT,
                 fontweight="bold")
    fig.text(0.01, 0.005, "Barra: mediana de las pruebas de la versión, una por soldado (papel/arma).",
             fontsize=8, color=TEXT_2)
    for row, mode in enumerate(modes):
        name, cols = MEDIR_MODOS[mode]
        d = data[data["Modo"] == mode].copy()
        d["Rol"] = d["Soldado"].str.split("/").str[0]
        soldiers = sorted(d["Soldado"].unique(), key=lambda s: (ROLES.index(s.split("/")[0]) if s.split("/")[0] in ROLES else 9, s))
        for c_i in range(4):
            ax = axes[row][c_i]
            if c_i >= len(cols):
                ax.set_visible(False)
                continue
            col = cols[c_i]
            title, unit, desc = MEDIR_COLS[col]
            g = d.groupby(["version", "Soldado"])[col].median()
            width = 0.8 / len(soldiers)
            top = 0
            for i, sol in enumerate(soldiers):
                role = sol.split("/")[0]
                for v in versions:
                    if (v, sol) not in g:
                        continue
                    y = g[(v, sol)]
                    x = versions.index(v) - 0.4 + width * (i + 0.5)
                    ax.bar(x, y, width * 0.88, color=ROLE_COLOR.get(role, SERIES), zorder=2,
                           label=sol if v == versions[0] else None)
                    ax.text(x, y, fmt(y, unit), ha="center", va="bottom", fontsize=7.5, color=TEXT)
                    top = max(top, y)
            ax.set_ylim(0, (top or 1) * 1.25)
            style_axes(ax, versions, unit)
            short, _, long = name.partition(": ")
            head(ax, f"{short} · {title}", (long[0].upper() + long[1:] + ". " if c_i == 0 else "") + desc, 0)
            if c_i == 0:
                ax.legend(loc="upper left", fontsize=7.5, frameon=False, ncol=2, handlelength=1)
    fig.tight_layout(rect=(0, 0.02, 1, 1 - 0.35 / (PANEL_H * rows + 1.0)), h_pad=2.2)
    path = out / "medicion.png"
    fig.savefig(path, dpi=110, facecolor=SURFACE)
    plt.close(fig)
    return path


# ---------------------------------------------------------------- informe


def write_report(runs, medir_runs, stats, versions, images, out, include_quick):
    lines = ["# Registro de pruebas por versión", ""]
    lines.append("Generado con `py tareas.py graficos` a partir de `pruebas/<version>/`."
                 + ("" if include_quick else " Sin las ejecuciones `--rapida`."))
    lines += ["", "## Ejecuciones de la batería", "", "| Versión | Ejecución | Rápida | Mapas | Repeticiones | Tandas con problemas |",
              "|---|---|---|---|---|---|"]
    for r in sorted(runs, key=lambda r: (version_key(r["version"]), r["ejecucion"])):
        info = r["info"]
        bad = [f"{t['mapa']}/{t['prueba']}: {t['resultado']}" for t in info.get("tandas", []) if t.get("resultado") != "ok"]
        # Los mapas jugados salen de las tandas: en una campana, `mapas` es la lista por defecto.
        maps = list(dict.fromkeys(t["mapa"] for t in info.get("tandas", []) if t.get("mapa"))) or info.get("mapas", [])
        lines.append(f"| {r['version']} | {r['ejecucion']} | {'sí' if r['rapida'] else 'no'} | "
                     f"{', '.join(maps)} | {info.get('repeticiones', '')} | {'; '.join(bad) or '-'} |")
    if medir_runs:
        lines += ["", "## Mediciones de daño", "", "| Versión | Ejecución | Modo | Soldados | Repeticiones | Mapa | Dificultad |",
                  "|---|---|---|---|---|---|---|"]
        for r in sorted(medir_runs, key=lambda r: (version_key(r["version"]), r["ejecucion"])):
            i = r["info"]
            lines.append(f"| {r['version']} | {r['ejecucion']} | {i.get('modo', '')} | {', '.join(i.get('soldados', []))} | "
                         f"{i.get('repeticiones', '')} | {i.get('mapa', '')} | {i.get('dificultad', '')} |")
    full = [r for r in runs if include_quick or not r["rapida"]]
    if full:
        # Cada ejecucion puede traer solo algunas pruebas y algunos mapas: de cada prueba y mapa de la
        # ultima version vale su ejecucion mas reciente. Se mira cada mapa por separado porque la
        # fila `todos` de una ejecucion de un solo mapa no dice nada de los demas.
        last_v = max((r["version"] for r in full), key=version_key)
        newest = {}
        for r in sorted((r for r in full if r["version"] == last_v and r["resumen"].exists()), key=lambda r: r["ejecucion"]):
            res = read_csv(r["resumen"]).astype(object)
            res = res.where(res.notna(), "")
            for (test, mapa), g in res[res["Mapa"] != "todos"].groupby(["Prueba", "Mapa"]):
                newest[(test, mapa)] = (r["ejecucion"], g)
        lines += ["", f"## No cumple en la última versión ({last_v})", "",
                  "Métricas fuera de su criterio, en la ejecución más reciente de cada prueba y mapa.", ""]
        bad = [(run, b) for key in sorted(newest) for run, g in [newest[key]]
               for b in g[g["Estado"] == "FALLA"].itertuples()]
        if bad:
            lines += ["| Prueba | Mapa | Ejecución | Métrica | Qué mide | Mediana | Rango | Criterio |",
                      "|---|---|---|---|---|---|---|---|"]
            for run, b in bad:
                lines.append(f"| {b.Prueba} | {b.Mapa} | {run} | {b.Metrica} | {texto(b.Prueba, b.Metrica)[0]} | "
                             f"{b.Mediana} | {b.Min} - {b.Max} | {b.Criterio} |")
        else:
            lines.append("Todo cumple.")
        missing = sorted({p for r in runs for p in r["info"].get("pruebas", [])} - {t for t, _ in newest})
        if missing:
            lines += ["", f"Sin medir en {last_v}: {', '.join(missing)}."]
    lines += ["", "## Mediana por versión", "",
              "En las métricas de sí o no, el % de repeticiones que lo cumplen.", ""]
    lines.append("| Prueba | Qué mide | Unidad | " + " | ".join(f"v{v}" for v in versions) + " |")
    lines.append("|---|---|---|" + "---|" * len(versions))
    for (test, metric), g in stats.groupby(["Prueba", "Metrica"]):
        title, unit, _, binary = texto(test, metric)
        by_v = {r["version"]: (100 * r["media"] if binary else r["mediana"]) for _, r in g.iterrows()}
        lines.append(f"| {test} | {title} (`{metric}`) | {'% de repeticiones' if binary else unit} | "
                     + " | ".join(fmt(by_v.get(v)) for v in versions) + " |")
    lines += ["", "## Gráficos", ""]
    lines += [f"![{p.stem}]({p.name})" for p in images]
    path = out / "informe.md"
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    return path


def main(argv):
    ap = argparse.ArgumentParser(prog="tareas.py graficos", description="Graficos del registro de pruebas por version (pruebas/<version>/).")
    ap.add_argument("--datos", type=Path, default=ROOT / "pruebas", help="carpeta del registro (por defecto pruebas/)")
    ap.add_argument("--salida", type=Path, default=ROOT / "resultados" / "graficos",
                    help="carpeta de los graficos (por defecto resultados/graficos/)")
    ap.add_argument("--incluir-rapidas", action="store_true", help="cuenta tambien las ejecuciones --rapida")
    ap.add_argument("--pruebas", nargs="*", help="solo estas pruebas (puertas, retirada, combate...)")
    args = ap.parse_args(argv)

    runs, data = load_runs(args.datos, args.incluir_rapidas)
    medir_runs, medir = load_medir(args.datos)
    if data.empty and medir.empty:
        raise SystemExit(f"No hay ejecuciones que graficar en {args.datos} (registra una con "
                         "py tareas.py bateria --registrar o py tareas.py medir --registrar).")
    args.salida.mkdir(parents=True, exist_ok=True)
    for old in args.salida.glob("*.png"):
        old.unlink()
    images = []
    stats, versions = pd.DataFrame(columns=["Prueba", "Metrica", "version"]), []
    if not data.empty:
        if args.pruebas:
            data = data[data["Prueba"].isin(args.pruebas)]
        versions = sorted(data["version"].unique(), key=version_key)
        stats = version_stats(data)
        for test in [t for t in PRUEBAS if t in set(stats["Prueba"])] + sorted(set(stats["Prueba"]) - set(PRUEBAS)):
            s = stats[stats["Prueba"] == test]
            images.append(plot_combat(s, versions, args.salida) if test == "combate" else plot_test(test, s, versions, args.salida))
    if not medir.empty and (not args.pruebas or "medir" in args.pruebas):
        p = plot_medir(medir, args.salida)
        if p:
            images.append(p)
    report = write_report(runs, medir_runs, stats, versions, images, args.salida, args.incluir_rapidas)
    print(f"{len(images)} graficos y {report.name} en {args.salida}")
