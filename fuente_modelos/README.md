# Fuentes de los modelos

Aquí se generan los modelos del addon (`fallen_squad/models/fallen_squad/`) y sus materiales (`fallen_squad/materials/models/fallen_squad/`). Derivan de modelos y texturas de Left 4 Dead 2, que son contenido de Valve, así que no están en el repositorio: hay que generarlos **una vez antes de la primera compilación** (sin ellos `py tareas.py compilar` no compila) y otra cada vez que se cambie el aspecto del soldado o las animaciones del esqueleto.

Los scripts parten de modelos y texturas sacados de la copia del juego de cada uno con los pasos de abajo. `.gitignore` excluye esos archivos (`extraido/`, `decompilado/` y `texturas/`) y lo que se genera a partir de ellos.

Las texturas del uniforme son un recolor de las del infectado militar del juego: `py tareas.py soldado` pasa el camuflaje a tonos grises y pinta los brazaletes rojos encima.

## Herramientas

| Herramienta | Para qué |
|---|---|
| Left 4 Dead 2 Authoring Tools (Steam, sección Herramientas) | `bin\studiomdl.exe` compila los modelos. |
| Crowbar 0.74 | Extrae archivos de los VPK del juego (pestaña *Unpack*) y descompila los `.mdl` (pestaña *Decompile*). Solo tiene interfaz gráfica. |
| VTFCmd (de VTFLib) | Exporta las texturas `.vtf` a PNG y convierte las texturas recoloreadas a `.vtf`. `py tareas.py soldado` lo busca con `--vtfcmd`, en la variable de entorno `VTFCMD` o en el `PATH`. |
| Blender 4.1 o posterior, con Blender Source Tools | Opcional: `py tareas.py blender` importa el soldado y sus animaciones para revisarlos ([4. Revisar en Blender](#4-revisar-en-blender)). Source Tools se instala desde *Preferencias → Complementos → Instalar desde disco* con el zip de su repositorio (la versión de la rama principal ya funciona en Blender 5). |

`bin\vpk.exe` no sirve para extraer: no lee bien los VPK divididos del juego (sí los lista con `vpk.exe l`).

## 1. Extraer del juego (`extraido/`)

Con la pestaña *Unpack* de Crowbar, saca estos archivos a `fuente_modelos\extraido\`. Junto a cada `.mdl` hay que extraer los archivos con el mismo nombre (`.vvd`, `.dx90.vtx`, `.phy`, `.ani`), que el descompilador también necesita.

| VPK (dentro de la carpeta del juego) | Archivos |
|---|---|
| `left4dead2_dlc2\pak01_dir.vpk` | `models/survivors/survivor_namvet.*`, `models/survivors/anim_namvet.*` |
| `left4dead2_dlc3\pak01_dir.vpk` | `models/infected/common_military_male01.*` |
| `left4dead2\pak01_dir.vpk` | `models/infected/common_male_riot.*`, `materials/models/infected/common/military_national_guard/common_military_upper_01.vtf` y `common_military_lower_01.vtf` |

Para comprobar dónde está un archivo: `"<juego>\bin\vpk.exe" l "<juego>\left4dead2_dlc3\pak01_dir.vpk" | findstr common_military`.

## 2. Descompilar (`decompilado/`)

Con la pestaña *Decompile* de Crowbar 0.74 y las opciones por defecto, descompila a `fuente_modelos\decompilado\` (todos en la misma carpeta):

- `survivor_namvet.mdl` → `survivor_namvet.qc`, `NamVet_reference_wrinkle_patch*.smd`, `survivor_namvet_01.vta`…
- `anim_namvet.mdl` → `anim_namvet.qc` y la subcarpeta `anim_namvet_anims\` (unos 3500 SMD).
- `common_military_male01.mdl` → `common_military_male01.qc`, `H01_Head_*.smd`, `U01_*`, `L01_*`, `D1_*`.
- `common_male_riot.mdl` → `common_male_riot.qc`, `cim_riot*.smd`.

## 3. Generar y compilar

Todo desde la raíz del proyecto, con el entorno de Python preparado (`py tareas.py entorno`). La carpeta del juego se busca igual que al compilar el addon (`--juego`, `L4D2_DIR` o bibliotecas de Steam). studiomdl deja cada modelo en la carpeta del juego y la orden lo mueve al addon (una copia suelta en el juego tapa la del addon).

**Soldado** (`fs_soldier.mdl`, [generar_soldado.py](generar_soldado.py)): si faltan, exporta antes a `texturas\` las texturas del juego en PNG (`common_military_*_01.png`, desde `extraido\`). Escribe en `decompilado\` los SMD y QC del soldado (`fs_*`), en `texturas\` las texturas recoloreadas (`fs_military_*.png`), y en el addon los `.vtf`/`.vmt`; compila con studiomdl y mueve el modelo a `fallen_squad\models\fallen_squad\` (y borra de ahí el `fs_soldier_oculto.*` de versiones anteriores, que ya no se usa).

```
py tareas.py soldado                         # --vtfcmd ruta\VTFCmd.exe si no está en el PATH ni en VTFCMD
py tareas.py soldado --sin-compilar          # solo SMD, QC, texturas y materiales
py tareas.py soldado --claro 150 150 155 --color-brazalete 200 30 30   # otros colores
```

**Esqueleto** (`fs_skeleton.mdl`, [generar_esqueleto.py](generar_esqueleto.py)): escribe `decompilado\fs_skeleton.qc`, lo compila y lo mueve al addon.

```
py tareas.py esqueleto
py tareas.py esqueleto --sin-compilar        # solo el QC
```

Los registros de studiomdl quedan en `decompilado\compilar_*.log`. Después, `py tareas.py compilar` y abrir el juego de nuevo (el juego no recarga un addon recompilado mientras está abierto).

studiomdl no da siempre los mismos bytes: dos compilaciones del mismo QC difieren en la suma de control y en algunos valores sueltos del `.mdl`. Para comprobar un cambio en los generadores, compara los QC, SMD y texturas.

## 4. Revisar en Blender

[ver_en_blender.py](ver_en_blender.py) importa con Blender Source Tools el soldado (cuerpo por defecto, texturas recoloreadas) y las animaciones de Bill que usa el addon, y deja en `decompilado\blender\` (fuera del repositorio, como el resto de `decompilado\`):

- `fs_soldier.blend`: cada animación es un slot de la acción `fs_soldier` (así las guarda Source Tools en Blender 4.4 y posteriores); se cambia de una a otra con el slot del editor de acciones.
- `fs_soldier.glb`: el soldado de pie, sin animaciones, en pulgadas.

```
py tareas.py blender                         # --blender ruta\blender.exe si no está en el PATH ni en BLENDER
py tareas.py blender --abrir                 # y abre el .blend
py tareas.py blender --sin-animaciones       # solo el soldado
```

Blender no combina capas como el motor: cada acción es la animación suelta de su SMD. Los gestos delta (disparar y recargar de pie) guardan solo la diferencia con la pose de debajo y solos deshacen el cuerpo, así que no se importan; las secuencias `FS_*` completas se ven en el juego o en `bin\hlmv.exe` con `fs_skeleton.mdl`. En la posición de reposo el soldado sale tumbado: el SMD de referencia del común está así y lo ponen de pie las animaciones.

Los detalles de cada modelo (huesos, secuencias, skin `$no_draw` del cuerpo oculto) están en [docs/modelo_animaciones.md](../docs/modelo_animaciones.md).
