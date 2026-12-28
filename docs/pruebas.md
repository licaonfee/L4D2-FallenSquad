# Pruebas en local

El mod se prueba dentro del juego: los scripts abren Left 4 Dead 2, juegan con los cuatro bots y miden lo que hacen los soldados. Hay dos herramientas:

- **Batería de la IA** (`py tareas.py bateria`): puertas, escalada, retirada, combate, soldados parados bajo fuego, coste de los scripts, rush, una partida natural y, aparte, una campaña entera (`campana`). Qué hace cada prueba y sus criterios: [desarrollo.md](desarrollo.md#batería-de-pruebas-de-la-ia).
- **Daño y aguante** (`py tareas.py medir`): cuánto daño hace y cuánto aguanta cada soldado ([desarrollo.md](desarrollo.md#medir-el-daño-y-el-aguante)).

Los resultados se ordenan por versión del addon (la de `addonversion` en `fallen_squad/addoninfo.txt`):

- `resultados/<versión>/`, fuera del repositorio: cada ejecución local, con la consola completa.
- `pruebas/<versión>/`, en el repositorio: las ejecuciones registradas de cada versión publicada, de las que `py tareas.py graficos` saca los gráficos para ver cómo cambia cada métrica de una versión a otra.

## Preparar el equipo (una vez)

1. **Python 3.12 o posterior** ([python.org](https://www.python.org/downloads/); marca «Add python.exe to PATH»). Después, desde la raíz del proyecto:

   ```
   py tareas.py entorno
   ```

   Crea el entorno en `.venv\` (fuera del repositorio) e instala [requirements.txt](../requirements.txt) (pandas, matplotlib, Pillow y numpy). Repítelo si cambia `requirements.txt`. La batería y la medición funcionan sin él; los gráficos lo necesitan.
2. **Left 4 Dead 2** y las **Left 4 Dead 2 Authoring Tools** (Steam, sección Herramientas), que traen `bin\vpk.exe`.
3. **Modelos y materiales del soldado**, generados desde tu copia del juego con [fuente_modelos/README.md](../fuente_modelos/README.md). Sin ellos `py tareas.py compilar` no compila.
4. **No estés suscrito al addon del Workshop** en ese equipo: el juego cargaría las dos copias y el mod se ejecutaría dos veces.
5. **Para la prueba `campana`: [Left 4 Bots 2](https://steamcommunity.com/sharedfiles/filedetails/?id=3022416274) y [Left 4 Lib](https://steamcommunity.com/sharedfiles/filedetails/?id=2634208272)** (Workshop), suscritos y activos en el menú de complementos del juego. Sin humanos en el equipo, los bots del juego no avanzan; la automatización de Left 4 Bots 2 los lleva por cada mapa de las campañas oficiales, con sus eventos y el final. Es solo para desarrollar: el mod no lo necesita. La batería se niega a lanzar `campana` sin ellos o con Left 4 Bots (v1) activo, que trae los mismos scripts. Las demás pruebas funcionan con o sin él: apagan su automatización mientras duran.

## Antes de cada ejecución

1. **Cierra el juego y compila:** `py tareas.py compilar`. Las pruebas usan el addon instalado en `left4dead2\addons`.
2. **Revisa el `config.txt` del mod** (`left4dead2\ems\fallen_squad\config.txt`): las pruebas miden con lo que tenga. Para medir los valores por defecto, renómbralo antes y devuélvelo después.
3. **Deja Steam abierto y no toques la ventana del juego** mientras dura. El juego se abre en ventana y los scripts le mandan órdenes desde fuera (`left4dead2.exe -hijack`), sin teclado ni ratón.
   - Puedes usar el equipo para otras cosas ligeras en otra ventana. Mira antes de escribir que la ventana activa es la tuya: al cargar un mapa el juego puede ponerse delante, y lo que teclees iría a él.
   - En el juego estás de espectador para que los bots jueguen solos. Un clic puede hacerte tomar el control de un superviviente, que se quedaría quieto, y los bots lo esperarían. Escape, la consola o cerrar la ventana cortan la prueba.
   - Para la batería completa o la prueba `coste`, no abras nada pesado (otro juego, compilar, renderizar): cambia los tiempos que mide. En la campaña importa poco.
4. **Revisa los addons del Workshop activos:** las pruebas cargan los que tengas, y los que cambian la malla de navegación de los mapas (por ejemplo NavFixes) cambian también los resultados. Para comparar dos versiones, mídelas con los mismos. El juego los monta un rato después de arrancar, así que, si hay alguno, la batería espera 90 s y vuelve a cargar el primer mapa.

## Ejecutar la batería

```
py tareas.py bateria --rapida            # puertas, retirada y una ronda de combate en c1m2: ~15 min
py tareas.py bateria                     # completa: 3 mapas, todas las pruebas, unas 2-3 h
py tareas.py bateria --pruebas rush --mapas c2m1_highway c5m1_waterfront --repeticiones 2
py tareas.py bateria --pruebas campana   # campaña entera (Dark Carnival por defecto; --campana c6 The Passing, c8 No Mercy; --desde c8m5 empieza en ese mapa): ~1 h
py tareas.py bateria --referencia pruebas/0.5/bateria_<fecha>_resumen.csv
py tareas.py bateria --rehacer resultados/0.5/bateria_<fecha>_registro.txt
```

`py tareas.py bateria -h` lista todas las opciones.

- **Mientras desarrollas,** la rápida después de cada cambio de la IA, y la prueba concreta del cambio con `--pruebas`.
- **Antes de publicar,** la completa, comparada con la de la versión anterior (`--referencia` con su `_resumen.csv` de `pruebas/`).
- **Al terminar** muestra una tabla por métrica con su estado y una línea «A revisar» con lo que no está bien:
  - `FALLA`: no cumple su criterio.
  - `PEOR`: la mediana empeora fuera del rango de la referencia.
  - `CAMBIA`: una métrica sin dirección sale del rango de la referencia.
- **Archivos** (en `resultados\<versión>\`, fuera del repositorio): `bateria_<fecha>_datos.csv` (cada valor), `_resumen.csv` (por métrica y mapa), `_info.json` (versión del addon y parámetros) y `_registro.txt` (las líneas de la consola que interesan, para investigar un fallo).
- **Rehacer los CSV** sin abrir el juego: `--rehacer` con el `_registro.txt` de una ejecución vuelve a calcular `_datos.csv` y `_resumen.csv`, por ejemplo tras añadir una métrica que sale de líneas que ya estaban en la consola. Con `--registrar`, además los copia a `pruebas/<versión>/`.
- **Si se corta a medias** (por ejemplo, al cerrar la ventana de la consola): `py tareas.py limpiar --cerrar` borra los archivos de prueba que queden en el juego y lo cierra.
- **Al cerrar** avisa si `cfg\config.cfg` ha cambiado. Que cambie solo `sv_skyname` es normal (lo escribe el juego).

## Registrar los resultados de una versión

Cuando una versión está lista para publicar (con `addonversion` ya subido en `fallen_squad/addoninfo.txt`):

```
py tareas.py bateria --registrar --referencia pruebas/<versión anterior>/bateria_<fecha>_resumen.csv
```

Además de lo de siempre, copia `_datos.csv`, `_resumen.csv` e `_info.json` a `pruebas/<versión>/`. Revisa el resultado y súbelo al repositorio con la versión. Si alguna tanda no terminó bien, la batería lo avisa y queda anotado en `_info.json`: repítela antes de subirla.

- Registra la batería **completa**. Una `--rapida` también se puede registrar, pero los gráficos no la cuentan salvo con `--incluir-rapidas` (mide otros mapas y menos repeticiones).
- Varias ejecuciones de la misma versión se suman: los gráficos usan todas sus mediciones.
- El registro de cada versión no se edita después: si una medición sale mal, se borran sus tres archivos y se repite.

### Formato

| Archivo | Contenido |
|---|---|
| `bateria_<fecha>_datos.csv` | `Prueba`, `Mapa`, `Rep`, `Metrica`, `Valor`: una fila por medición. Decimales con punto. |
| `bateria_<fecha>_resumen.csv` | `Prueba`, `Metrica`, `Mapa` (`todos` = el total), `N`, `Mediana`, `Min`, `Max`, `Referencia`, `Criterio`, `Estado`. |
| `bateria_<fecha>_info.json` | `version`, `fecha`, `duracion_min`, `pruebas`, `mapas`, `dificultad`, `repeticiones`, `repeticiones_natural`, `rapida`, `devolver_bots`, `campana`, `campana_desde`, `left4bots2` (si estaba cargado), `addons_workshop` (los activos) y `tandas` (resultado de cada mapa y prueba). |
| `medir_<fecha>_<modo>.csv` | Una fila por soldado y prueba de `py tareas.py medir`: `Prueba`, `Modo`, `Duracion`, `Ataque`, `Soldado` (papel/arma), `PrimerDisparo`, `Vivo` (s), `Muere`, `DanoHecho`, `Impactos`, `Disparos`, `DanoHechoSeg`, `Recibido`, `Vida` (la suya al empezar), `Bruto` (lo que le llegaba antes del chaleco y los topes), `RecibidoSeg`, `Absorbido` (%). |
| `medir_<fecha>_<modo>_info.json` | `version`, `fecha`, `modo`, `soldados`, `repeticiones`, `duracion_s`, `mapa`, `dificultad` y `flujo`. |

## Gráficos

```
py tareas.py graficos                    # todas las pruebas, en resultados/graficos/
py tareas.py graficos --pruebas puertas rush
py tareas.py graficos --incluir-rapidas
```

Genera en `resultados\graficos\` (fuera del repositorio):

- **`<prueba>.png`:** una figura por prueba de la batería, con un panel por métrica y las versiones en el eje horizontal, para ver la progresión. Cada panel dice qué mide, en qué unidad y si es mejor más o menos. Si tiene objetivo, lo marca con una línea discontinua gris (o una franja, si es un rango) y dice si la última versión lo cumple (✓ / ✗). Debajo, cuánto cambia respecto a la versión anterior, en verde si mejora y en rojo si empeora. El punto es la mediana de todas las mediciones de la versión y la barra clara va del mínimo al máximo. Las métricas de sí o no (por ejemplo, «detectan el rush») se muestran como % de repeticiones que lo cumplen.
- **`combate.png`:** el daño de la escuadra. Muestra la vida que quita (% de la vida del grupo por minuto), el daño de cada soldado (% de la vida de un superviviente por minuto) y quién hace el daño y quién recibe el fuego (% por papel). También lo que para el asalto, cuántos soldados caen y cuándo dispara el primero.
- **`medicion.png`:** las mediciones de `py tareas.py medir` registradas, un bloque por modo, con una barra por soldado y versión. Muestra el daño que hace (% de la vida de un superviviente por minuto), cuánto aguanta, el daño que recibe (% de su vida por minuto) y el que para (%).
- **`informe.md`:** las ejecuciones registradas (con los mapas jugados), las métricas que no cumplen su criterio en la última versión (de cada prueba y mapa, su ejecución más reciente), las pruebas que aún no tiene medidas y una tabla con la mediana de cada métrica por versión, con su nombre y unidad.

Lo que dice cada métrica (título, unidad, explicación, dirección y criterio) está en [herramientas/metricas.py](../herramientas/metricas.py).

`py tareas.py graficos` usa el Python de `.venv`; si falta, pide ejecutar antes `py tareas.py entorno`. El código está en [herramientas/graficos.py](../herramientas/graficos.py) (`py tareas.py graficos -h` para todas las opciones).

## Daño y aguante

```
py tareas.py medir                       # 3 emboscadas de la escuadra
py tareas.py medir --modo duelo --soldados asalto/escopeta --repeticiones 5
py tareas.py medir --modo duelo --registrar
```

Sirve para equilibrar el daño y la vida de cada papel. Mismos requisitos y preparación que la batería. Los modos y parámetros están en [desarrollo.md](desarrollo.md#medir-el-daño-y-el-aguante).

- **Archivos:** cada medición guarda `medir_<fecha>_<modo>.csv` y su `_info.json` en `resultados\<versión>\`.
- **Registrar:** con `--registrar`, los copia también a `pruebas/<versión>/` y salen en `medicion.png`. Para una versión, registra al menos un `duelo` (daño y aguante de cada soldado por separado) y un `fijo` (daño máximo, sin que respondan los bots).
