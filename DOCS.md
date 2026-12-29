# Fallen Squad: documentación del proyecto

Addon de **Left 4 Dead 2** (VScript). En cada capítulo, un escuadrón de cuatro soldados infectados armados embosca a los supervivientes: aparecen ocultos, flanquean, se cubren, se retiran si cae uno y vuelven a atacar junto al refugio. Funciona en cooperativo, realismo y versus.

- Autor: Denken
- Versión: 0.6 (ver `addonversion` en [fallen_squad/addoninfo.txt](fallen_squad/addoninfo.txt))
- Publicado en el Steam Workshop. Los fallos se reportan en https://github.com/licaonfee/L4D2-FallenSquad/issues.

## Estructura

| Ruta | Qué es |
|---|---|
| [README.md](README.md) | Portada del repositorio: qué hace el mod, sus ajustes y cómo reportar fallos, para jugadores. |
| `DOCS.md` | Este documento: cómo está organizado el proyecto, cómo se compila, se prueba y se publica. |
| [CHANGELOG.md](CHANGELOG.md) | Cambios de cada versión publicada. |
| [LICENSE](LICENSE) | Licencia MIT del código y la documentación (no cubre el contenido de Valve). |
| [fallen_squad/](fallen_squad/) | El addon tal como va dentro del VPK: `addoninfo.txt`, `addonimage.jpg` (miniatura del menú de addons) y scripts. Los modelos y materiales (`models/`, `materials/`) no están en el repositorio: se generan con [fuente_modelos/](fuente_modelos/). |
| [fallen_squad/scripts/vscripts/](fallen_squad/scripts/vscripts/) | Código. `director_base_addon.nut` carga `fallen_squad.nut`, que carga los módulos de `fallen_squad/` (ajustes, armas, aparición, animación, IA, combate, tácticas…; la lista está en [docs/diseno_ia.md](docs/diseno_ia.md)). |
| [tareas.py](tareas.py) | Punto de entrada de todas las automatizaciones (`py tareas.py <orden>`): compilar, pruebas, gráficos, imágenes y modelos. `py tareas.py` sin nada lista las órdenes. |
| `fallen_squad.vpk` | Resultado de `py tareas.py compilar`; es el archivo que se sube al Workshop. Se regenera en cada compilación. |
| [fuente_modelos/](fuente_modelos/) | Scripts que generan los modelos y materiales del addon, y su [README.md](fuente_modelos/README.md), con los pasos para sacar del juego los modelos y texturas de partida (ver [Modelos](#modelos)). |
| [workshop/](workshop/) | Textos e imagen de la página del Workshop y notas de la versión: resúmenes cortos que enlazan a README.md y CHANGELOG.md, donde está la información completa. |
| [herramientas/](herramientas/) | Los módulos de Python de cada orden (`juego.py` localiza el juego y habla con él; `metricas.py` dice qué mide cada métrica de las pruebas; el resto, uno por tarea) y los scripts que se cargan en el juego para medir (`bateria.nut`, `medir_dano.nut`). |
| [pruebas/](pruebas/) | Registro por versión (`pruebas/<versión>/`, en CSV) de la batería de pruebas y de la medición de daño, del que salen los gráficos ([docs/pruebas.md](docs/pruebas.md)). |
| [requirements.txt](requirements.txt) | Paquetes de Python para los gráficos, las imágenes y las texturas (`py tareas.py entorno` los instala en `.venv/`). |
| [docs/](docs/) | Documentación técnica: [diseno_ia.md](docs/diseno_ia.md) (comportamiento, IA, configuración, rendimiento), [modelo_animaciones.md](docs/modelo_animaciones.md) (composición del soldado, animaciones y modelos) y [desarrollo.md](docs/desarrollo.md) (compilar, probar y notas del motor) y [pruebas.md](docs/pruebas.md) (cómo correr las pruebas en local, registrarlas por versión y sacar los gráficos). |
| [adrs/](adrs/) | Decisiones de diseño (ADR): qué se decidió, por qué y qué alternativas se descartaron. Una por archivo, numeradas. |

El repositorio no incluye modelos, texturas, animaciones ni sonidos de Valve, ni nada generado a partir de ellos (ver [.gitignore](.gitignore) y [Créditos](#créditos)). Quedan fuera:

- `fallen_squad/models/` y `fallen_squad/materials/`: los modelos y materiales del soldado. Se generan una vez con [fuente_modelos/](fuente_modelos/) antes de la primera compilación.
- `fuente_modelos/extraido/`, `decompilado/` y `texturas/`: los modelos y texturas extraídos del juego, y lo que se genera a partir de ellos.
- `fallen_squad.vpk`, que se genera con `py tareas.py compilar`.
- `resultados/`: las mediciones locales de la batería (con la consola completa) y de daño, en `resultados/<versión>/`, y los gráficos, en `resultados/graficos/`. Lo que se conserva de cada versión va en `pruebas/`.
- `.venv/`: el entorno de Python.

## Requisitos

| Qué | Para qué |
|---|---|
| Windows | El juego y las Authoring Tools. Las órdenes buscan el juego en el registro de Steam. |
| Python 3.12 o posterior ([python.org](https://www.python.org/downloads/), con *Add python.exe to PATH*) | Todas las automatizaciones (`tareas.py`). Los gráficos, las imágenes y el soldado usan además los paquetes de `requirements.txt`: `py tareas.py entorno` los instala una vez en `.venv/`. |
| Left 4 Dead 2 y Steam | Probar el mod. |
| **Left 4 Dead 2 Authoring Tools** (Steam, sección Herramientas) | `bin\vpk.exe` (compilar), `bin\l4d2_workshop_manager.exe` (publicar) y `bin\studiomdl.exe` (modelos). |
| [Left 4 Bots 2](https://steamcommunity.com/sharedfiles/filedetails/?id=3022416274) y [Left 4 Lib](https://steamcommunity.com/sharedfiles/filedetails/?id=2634208272) (Workshop), solo para desarrollar | La prueba `campana` de la batería: guían a los bots por los mapas (eventos, botones y final). El mod no los necesita y los jugadores no tienen que instalarlos. Left 4 Bots (v1) no puede estar activo a la vez: trae los mismos scripts. |
| Crowbar 0.74 y VTFCmd (VTFLib) | Generar los modelos y materiales del addon ([fuente_modelos/README.md](fuente_modelos/README.md)). |

Cualquier editor de texto sirve para el código (`.nut`, Squirrel). Los archivos usan LF como fin de línea ([.editorconfig](.editorconfig), [.gitattributes](.gitattributes)).

## Flujo de trabajo

0. La primera vez, genera los modelos y materiales del addon con [fuente_modelos/README.md](fuente_modelos/README.md). Sin ellos `py tareas.py compilar` no compila.
1. Cambia el código en [fallen_squad/scripts/vscripts/](fallen_squad/scripts/vscripts/). [docs/diseno_ia.md](docs/diseno_ia.md) explica qué hace cada parte y dónde está.
2. Cierra el juego y compila con `py tareas.py compilar`.
3. Abre el juego y prueba en una partida local. Para ver los errores, lanza el juego con `-condebug` y busca `[FallenSquad] ERROR` y `line =` en `left4dead2\console.log`. [docs/desarrollo.md](docs/desarrollo.md) explica cómo recargar los scripts sin reiniciar, las órdenes para probar y las trampas conocidas del motor.
4. Si el cambio afecta al daño o al aguante, mídelo con `py tareas.py medir`. Si afecta a la IA, pasa la batería de pruebas (`py tareas.py bateria --rapida`, o la completa) y compárala con la ejecución anterior ([Pruebas](#pruebas)).
5. Para publicar, sigue [Publicar una actualización en el Workshop](#publicar-una-actualización-en-el-workshop).

## Compilar e instalar

Requisitos: Left 4 Dead 2 con las **Left 4 Dead 2 Authoring Tools** (traen `bin\vpk.exe`).

```
py tareas.py compilar                                  # busca el juego en las bibliotecas de Steam
py tareas.py compilar --juego "X:\ruta\a\Left 4 Dead 2"
```

En vez de `--juego` también vale la variable de entorno `L4D2_DIR`; todas las órdenes que usan el juego lo buscan igual ([herramientas/juego.py](herramientas/juego.py)).

El juego tiene que estar cerrado (`compilar` se niega si está abierto). Tampoco compila si faltan los modelos o materiales del soldado ([Modelos](#modelos)). Tras compilar hay que abrir el juego de nuevo para que cargue el addon nuevo.

Para que los addons funcionen en versus, `left4dead2\cfg\addonconfig.cfg` debe tener `"versus" "0"` (una verificación de archivos de Steam puede revertirlo).

## Pruebas

El mod se prueba dentro del juego, con los cuatro bots. El procedimiento completo (preparar el equipo, ejecutar, registrar los resultados de cada versión y sacar los gráficos) está en [docs/pruebas.md](docs/pruebas.md). Con el addon compilado y el juego cerrado:

```
py tareas.py bateria --rapida            # IA: ~15 min
py tareas.py bateria                     # IA completa: unas 2-3 h
py tareas.py bateria --registrar         # completa, guardada en pruebas/<versión>/
py tareas.py medir                       # daño y aguante de la escuadra
py tareas.py graficos                    # gráficos por versión (ver docs/pruebas.md)
py tareas.py limpiar --cerrar            # si una prueba se corta a medias
```

## Configuración

La primera partida crea `left4dead2\ems\fallen_squad\config.txt`, con cada ajuste comentado en español e inglés. Las claves van en inglés; la tabla con todas, sus valores por defecto y qué controlan está en [README.md](README.md#modos-y-configuración) y en [docs/diseno_ia.md](docs/diseno_ia.md#configuración-left4dead2emsfallen_squadconfigtxt). Los cambios se aplican al empezar o reiniciar un capítulo, o desde el chat con `!fs`; borrar el archivo devuelve los valores por defecto. Un valor fuera de rango se recorta (aviso en la consola).

## Comandos de chat (solo el anfitrión)

| Español | Inglés | Qué hace |
|---|---|---|
| `!caidos` | `!fallen` | Estado del escuadrón. |
| `!emboscada` | `!ambush` | Provoca la emboscada ya (o prepara un escuadrón nuevo) y dice en el chat cuántos vienen. |
| `!caido [rol] [arma]` | `!soldier [role] [weapon]` | Hace aparecer un soldado delante. Ej.: `!caido asalto spas`. |
| `!fs` | `!fs` | Menú de ajustes: verlos (cualquiera) y cambiarlos (`!fs damage 1.5`, solo el anfitrión). |

Roles: asalto/assault, fusilero/rifleman, granadero/grenadier, francotirador/sniper. Los mensajes del chat salen en el idioma del juego de cada jugador (español o inglés).

## Publicar una actualización en el Workshop

1. Sube `addonversion` en `fallen_squad/addoninfo.txt`, escribe las novedades de la versión, completas, en [CHANGELOG.md](CHANGELOG.md) y un resumen corto (una línea por cambio, con el enlace al CHANGELOG) en [workshop/cambios.txt](workshop/cambios.txt), y compila con `py tareas.py compilar`.
   - Pasa la batería completa con `--registrar` y súbela con la versión ([docs/pruebas.md](docs/pruebas.md#registrar-los-resultados-de-una-versión)).
2. Abre `bin\l4d2_workshop_manager.exe` (Authoring Tools), selecciona **Fallen Squad** y actualízalo (no crees uno nuevo):
   - **Archivo:** `fallen_squad.vpk`.
   - **Imagen:** [workshop/preview.jpg](workshop/preview.jpg) (1280×720; la página del Workshop la muestra en 16:9).
   - **Descripción:** el contenido de [workshop/descripcion_gestor.txt](workshop/descripcion_gestor.txt). Tiene que ir **sin tildes ni eñes**: con ellas el gestor falla (error 8 o «Failed to update file»).
   - **Notas de la versión:** el contenido de [workshop/cambios_gestor.txt](workshop/cambios_gestor.txt), también sin tildes.
3. Opcional: para tener las tildes, pega [workshop/descripcion.txt](workshop/descripcion.txt) en la página del Workshop («Editar título y descripción»). La próxima actualización con el gestor la volverá a sustituir.

Para regenerar las versiones sin tildes después de editar `workshop/descripcion.txt` o `workshop/cambios.txt`:

```
py tareas.py ascii                       # los dos; o py tareas.py ascii <entrada> <salida>
```

No te suscribas a tu propio addon en el PC donde desarrollas: el juego cargaría también `addons\fallen_squad.vpk` y el mod se ejecutaría dos veces.

## Imágenes

Las dos imágenes salen de [herramientas/captura_motel.jpg](herramientas/captura_motel.jpg), una captura de c2m1 con el escuadrón real:

```
# Miniatura del menú de addons (512x512)
py tareas.py miniatura herramientas/captura_motel.jpg fallen_squad/addonimage.jpg --cx 228 --cy 90 --lado 540
# Imagen del Workshop (1280x720); --lema cambia el texto de abajo
py tareas.py preview herramientas/captura_motel.jpg workshop/preview.jpg
```

## Modelos

Los modelos y materiales del addon (`fallen_squad/models/` y `fallen_squad/materials/`) derivan de los del juego, así que no están en el repositorio: cada uno los genera desde su copia del juego con [fuente_modelos/](fuente_modelos/). Hace falta una vez antes de la primera compilación y otra cada vez que se cambie el aspecto o las animaciones:

- `py tareas.py soldado` ([generar_soldado.py](fuente_modelos/generar_soldado.py)): crea `fs_soldier.mdl` y `fs_soldier_oculto.mdl` (militar de L4D1 con casco y chaleco del antidisturbios y las texturas del uniforme recoloreadas) y sus materiales, los compila y los mueve al addon. Necesita `VTFCmd.exe` de VTFLib (con `--vtfcmd`, con la variable de entorno `VTFCMD` o en el `PATH`) y `bin\studiomdl.exe` del juego. Deja los registros de compilación en `decompilado\` (se cambia con `--registros`).
- `py tareas.py esqueleto` ([generar_esqueleto.py](fuente_modelos/generar_esqueleto.py)): crea el QC del esqueleto `fs_skeleton` (secuencias de disparo y recarga de cuerpo entero), lo compila y lo mueve al addon.

Para revisarlos a ojo, `py tareas.py blender` ([ver_en_blender.py](fuente_modelos/ver_en_blender.py), opcional) importa el soldado y sus animaciones en Blender con Blender Source Tools y deja un `.blend` y un `.glb` en `decompilado\blender\`.

Los dos generadores usan modelos y texturas del juego extraídos y descompilados con Crowbar (`decompilado/`, `extraido/`, `texturas/`), que tampoco están en el repositorio: los pasos para obtenerlos, y las órdenes exactas para generar y compilar, están en [fuente_modelos/README.md](fuente_modelos/README.md). Los detalles (huesos, secuencias, materiales `$no_draw` del cuerpo oculto) están en [docs/modelo_animaciones.md](docs/modelo_animaciones.md).

## Créditos

Fallen Squad es un mod no oficial de Left 4 Dead 2. No tiene relación con Valve, que no lo respalda. Left 4 Dead y Left 4 Dead 2 son marcas de Valve Corporation.

El código (los scripts `.nut` y `.py`) y la documentación son de Denken, con licencia MIT ([LICENSE](LICENSE)). Todo lo demás que se ve y se oye en el mod es de Valve, de Left 4 Dead 2:

| Qué | De dónde sale |
|---|---|
| Cuerpo del soldado | El infectado militar de L4D1 que incluye L4D2, con el casco y el chaleco del infectado antidisturbios de L4D2. |
| Texturas del uniforme | Un recolor de las texturas del infectado militar de L4D2: el camuflaje pasa a tonos grises y se añaden brazaletes rojos. No son texturas dibujadas desde cero. |
| Esqueleto y animaciones | El modelo y las animaciones de Bill. Las secuencias de disparo y recarga de cuerpo entero combinan animaciones suyas. |
| Sonidos, armas, objetos y efectos | Los del juego. El addon no los incluye: los usa de la instalación de cada jugador. |
| Imágenes del addon y del Workshop | Capturas del juego con el mod en marcha. |

Los modelos, texturas y animaciones (los originales y los modificados) solo se distribuyen dentro del addon del Workshop, para usarlos con el juego. Para trabajar en el proyecto, cada uno los saca de su copia de Left 4 Dead 2 ([Modelos](#modelos)).
