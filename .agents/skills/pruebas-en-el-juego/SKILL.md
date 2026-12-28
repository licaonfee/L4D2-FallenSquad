---
name: pruebas-en-el-juego
description: Ejecuta y revisa las pruebas de Fallen Squad dentro de Left 4 Dead 2 (batería de la IA, campaña con bots, medición de daño), comprueba que el equipo queda como estaba y resume los resultados. Úsalo cuando pidan probar el mod, pasar la batería o una campaña (Dark Carnival, The Passing, No Mercy), medir el daño de los soldados, registrar resultados o generar los gráficos. Run the in-game test battery of the Fallen Squad L4D2 addon.
---

# Pruebas en el juego

Las pruebas abren Left 4 Dead 2, juegan con cuatro bots y miden lo que hacen los soldados. Todo se lanza con `py tareas.py`, desde la raíz del proyecto. La referencia completa está en [docs/pruebas.md](../../../docs/pruebas.md): preparación, opciones y archivos. Qué hace cada prueba y sus criterios está en [docs/desarrollo.md](../../../docs/desarrollo.md#batería-de-pruebas-de-la-ia), y qué significa cada métrica, en [herramientas/metricas.py](../../../herramientas/metricas.py).

## Reglas

- **Pide permiso antes de lanzar una prueba.** Dile cuánto dura y qué no debe hacer mientras tanto:
  - El juego se abre en ventana y recibe órdenes desde fuera (`-hijack`), sin teclado ni ratón: la persona puede seguir con cosas ligeras en otra ventana.
  - No debe tocar la ventana del juego. Está de espectador y un clic puede hacerle tomar un superviviente, que se queda quieto, y los bots lo esperan. Escape, la consola o cerrarla cortan la prueba.
  - Antes de escribir, que mire que la ventana activa es la suya: al cargar un mapa el juego puede ponerse delante.
  - Durante la batería completa o la prueba `coste`, que no abra nada pesado: cambia los tiempos que se miden.
- **No cierres un juego que no abriste tú.** Si `left4dead2.exe` ya está abierto, pregunta antes de seguir. Para solo los procesos que lanzaste, por su PID.
- **No toques la configuración de la persona** sin que te lo pida:
  - el `config.txt` del mod (`left4dead2\ems\fallen_squad\config.txt`);
  - los ajustes de Left 4 Bots 2 (`left4dead2\ems\left4bots2\`);
  - los addons activos.
- **Informa de lo que pasó de verdad.** Si un mapa falla o no termina, dilo con la línea de la salida. No des por bueno un resultado que no has leído.
- **Registrar resultados** (`--registrar`) los copia a `pruebas/<versión>/`, que va en el repositorio. Hazlo solo si te lo piden.
- **Los archivos temporales** (salida de la prueba, copias de seguridad) van fuera del proyecto: en la carpeta temporal del sistema o en la tuya. Bórralos al terminar.

## Antes de la primera prueba

Comprueba lo que pide [docs/pruebas.md](../../../docs/pruebas.md#preparar-el-equipo-una-vez). Si falta algo, díselo a la persona en vez de improvisar un sustituto.

- Python 3.12 o posterior (`py --version`). Para los gráficos, además, `py tareas.py entorno`.
- Left 4 Dead 2 y sus Authoring Tools en Steam. La batería encuentra el juego en las bibliotecas de Steam. Si no lo encuentra, hay que indicar la carpeta con `--juego <carpeta>` o con la variable `L4D2_DIR`.
- Los modelos del soldado, generados con [fuente_modelos/README.md](../../../fuente_modelos/README.md). Sin ellos, `py tareas.py compilar` falla.
- No estar suscrito al addon del Workshop: el mod se ejecutaría dos veces.
- Solo para `campana`: Left 4 Bots 2 y Left 4 Lib suscritos y activos. Si no lo están, la batería se niega a lanzar la prueba y dice por qué.

## Ejecutar

1. **El juego tiene que estar cerrado:** `tasklist /FI "IMAGENAME eq left4dead2.exe"`.
2. **Compila** si ha cambiado algo de `fallen_squad/`: `py tareas.py compilar`. Las pruebas usan el addon instalado, no los archivos del proyecto.
3. **Guarda una copia** de `left4dead2\ems\fallen_squad\config.txt`, para compararla al final.
4. **Lanza la prueba en segundo plano**, con la salida a un archivo, y apunta el PID:

   | Qué | Orden | Dura |
   |---|---|---|
   | Rápida (tras cambiar la IA) | `py -u tareas.py bateria --rapida` | ~15 min |
   | Una prueba concreta | `py -u tareas.py bateria --pruebas combate --mapas c2m1_highway` | según la prueba |
   | Completa (antes de publicar) | `py -u tareas.py bateria --referencia pruebas/<versión anterior>/bateria_<fecha>_resumen.csv` | 2–3 h |
   | Campaña con bots | `py -u tareas.py bateria --pruebas campana --campana c2` (`c6` The Passing, `c8` No Mercy) | 30–45 min |
   | Solo un tramo de la campaña | `... --campana c8 --desde c8m5` | según los mapas |
   | Daño y aguante | `py -u tareas.py medir --modo duelo` | según las repeticiones |

   `py tareas.py bateria -h` y `py tareas.py medir -h` dan todas las opciones.
5. **Sigue la salida** cada pocos minutos. Cada mapa empieza con una línea `[HH:MM] <mapa> / <prueba>`, y en la campaña siguen `FSB EMPIEZA` y `FSB CAMPANA`.
   - Si hay addons del Workshop activos, la primera carga espera 90 s y vuelve a cargar el mapa. Es normal: el juego los monta tarde.
   - Si aparece `ERROR`, léelo antes de seguir esperando.
   - Para ver si los scripts fallan, busca `AN ERROR` o `line =` en `left4dead2\console.log`, después de la última línea `Steam config directory`, que marca la sesión actual. El archivo acumula sesiones y está en Latin-1: las tildes salen mal al leerlo como UTF-8, pero en el juego se ven bien.

## Al terminar

1. **Lee el resumen:**
   - la tabla de resultados por mapa (`ok`, `no llegan en N min`, `caen los cuatro`...);
   - la línea «Sin errores de script en la consola»;
   - la línea «A revisar», con lo que sale `FALLA`, `PEOR` o `CAMBIA`.

   Los archivos quedan en `resultados/<versión>/bateria_<fecha>_*`.
2. **Comprueba el equipo:**
   - El juego está cerrado, salvo con `--dejar-abierto`.
   - `config.txt` es igual que la copia. El mod añade solo las claves nuevas de una versión nueva; los valores no deben cambiar.
   - Si sale `AVISO: cfg\config.cfg ha cambiado` y la diferencia es `sv_skyname`, es el juego, que guarda el cielo del último mapa. La batería dice dónde dejó la copia de antes: ofrece reponerla.
   - No quedan archivos `fs_*` en `left4dead2\cfg` ni en `left4dead2\scripts\vscripts`. Si quedan, `py tareas.py limpiar` los borra.
3. **Gráficos** (opcional): `py tareas.py graficos` los genera en `resultados/graficos/`.
4. **Registrar**, solo si te lo piden. En la ejecución, con `--registrar`. Después, con `py tareas.py bateria --rehacer resultados/<versión>/bateria_<fecha>_registro.txt --registrar`.

## Si hay que pararla

1. Para el proceso que lanzaste, por su PID.
2. `py tareas.py limpiar --cerrar` cierra el juego y borra lo que la prueba dejó a medias.
3. Borra los resultados parciales de esa ejecución en `resultados/<versión>/` y comprueba el equipo como en «Al terminar».

## Qué mirar en la campaña

- **`FSB CAMPANA <mapa>`:** empieza el mapa. Si dice `guia Left 4 Bots 2`, su automatización lleva a los bots.
- **`FSB CAMPANA empieza el final`:** los bots han activado el final.
  - Los finales tienen 35 minutos y el resto de mapas, 20.
  - Si caen los cuatro, la prueba apunta `caen_todos`, más `dano_recibido_bots` y `dano_escuadron_pct` (la parte del daño que hicieron los soldados), y pasa al mapa siguiente.
- **`FSB FRANCO`:** cuánto tiempo pasa el francotirador en cada estado y por qué no dispara. Con `muere`, dónde estaba al morir.
- **Si los bots no avanzan,** el registro (`_registro.txt`) suele decir por qué: un Tank vivo, un evento sin pulsar o un superviviente al que no llegan.

## Mirar o probar algo con el juego abierto

Con el juego abierto (por ejemplo tras `--dejar-abierto`), se le pueden mandar órdenes desde fuera:

1. Escribe un `.cfg` en `left4dead2\cfg\`.
2. Ejecútalo con `left4dead2.exe -hijack +exec <archivo>.cfg`, usando el ejecutable de la carpeta del juego.
3. Lee la respuesta en `console.log`.
4. Borra el archivo después.

- **Comandos de chat** (`say !fs`, `say !fallen`...): uno por `.cfg`, con unos 4 s entre uno y otro. Si se mandan seguidos, el juego descarta los mensajes.
- **Consultas con VScript:** la consola parte las órdenes por `;`. Escribe el código en un `.nut` temporal en `left4dead2\scripts\vscripts\`, lánzalo con `script_execute <nombre>` y bórralo después.
- **Supervivientes:** los del grupo son los del equipo 2 (`NetProps.GetPropInt(p, "m_iTeamNum")`). En The Passing, los del primer juego son personajes del mapa y están en el equipo 4.
