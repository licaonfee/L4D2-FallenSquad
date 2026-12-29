# Modelo y animaciones

## Cómo se compone un soldado

El VScript de L4D2 no puede crear un tipo de enemigo nuevo, solo usar las entidades que trae el juego:

- Un `prop_dynamic` se anima a voluntad, pero no camina por la malla de navegación, no recibe balas y los bots no lo ven como amenaza.
- Un infectado común sí hace todo eso, pero sus animaciones las elige la IA del juego entre las de su modelo, que son de zombi, y no lleva armas.

Por eso cada soldado son varias entidades: el común hace de cuerpo para el juego (se mueve, recibe daño y muere) y un esqueleto de superviviente aparte pone la animación que se ve (en [Una sola entidad](#una-sola-entidad) está lo que se sabe de quitar el esqueleto). Lo que un común no sabe hacer (disparar, apuntar, curarse, lanzar granadas) lo hace el mod por script. Se crean en `MakeBody`, `Dress` y `MakeSoldierBody` (`spawn.nut`):

1. **Infectado común oculto** (`u.ent`).
   - Lleva la IA, la búsqueda de caminos (`CommandABot`), la vida y los impactos. Los bots le disparan y el director lo cuenta.
   - Modelo `models/fallen_squad/fs_soldier.mdl` (`SOLDIER`, el mismo del cuerpo visible) con la skin `SKIN_HIDDEN` (16), que tiene todos los materiales sin dibujar. El desvanecido por distancia no basta, porque con la cámara a menos de ~25 u el motor lo dibuja igualmente; se mantiene igualmente (`m_fadeMinDist`/`m_fadeMaxDist`).
   - Tras `SetModel` se le pone `m_Gender = 14` (`GENDER_FALLEN`, «caído»): ni armadura frontal ni muerte por un tiro en la cabeza.
   - Sin sombra (`DisableShadow`).
2. **Esqueleto de superviviente invisible** (`u.skel`).
   - `prop_dynamic_override` con `models/fallen_squad/fs_skeleton.mdl` (`SKELETON`), `rendermode 10`, `disableshadows`.
   - Reproduce las animaciones con arma.
   - Nombre único (`UniqueString`, en `u.skelName`): `SetAttached` busca por nombre y toma el primero que encuentra.
3. **Cuerpo visible** (`u.body`).
   - `prop_dynamic_ornament` con `models/fallen_squad/fs_soldier.mdl` (`SOLDIER`), pegado con `SetAttached` al esqueleto 0,05 s después de crearlo. Copia su pose hueso a hueso.
   - No se mueve a mano: su origen es relativo y `SetOrigin` lo desplaza.
4. **Arma** (`u.gun`): prop emparentado al attachment `weapon_bone` del esqueleto. Se oculta al trepar (`HideGun`).

Como el cuerpo visible usa un modelo del addon, **todos los jugadores necesitan el addon**.

## El bucle de animación: `UpdateHands`

Corre en cada tick.

- **Seguimiento** (`Follow`): los comunes se mueven cada 3 ticks (10 Hz) a saltos de ~24 u. El esqueleto reparte cada salto entre ticks en vez de copiar el origen, y la velocidad para piernas y giro sale de cada salto. `MoveBody` solo hace `skel.SetOrigin`.
- **En el suelo:**
  - Recorta el paso a la velocidad de un superviviente.
  - Decide si se mueve con histéresis: arranca tras 0,1 s por encima de 60 u/s y se para tras `STOP_HOLD` (0,3 s) por debajo de 30; los pasitos al llegar no cuentan. Los comunes avanzan a trompicones: con paradas más cortas alternaba quieto y correr a cada momento.
  - Correr o andar también con histéresis (corre por encima de 140 u/s, anda por debajo de 100) y un tiempo mínimo antes de cambiar (`GAIT_TO_RUN`, 0,15 s; `GAIT_TO_WALK`, 0,4 s). Al arrancar corre 0,35 s.
  - Gira con `Turn`: el giro acelera y frena (`TURN_ACCEL`, 1800°/s²), no pasa de `TURN_RATE` (360°/s) y frena a tiempo para no pasarse (velocidad ≤ √(2 · `TURN_ACCEL` · ángulo que falta)); sin hacia dónde mirar, el giro que llevaba se acaba poco a poco. A velocidad fija, cada cambio de objetivo o quiebro del camino era un tirón.
  - Elige la animación con `AnimSet` según el arma y la vida: correr, andar (`Walk_*`, despacio), cojear, arrastrarse, quieto o herido. El francotirador quieto usa `Idle_Crouching_Rifle`. La Magnum usa las animaciones de pistola y los rifles de precisión las de francotirador.
  - `PlayAnim` cambia la secuencia.
  - `Legs` escribe directamente `m_flPoseParameter`: 4 = move_y y 5 = move_x (`POSE_MOVE_Y`, `POSE_MOVE_X`), en 0..1. La mezcla va en dirección unitaria y el ritmo es velocidad / velocidad de la animación, suavizado (`legRate`) porque la velocidad sale de saltos de 3 ticks. Velocidades a ritmo 1, medidas en los SMD: correr 220, andar 84, agachado 75, cojear 150 y 85.
  - `AimGun` apunta el arma (pose param 0 = inclinación vertical), también corriendo, con retroceso al disparar. `AimGun(u, true)` solo apunta.
- **Disparo y recarga de cuerpo entero:** quieto y con arma de fuego, recargando usa `FS_Reload_*` (ritmo = duración / tiempo de recarga) y recién disparado `FS_Shoot_*` (los disparos la reinician, como mucho cada `SHOT_RESTART`, 0,35 s: reiniciarla en cada bala de una ráfaga la dejaba temblando). Herido no usa `FS_Shoot_*`: su pose base es la del sano y lo enderezaba en cada disparo. Las `FS_*` entran mezclándose en 0,3 s (las de reposo del juego, en 0,5 s). Al recargar la principal el soldado cambia a la secundaria si la tiene, así que la recarga de cuerpo entero se ve sobre todo cuando la secundaria también recarga.
- **Trepar** (`Climbing`):
  - Muro bajo: `Jump_*_01` con arma.
  - Muro alto, en tres tramos: escalera (`Ladder_Ascend`) al ritmo de subida del cuerpo oculto hasta tener las manos en el borde; salto (`set.jump`) siguiendo la subida real (`u.climbOver`); de pie con el arma (`set.idle`), y en ese tramo puede disparar.
  - `LedgeZ` traza hacia abajo 40 u más allá de la pared para hallar el borde. Si sale mucho más bajo que la altura de la secuencia, usa el 90 % de esta. El esqueleto no sube de `borde - 72` (las manos quedan en el borde) y pasa a estar arriba al llegar a `borde - 12`.
  - Caída: `Fall_*` con arma, solo si el común lleva `FALL_HOLD` (0,3 s) cayendo: bajar un bordillo o un escalón no cambia la animación.
  - Los comunes trepan con `ClimbNN_xx_InPlace` (NN = altura; hasta 60 duran 0,2–0,7 s, desde 72 de 1,3 a 4 s), seguidas de un `Fall_xx` de 0,1 s.

## Muerte y fuego

- **Bala, golpe o explosión** (`Fall`, desde `OnGameEvent_player_death`), también trepando, en una escalera o en el aire:
  - El soldado visible reproduce `Die_Standing` (cae de espaldas en ~1 s), se congela en el último fotograma (`SetPlaybackRate 0`) y queda como cadáver en `Corpses`. Se quita a los 90 s, o el más antiguo si hay más de 8. El arma cae de las manos.
  - El cuerpo oculto se borra a los 0,1 s, mientras hace su animación de muerte: borrado en ese estado (`m_lifeState` 1), el juego no crea su cadáver.
  - Si muere en alto, `DropSpot` busca el suelo debajo (y, pegado al muro, un poco hacia atrás) y `UpdateCorpses` baja el cadáver hasta ahí con la gravedad del juego (`DROP_GRAVITY`) mientras se desploma. El cadáver del juego no sirve ahí: el de un común que muere trepando puede quedarse colgado en la pose de trepar.
- **`Reveal`** (muerte por fuego, o sin pasar por `Fall`): el infectado pasa a la skin 0 y sin desvanecido para que el cadáver del juego se vea, con el mismo aspecto que el cuerpo visible. Ya tiene el modelo del soldado: no hace falta `SetModel`, que cambiaría el tipo de infectado.
- **Fuego** (`SurviveFire`): un común muere al tocar el fuego, así que se sustituye el infectado por otro con menos vida conservando esqueleto y cuerpo. Si sobrevive tras un `Reveal`, recupera cuerpo y arma.
- `Cleanup` borra cuerpo, esqueleto y arma.

## Modelos del addon

Son modelos del juego modificados. Se generan desde [fuente_modelos/](../fuente_modelos/) a partir de modelos del juego extraídos y descompilados con Crowbar (`decompilado/`, `extraido/`) y de texturas exportadas con VTFCmd (`texturas/`). Ni esas carpetas ni los modelos y materiales que salen de ellas están en el repositorio; cómo obtenerlas, en [fuente_modelos/README.md](../fuente_modelos/README.md). Los scripts escriben los QC en `decompilado/`, compilan con `bin\studiomdl.exe -game <left4dead2> -nop4` y mueven el resultado a `fallen_squad\models\fallen_squad\`. studiomdl deja una copia en `left4dead2\models\fallen_squad`: hay que moverla, porque una copia suelta en el juego tapa la del addon.

### `fs_skeleton.mdl` (`generar_esqueleto.py`)

- El QC de `survivor_namvet` más 24 secuencias `FS_Shoot_<familia>_<Standing|Crouching>` y `FS_Reload_...`. Familias: Rifle, SMG, Sniper, Pistol, PumpShotgun y AutoShotgun (la recarga de escopeta va en bucle).
- En `survivor_namvet`, `Shoot_*`, `Reload_*`, `Flinch_*` y similares son capas: como secuencia principal de un prop dejan los brazos colgando. Por eso cada secuencia nueva es la pose de reposo recortada a la duración del gesto, con sus capas (brazos, matriz de apuntado, ruido) y el gesto con `addlayer`.
- `addlayer` solo ve secuencias del propio QC, no las de `$includemodel`: las definiciones necesarias se copian de `anim_namvet.qc`.
- Otras secuencias útiles de `survivor_namvet`: `Idle_Standing_Rifle`, `Idle_Crouching_Rifle`, `Run_Rifle`, `Walk_Rifle`, `CrouchWalk_Rifle`, `Death`, `deathpose_*`, `Die_Standing`, `Ladder_Ascend`, `Ladder_Descend`, `Idle_Falling`, `Heal_Incap_Crouching`, `Melee_Shove_Standing_Rifle` (el culatazo con que revientan puertas, `DOOR_ANIM`; esta sí es secuencia completa).

### `fs_soldier.mdl` (`generar_soldado.py`)

- Base: `common_military_male01` de L4D1, con la misma estructura de QC (grupos de cuerpo para desmembrar, `$includemodel` de las animaciones de común, hitboxes y attachments). Por eso sirve a la vez de infectado oculto, de cuerpo visible y de cadáver.
- **Chaleco:** los triángulos de `cim_riot.smd` (antidisturbios de L4D2) cuyo hueso dominante es Spine, Spine1, Spine2, Spine4 o una clavícula. Van a `fs_gear.smd`, en un grupo `Gear` añadido al final para no cambiar la numeración de los demás.
- **Casco:** los triángulos de Head1 se añaden a cada cabeza normal y a sus LOD (`fs_H01_*.smd`). Así desaparece con la cabeza destrozada (`D1_H01_*`) en vez de quedarse flotando. Las mallas comparten pose de referencia, así que basta renumerar los huesos por nombre.
- **Uniforme:** el camuflaje pasa a escala de grises entre dos tonos (`-Dark`, `-Light`); se respetan la sangre y las manos.
- **Brazaletes rojos** (`-BandColor`): en la parte alta de cada brazo, entre el 22 % y el 42 % del hombro al codo (`-Band`), pintados sobre la textura según los UV de los triángulos del hueso UpperArm.
- **Materiales:** `materials/models/fallen_squad/fs_military_upper|lower` (DXT1, `patch` de `common_infected_shared.vmt`). El casco y el chaleco usan el `cim_riot` del juego.
- **Skins:** las 16 del militar son variantes de cara (solo cambian los materiales de la cabeza); el cuerpo visible usa la 0. `generar_soldado.py` añade al final la del infectado oculto (`SKIN_HIDDEN`, 16), con todos los materiales cambiados por `fs_invisible.vmt` (`$no_draw`), y falla si `FS.SKIN_HIDDEN` de `core.nut` no coincide. Como `$renamematerial` cambia el nombre en el sitio, cada fila de `$texturegroup` usa ya `fs_military_upper|lower` y nombra los 9 materiales de las mallas.
- El antidisturbios ignora el tinte (`m_clrRender`) y el militar no tiene variantes de cuerpo ni tinte: cualquier cambio de aspecto pasa por recompilar con materiales propios.

## Una sola entidad

El común puede reproducir él mismo las animaciones de superviviente si su modelo las incluye (`$includemodel "survivors/anim_namvet.mdl"` en el QC del soldado; los huesos coinciden por nombre). Comprobado en el juego con un común que llevaba ese modelo y una secuencia forzada con `SetSequence` en cada tick:

- **La IA no pisa la secuencia.** Se mantuvo en todos los ticks salvo el primero, andando, quieto y agachado. Al dejar de forzarla, la IA la cambia en cuanto el común cambia de actividad.
- **El movimiento no depende de la secuencia.** Con `Idle_Standing_Rifle` forzada el común sigue la ruta de `CommandABot` a la velocidad normal (se desliza sin mover las piernas), así que la secuencia de correr o andar la tiene que elegir el script según la velocidad.
- **Los huesos del servidor siguen la secuencia**, y con ellos los hitboxes: la cabeza (`GetBoneOrigin` de `ValveBiped.Bip01_Head1`) queda a 60 u del suelo de pie y a 43 u con `Idle_Crouching_Rifle`. Con una sola entidad, agacharse movería los impactos con el cuerpo.
- **La malla del soldado se deforma bien** con las animaciones de Bill, sin estiramientos visibles (visto con el común quieto: de pie, corriendo en el sitio y agachado).

Lo que queda por resolver antes de cambiar el diseño:

- **Velocidad de reproducción.** La IA ajusta `m_flPlaybackRate` a la velocidad del común (hasta 4 con `Run_Rifle` y 5 con `Walk_Rifle`), así que habría que fijarla por script (`NetProps`) para que las piernas no se aceleren.
- **Parámetros de pose.** En el modelo combinado el orden lo ponen los modelos incluidos (el del soldado no declara ninguno), así que no coincide con los índices de `fs_skeleton.mdl`. La IA escribe por su cuenta los índices 2 y 3 al moverse (probablemente la dirección de las piernas); falta saber el nombre de cada índice para la puntería (`body_pitch`).
- **Animaciones propias del común.** Forzar la secuencia en cada tick taparía las de trepar, empujones y tambaleos; habría que detectarlas y no forzar mientras duran.
- **Arma.** El modelo del soldado no tiene el attachment `weapon_bone`; habría que añadirlo al QC para emparentar el arma al común.
- **Capas.** El VScript no puede añadir gestos ni capas: disparar y recargar seguirían siendo secuencias de cuerpo entero (`FS_Shoot_*`, `FS_Reload_*`), como ahora.

## Limitaciones conocidas y mejoras posibles

- **De lejos y con niebla**, el uniforme gris se distingue poco de un militar normal; lo que más destaca es el casco. Si hace falta, sube `-Light` o ensancha el brazalete.
- Un cliente sin el addon no tiene los huesos del esqueleto; lo esperable es que vea el cuerpo en la pose de referencia.
- El aviso `Tried to create bone follower on invalid bone joint27` al cargar algunos mapas viene del propio mapa, no del mod.
