# Diseño e IA

Fallen Squad añade a cada capítulo un escuadrón de 4 soldados infectados armados («caídos») que emboscan a los supervivientes. Son soldados infectados que conservan el comportamiento militar por instinto. Funciona en cooperativo, realismo y versus.

## Código

| Archivo | Contenido |
|---|---|
| `director_base_addon.nut` | Carga el mod. |
| `fallen_squad.nut` | Crea la tabla `::FallenSquad`, carga los módulos de `fallen_squad/` en orden y llama a `Start`. Cada módulo añade sus constantes y funciones con `FS.Nombre <- ...`; se llaman entre sí por la tabla, así que el orden solo importa para `events` y `Start`. |
| `fallen_squad/core.nut` | Modelos, máscaras de trazado, estado común (`Units`, `Active`…), arranque (`Start`), repaso de la escuadra (`UpdateUnits`), versus y utilidades (visión, paredes, sonidos). |
| `fallen_squad/settings.nut` | Ajustes del jugador (`config.txt`): valores por defecto, rangos, textos, migración de nombres antiguos y carga. |
| `fallen_squad/loadout.nut` | Papeles (`Roles`), armas (`Weapons`), arrojadizos, botiquines, sonidos y radio; reparto de armas y manejo de los cargadores. |
| `fallen_squad/spawn.nut` | Aparición de un soldado: cuerpo oculto, esqueleto y uniforme (el soldado se compone de varias piezas, ver [modelo_animaciones.md](modelo_animaciones.md)). |
| `fallen_squad/animation.nut` | Movimiento, giro, piernas, trepadas y armas en la mano. |
| `fallen_squad/laser.nut` | Mira láser del francotirador. |
| `fallen_squad/death.nut` | Muerte, caída y cadáveres. |
| `fallen_squad/targeting.nut` | Objetivo de cada papel y puntería (`AIM_*`, `SPREAD_*`). |
| `fallen_squad/ai.nut` | Repaso de cada soldado (`UpdateUnit`) y arma en la mano (`ChooseSlot`). |
| `fallen_squad/attack.nut` | Disparos, golpes, fuego de supresión y balas que pasan rozando. |
| `fallen_squad/damage.nut` | Daño recibido (topes, chaleco del asalto, fuego) y hecho (escala por papel y dificultad, tope por superviviente). |
| `fallen_squad/doors.nut` | Puertas que cortan el paso: las abre o las rompe. |
| `fallen_squad/healing.nut` | Curación. |
| `fallen_squad/loot.nut` | Armas mejores que recogen del suelo y lo que sueltan al morir. |
| `fallen_squad/throwables.nut` | Molotov, bomba, bilis y granadas del lanzagranadas; la molotov de cobertura y la del francotirador; sacar a alguien de su escondite. |
| `fallen_squad/chat.nut` | Comandos de chat (`!caidos`, `!emboscada`, `!caido`) y textos en español e inglés. |
| `fallen_squad/menu.nut` | Menú de ajustes en el chat (`!fs`). |
| `fallen_squad/squad.nut` | Tácticas de la escuadra: emboscadas (primera en ruta, recolocación y final junto al refugio), reacciones a una baja, retirada ante el Tank o la Witch. |
| `fallen_squad/rush.nut` | El grupo pasa de largo: refuerzos en el refugio y horda. |
| `fallen_squad/terrain.nut` | Sitios donde aparecer, esconderse y disparar, y el nido del francotirador. |
| `fallen_squad/states.nut` | Estados `flank`, `fire`, `cover`, `charge` y `retreat`, distancias de cada papel y caza. |
| `fallen_squad/rob.nut` | Robo de botiquines y armas a los supervivientes (estado `rob`). |
| `fallen_squad/events.nut` | Eventos del juego (muertes, daño, chat). |

## Escuadrón y roles

4 por capítulo (`soldiers`). Cada uno tiene un rol fijo:

| Rol | Armas | Comportamiento |
|---|---|---|
| Granadero | Lanzagranadas + Magnum | Se mantiene a distancia (`keep` 450). Dispara una granada cada 4 s (cargador de 1) y usa la Magnum mientras recarga, si el blanco está a menos de `GRENADE_MIN` (300 u) o si hay un compañero a menos de `GRENADE_RADIUS` del blanco. Con `arrojadizos = 0` lleva subfusil. |
| Francotirador | Rifle de caza (siempre: no recoge otros rifles) y una molotov | Aparece ya en un nido si lo hay (`FindSniperNest`, desde `FindAmbushPos`): escondido de donde están los supervivientes, pero con línea de tiro a `SNIPER_ROUTE_SEEN` (2) de `SNIPER_ROUTE_POINTS` (4) zonas del camino entre `SNIPER_ROUTE_FROM` y `SNIPER_ROUTE_TO` (4–14 %) por delante del primero; a `SNIPER_NEST_NEAR`–`SNIPER_NEST_FAR` (900–2000 u) de ellos, por delante en el recorrido, no más bajo que `SNIPER_NEST_LOW` (60 u) y cuanto más alto mejor (los mismos pesos de altura que abajo); como mucho `SNIPER_NEST_TRIES` (24) candidatos. La consola lo anota (`#id aparece en nido: X u por encima del primero, a Y u; ve N de M puntos del camino`). Allí espera quieto (`u.planted`) y cuenta como en posición; tras el ataque sigue mientras tenga a alguien a tiro, o mientras no haya visto a nadie, hasta `SNIPER_NEST_WAIT` (14 s, menos que la retirada sin contacto); no lo cuenta como dejado atrás (`LeftBehind`) ni se aparta porque le hieran viéndolos. Allí se cubre solo si se le acercan a menos de `SNIPER_CLOSE` (450 u, ver `KeepMin`), no a menos de su distancia normal (850 u). Si cae un compañero, `CoverMolotov` no lo elige para lanzar ni lo manda a cubrirse. Si el grupo pasa de largo (`RushNow`), no se retira con los demás (`u.rushStay`): sigue disparando desde el nido y, al dejarlo, se retira al refugio (`Think`; la consola anota `#id se queda en su nido disparando` y `#id deja su nido: se retira al refugio`). Lo deja si se le acercan a menos de esa distancia, si le hieren sin ver a nadie, al perderlos de vista o al curarse. Después, como el resto de veces, busca un nido para disparar: lejos, alto y difícil de alcanzar a pie, a menos de `SNIPER_NEST_REACH` (1000 u) de camino desde donde está y no más bajo que su objetivo (`SNIPER_NEST_LOW`). Al ordenar los sitios de `FindFlank`, cada unidad de altura sobre el objetivo vale `SNIPER_UP_WEIGHT` (2,5), hasta `SNIPER_PERCH_UP` (700 u). Entre los primeros `SNIPER_PERCH_TRIES` (8) válidos elige el de más puntos con `PerchBonus`: la mitad del rodeo que tendrían que dar los supervivientes por la malla para llegar (hasta `SNIPER_DETOUR_MAX`, 1500 u; sin camino, el máximo). Cada elección queda en la consola (`#id elige nido: X u por encima, rodeo a pie Y u`). Va al nido sin pararse a disparar (`u.nest`) durante `SNIPER_NEST_RUSH` (5 s) como mucho, salvo que le hieran o se le acerquen; una vez allí no lo deja por perderlos de vista hasta pasados `SNIPER_LOST` (5 s), salvo que le hieran sin ver a nadie, que se va al momento. Con el rifle nunca dispara en marcha, ni herido: se planta y luego dispara; en marcha, con alguien a la vista a menos de `SNIPER_PISTOL` (700 u), dispara la magnum (`ChooseSlot`). Si no encuentra ninguno, se acerca a unas 450 u (`SNIPER_CLOSE`) y dispara arrodillado. **Sin nido a tiempo** (`SniperKneel`): tras `SNIPER_KNEEL_AFTER` (6 s) de ataque sin estar en un nido ni disparando (buscando sitio, de camino o a cubierto), en cuanto tiene a alguien a tiro se arrodilla donde está y dispara (`u.kneel`): prefiere hacer daño a protegerse. Así solo se cubre con alguien a menos de `SNIPER_KNEEL_KEEP` (200 u), no se aparta porque le hieran, no se va a curar, `CoverMolotov` no lo mueve y, si el grupo pasa de largo, sigue disparando; apunta mejor: desviación × `SNIPER_KNEEL_AIM` (0,5) y puntería asentada en `SNIPER_KNEEL_SETTLE` (0,6) del tiempo normal. Lo deja al perderlos de vista (`SNIPER_LOST`). La consola lo anota (`#id no encuentra nido a tiempo: se arrodilla y dispara desde donde está`). Desde un tejado dispara aunque estén cerca; si los pierde de vista 5 s, cambia de sitio. Con el rifle, mientras apunta, lleva mira láser como la de los jugadores (`Laser`): un `env_beam` con el material del juego (`effects/laser1`) entre dos `info_particle_target`, de la boca del arma al pecho del objetivo, cortado en la primera pared, con un punto rojo al final que tiembla según la desviación del disparo (`SpreadScale`). |
| Asalto | Escopeta | Es la distracción. Chaleco que para el 50 % del daño de frente, con sonido metálico; 200 % de vida. Abre el ataque `ASSAULT_LEAD` (3 s) antes que los demás: busca sitio de frente al objetivo y, en cuanto lo ve, carga hasta distancia de escopeta (`ASSAULT_STOP`, 350 u), aunque le estén dando. Al cargar se oye bombear la escopeta y habla por radio (`ChargeCall`, como mucho cada 10 s). No se esconde al primer impacto: se cubre al perder `ASSAULT_HURT` (45 %) de la vida en un sitio. |
| Fusilero | M16 o AK47 (puede recoger SG552 o SCAR) | Distancia media. Fuego de supresión: va a por quien está hiriendo a otro soldado, con ráfagas más largas y seguidas (`Suppressing`). |

- **Armas:** de nivel 2 como máximo (salvo el lanzagranadas del granadero, que nadie recoge del mapa), nada de cuerpo a cuerpo. La secundaria es siempre la Magnum. El granadero suelta su lanzagranadas al morir.
- **Mejora de arma:** dentro de su rol, recogen una mejor si la encuentran (`SeekWeapon`).

## Combate

- **Emboscada, no ataque frontal:** aviso por radio, aparecen escalonados y ocultos, flanquean y atacan juntos. Buscan cobertura en vez de quedarse cara a cara. Quien aparece cuando los suyos ya están atacando se une al ataque sin retrasarlo (`SpawnQueued`, `Fighting`).
- **El asalto abre el ataque:** cuando más de la mitad están en posición, `StrikeAt` pasa a dentro de `ASSAULT_LEAD` s (`AssaultLead`, solo si hay un asalto vivo que no se esté retirando) y cada uno ataca en `StrikeTime(u)`: el asalto ya, los demás al llegar `StrikeAt`. Si los descubren, atacan todos en el acto. `StrikeAt` solo se adelanta. En `FindFlank`, el asalto atacando prefiere los sitios de frente al objetivo (los demás los evitan) y no evita cruzar por delante.
- **Presión:**
  - Disparan aunque los estén mirando, y también mientras se retiran a cubierto (fuego de supresión).
  - Tras empezar el ataque, colocándose disparan a todo lo que esté a tiro (`Range`).
  - Se recolocan de uno en uno (`SQUAD_RELOCATE_GAP`, 2,5 s) mientras los demás cubren (`CoveringFire`).
  - En un sitio de disparo siguen disparando mientras no les castiguen: solo se cubren al perder `RELOCATE_HURT` (25 %) de la vida en ese sitio, y como mucho una vez cada `RELOCATE_GAP` (10 s, `MayRelocate`).
  - Si llegan a cubierto y los ven, responden desde ahí.
  - Se centran en el superviviente con menos vida.
- **Caza:** tras `HUNT_AFTER` (7 s) sin ver a nadie, van a por su objetivo. Primero al último sitio donde lo vieron (`seenPos`) y, si no está, a donde está.
- **Atacan o se van, nunca se quedan rondando:** mientras queda un soldado en la emboscada, el director no crea especiales (`InAmbush`). Por eso quien se descuelga deja la emboscada (`WithdrawTo`): va a la emboscada del refugio o, si ya estaba en ella, desaparece del mapa.
  - Si el grupo lo deja atrás (a más de 1600 u y sin verlo durante 4 s; 3000 u si es el último antes del ataque), se retira en el acto (`LeftBehind`).
  - Si lleva `NoContact()` atacando sin ver a nadie ni recibir un tiro, pasa a retirarse (`LostContact`). Es medio ciclo de especiales: la mitad de `director_special_respawn_interval` (lo que tarda el director en reponer un especial; 45 s por defecto, así que 22,5 s), entre 15 y 35 s (`SpecialGap`). Mientras la escuadra sigue en la emboscada no hay especiales nuevos, así que sin combate no los bloquea más de medio ciclo.
  - Si el motor lo borra (suele pasar cuando queda muy atrás), antes del ataque vuelve a la cola para aparecer de nuevo; si ya estaba atacando, deja la emboscada igual que los demás. Al empezar un final el juego borra los infectados comunes, y con ellos a los soldados: los que borra en los `FINALE_CLEAR` (3 s) siguientes a `finale_start` (`FinaleAt`) vuelven a la cola y siguen con la emboscada.
- **Puertas** (`BashDoor`): el infectado oculto no abre puertas. Si un soldado lleva 1 s sin acercarse a donde va y tiene una puerta a menos de `DOOR_SEEK` (130 u) en esa dirección, se pega a ella (`DoorFront`) y la golpea con un empujón de culata cada `DOOR_GAP` (0,8 s). `DoorAction` decide qué hacer con ella:
  - Si el juego la deja romper (`m_takedamage` 2 y con vida), le quita `DOOR_HIT` por golpe: una de 1000 cae en 4 golpes, unos 3 s. Esté cerrada, abierta o a medio abrir: abierta también puede cortar el paso.
  - Si no se rompe, la abre de un empujón (`OpenAwayFrom`), pero solo si está cerrada y no tiene nombre, porque una puerta con nombre suele ser parte de un evento del mapa.
  - Las cerradas con llave y las del refugio (`prop_door_rotating_checkpoint`) no las toca.
  - Si en 3 s no consigue pegarse a ella, lo deja y no lo vuelve a intentar en 4 s.
  - A una abierta o a medio abrir, y a cualquiera viendo a un superviviente, solo va si lleva 1 s parado (en cada medio segundo se mueve menos de `DOOR_STILL`, 10 u), la tiene pegada (a menos de `DOOR_NEAR`, 60 u) y está entre él y donde va (`DoorBetween`): rodeando una hoja abierta tampoco se acerca a donde va. Viendo a alguien deja de golpearla si se separa de ella.
  - A menos de 100 u de donde va se da por llegado, salvo que la puerta esté en medio (`DoorBetween`): así no se queda quieto junto a una puerta cerrada con los supervivientes al otro lado.
- **Atascos:**
  - `Stuck` descarta durante `BLOCK_TIME` (10 s) el sitio al que no consigue llegar, para que la búsqueda siguiente no devuelva el mismo (`Block`, `Crowded`).
  - Si le dan sin ver a quien (castigo reciente por encima de `PAIN_LIMIT`, 8 % de la vida, que se olvida a `PAIN_FADE`, 4 % por segundo; ver `Pain` y `UnderFire`) y está parado, no espera a que venza su estado: deja ese sitio (descartado) y busca otro desde donde disparar (`Pinned`, como mucho cada 3 s).
  - Si lleva `CLIMB_STALL` (1,5 s) trepando sin moverse, se le trata como en el suelo para que se defienda (`ClimbStalled`).
  - Los pasos laterales en estado de fuego se comprueban antes (`StepOk`): sin pared por medio y con suelo transitable.
  - Si le acribillan mientras se cura, deja la cura para luego (`CancelHeal`) y no la vuelve a intentar en 6 s.
- **Granadero contra quien se atrinchera:** a quien lleva `CAMP_TIME` (6 s) quieto fuera de su vista, si lo vio hace 2–10 s, le dispara una granada en arco alto por encima de lo que lo tapa, como mucho cada `LOB_GAP` (8 s) (`TryFlush`). Un soldado con una bomba de tubo robada se la lanza igual.
- **Trepar cuesta:** los sitios más de 48 u por encima del soldado puntúan peor en `FindCover` y `FindFlank` (`ClimbCost`, `CLIMB_COST` 4 por unidad; la mitad para el francotirador).
- **Ráfagas cortas** de longitud variable.

## Desafiantes pero justos

Constantes `AIM_*` y `SPREAD_*` en `fallen_squad/targeting.nut`; `DPS_CAP` y `CAP_BURST` en `fallen_squad/damage.nut`.

- **Puntería que se asienta** (`SpreadScale`):
  - Empieza con el triple de desviación (`AIM_START`) y en 1,6 s (`AIM_SETTLE`, Normal; 1 s en Experto) baja a 0,75 de la de la tabla de armas (`AIM_BEST`). Se reinicia al cambiar de objetivo o al recuperarlo de vista.
  - Solo empieza a asentarse al lanzar su ataque (`StrikeTime`).
  - Peor si el soldado se mueve (×1,5), si el objetivo no lo está mirando (×1,4) o si está dando fuego de cobertura (×1,25).
  - El fusilero apunta mejor (×`RIFLE_AIM`, 0,6) y moverse no le afecta. La línea `FSM TIROS` de la batería da la puntería media con la que dispara cada soldado (`punteria=`, 0–100 %) y qué parte de sus disparos hizo moviéndose (`moviendose=`).
  - Recibir un impacto le hace perder el 40 % de lo asentado (`Flinch`, como mucho cada 0,5 s): suprimirlos sirve.
- **Tope de daño por superviviente** (`HeatRoom`): entre todos los soldados, 12 por segundo en Normal (8,5 en Fácil, 14,7 en Avanzado, 19 en Experto), con 1 s de margen. Lo que pasa del tope se convierte en fallo, y el último impacto que cabe solo quita lo que queda. Ajustable con `tope_dano`. La granada cuenta con 2 s de margen (`BLAST_BURST`): de golpe puede quitar hasta 24 en Normal y luego frena las balas un momento. La bomba de tubo y la molotov quedan fuera, porque avisan.
- **Daño real:** en Avanzado y Experto el juego reduce a la mitad el daño de un infectado al que el superviviente no mira; de frente llega entero. `RealScale` lo tiene en cuenta para el tope.
- **Silbido de bala** (`Whiz`): cada fallo cerca del objetivo suena en el punto por donde pasa la bala (`weapons/fx/nearmiss/`).
- **Reacción:** si el superviviente aparece a la espalda del soldado, tarda 0,5 s más en reaccionar (`Behind`). Si pierde de vista a su objetivo menos de `REACQUIRE` (1 s) y vuelve a verlo, no reacciona ni apunta desde cero: con el objetivo asomando y escondiéndose no llegaba a disparar nunca.
- **Le disparan sin ver a su objetivo:** responde a quien le dispara durante `HIT_BY_KEEP` (1,5 s), si lo ve y lo tiene a tiro (`hitBy`, desde `LimitDamage`).
- **Objetivo** (`TargetScore`): cada papel puntúa a los supervivientes a su manera, sobre la distancia y con 4000 de castigo si no lo ve (1500 el asalto, que caza a su presa):
  - Asalto: el de pie con menos vida, para tumbarlo (hasta 2500 de ventaja con la vida a cero); un caído, +3000.
  - Fusilero: reparte el daño: +500 por cada compañero que ya apunta a ese superviviente y ventaja para quien aún tiene margen en el tope (`HeatRoom`, ×30). Más allá de `RIFLE_REACH` (600 u), cada unidad cuenta `RIFLE_FAR` (3) veces: a esa distancia su arma falla casi todo. Fuego de supresión: si lo ve y ha herido a otro soldado hace menos de `SUPPRESS_KEEP` (3 s), −`SUPPRESS_PULL` (1500); mientras le dispara, cada ráfaga lleva `SUPPRESS_BURST` (3) balas más y la pausa se multiplica por `SUPPRESS_PAUSE` (0,7). La línea `FSM TIROS` de la batería cuenta sus disparos de supresión (`supresion=`).
  - Granadero: donde haya más juntos: −700 por cada otro superviviente dentro de `GRENADE_RADIUS`. Un caído a la vista, −2500: la granada alcanza a quien vaya a levantarlo.
  - No lo cambian por poco (250 u de histéresis) y, salvo el granadero, si el elegido ya está en el tope prefieren a otro visible.
- **Objetivo del francotirador** (`SniperTarget`): su presa es el superviviente de pie con más vida (con la temporal); otro necesita `SNIPER_PREY_KEEP` (15) de ventaja para quitarle el puesto. Va a por ella aunque no la vea. Si se tapa, la espera `SNIPER_PREY_WAIT` (2 s) antes de cambiar. Si no la tiene a tiro (tapada o más allá de `sniper_range`), dispara mientras tanto al más cercano que sí lo esté (300 u de ventaja al que ya apuntaba), sin contar los caídos. Con el rifle no dispara hasta tener la puntería asentada (`AimProgress` ≥ 1, `AIM_SETTLE`): menos disparos, pero con la menor desviación; a su distancia, con la del principio fallaba casi todos. Herido hace menos de `SNIPER_HURT_FIRE` (2 s), dispara sin esperar: cada impacto le quita puntería (`Flinch`) y bajo fuego se quedaba parado sin responder. Así no comparte objetivo con el resto, que se ceba con el más herido, y su presa no tiene el tope de daño lleno.
- **Molotov del francotirador** (`SniperMolotov`): lleva una (sin `explosives`, ninguna) y no la lanza al azar como los demás arrojadizos (`TryThrow`). La guarda para tres casos, por este orden: un caído que ve; su objetivo atrincherado (escondido y quieto, 2–10 s después de perderlo de vista, como `TryFlush`); y cortar el paso al grupo, a `SNIPER_CUT_AHEAD` (250 u) por delante del primero que corre (más de `SNIPER_CUT_SPEED`, 170 u/s) hacia delante en el recorrido. Solo ya atacando, entre `ThrowMin` (500 u) y `SNIPER_THROW_MAX` (1300 u), sin compañeros ni Witch a menos de 300 u de donde cae y si el arco no choca (`Lob`).

## Vida, daño, botín y movimiento

- **Vida:** de mini jefe, según la dificultad. En Normal, 1200 puntos (`health_normal = 120` × 10). Cada papel la multiplica por su `health_<papel>` (`RoleLife`, con el nombre del papel en inglés de `RoleEn`): el de asalto, 200 % (2400 en Normal).
- **Daño por papel:** `HitDamage(amount, u)` multiplica por `damage`, la dificultad y el `damage_<papel>` del soldado; en las explosiones cuenta el papel de quien disparó.
- **Tope por golpe** (`LimitDamage`), sobre la vida base: una bala quita como mucho el 15 %, un cartucho el 35 % y una explosión el 45 %. El cuerpo a cuerpo (afilado, contundente o motosierra) quita el 10 % por golpe y, entre todos los atacantes, como mucho el 10 % por segundo (`MELEE_HIT`, `MELEE_RATE`): 10 golpes desde la vida completa, o unos 10 s de motosierra.
- **Chaleco del asalto:** se aplica después del tope por golpe.
- **Botín:** al morir sueltan sus armas, sus consumibles y, si no llevan ninguno, unas pastillas o adrenalina (`DropEverything`). Roban consumibles a los supervivientes incapacitados, con aviso en el chat. Con `loot = 0` solo sueltan lo que cogieron (`Item(..., taken)`): lo robado y las armas sueltas que recogieron del mapa; lo robado no lo usan, lo guardan.
- **Movimiento:** a velocidad de superviviente corriendo; más lentos con poca vida. No disparan mientras trepan, salvo si se quedan enganchados (`ClimbStalled`).

## Retiradas y reacciones

- **Tank y Witch:** nunca aparecen con un Tank o una Witch cerca. Ante un Tank se retiran y esperan `TANK_WAIT` (60 s) tras su muerte. Con `attack_with_witch` pueden aprovechar a la Witch.
- **Reacción a una baja**, sorteada con los pesos de la configuración: retirarse al refugio, resistir hasta el final o lanzar una molotov de cobertura y retroceder (`CoverMolotov`; el francotirador en su nido de aparición ni la lanza ni retrocede). Pasado `LAST_STAND_FLOW` (80 % del mapa) ya no se retiran.
- **Versus:** la reacción, las armas sorteadas y el punto de la primera emboscada se repiten en las dos mitades. La segunda mitad vuelve a cargar los scripts, así que `RollWeapons` guarda el sorteo con `SaveTable` junto con el nombre del mapa, y solo lo reutiliza en la segunda mitad (`SecondHalf`) del mismo mapa.
- **Molotov:** se avisa 2 s antes con `grenade09.wav` («Throwing a Molotov»), dicho por uno de los 3 supervivientes masculinos al azar, con tono más grave.
- **Tras la primera baja** mantienen más distancia.
- **Retirada fuera de vista:** se teletransportan al refugio para preparar la emboscada final. Huyendo buscan cobertura y se van en cuanto ningún superviviente los ve a más de 400 u. Si llevan un ciclo de especiales entero (`SpecialGap()`, 45 s por defecto; al menos `NoContact()` + 10 s) sin que nadie les vea ni les dispare y están a más de 1200 u de todos, se van aunque no encuentren dónde esconderse (mapas abiertos).
- **Rush** (`Rushed`): el grupo pasa de largo junto a la primera emboscada ya empezado el ataque. Cuenta si los soldados que siguen peleando, todos menos uno (el que les persigue de cerca) y al menos dos, quedan `RUSH_PASS` (4 %) del recorrido por detrás del penúltimo superviviente, para que uno rezagado no tape el rush de los demás, medido desde donde estaba cada soldado al empezar el ataque (o al aparecer, si llega después): la emboscada coloca soldados a la espalda del grupo, y esos ya están por detrás sin que nadie haya pasado de largo. Cuenta que el grupo se le aleje `RUSH_PASS` más de lo que ya lo estaba (si estaba por delante o al lado, desde 0) y que ese superviviente haya avanzado otro tanto desde el ataque, para que un soldado que se aparta hacia atrás para flanquear no cuente. Y solo si el grupo no está peleando con la escuadra: ningún superviviente ha herido a un soldado en `RUSH_CALM` (8 s; `Engaged`, con el último impacto en `SquadHitAt`, que apunta `LimitDamage`). Un grupo rápido que va disparando avanza mucho, pero no pasa de largo. Al saltar, la consola da el avance del grupo, los segundos sin herir a nadie y la distancia de cada soldado, ahora y al empezar (`CheckRush`), o si el grupo deja atrás a un soldado (`LeftBehind`, o el motor lo borra ya atacando) sin haber abatido a ninguno, o a dos o más, también sin estar peleando (`RanPast`). Una vez por capítulo (`RushNow`):
  - Los que quedan en la primera emboscada se retiran a esperar en el refugio, salvo el francotirador en su nido de aparición, que sigue disparando y se retira al dejarlo (`u.rushStay`).
  - La emboscada del refugio empieza a `RUSH_REFUGE` (3000 u) de su puerta en vez de 1300, para que dé tiempo a que aparezcan, y ataca en cuanto el grupo está a `RUSH_STRIKE` (900 u), sin esperar a colocarse. Aparecen a menos de 1000 u de la entrada (no alrededor del grupo, que aún está lejos) y prefieren los que tienen a tiro la entrada (`DoorOut`: el punto del suelo de fuera más cercano a la puerta; el origen de la puerta está en la bisagra, dentro de ella).
  - Con `backup_if_rushed` > 0, otro soldado avisa por radio, sale un aviso en el chat y aparecen ese número de comunes ocultos a unos 900 u por delante del grupo, `HORDE_BATCH` (2) por repaso (crear cada uno cuesta 2-3 ms), con la orden de atacar al superviviente más cercano (`SpawnHorde`). `Director.ResetMobTimer` y `ZSpawn` (tipo 10) no crean una horda de forma fiable, por eso se crean a mano.
- **Acorralados:** si a los 15 s de retirada alguien les ha visto o disparado en los últimos 3 s, se revuelven y pelean hasta el final. Sin contacto siguen huyendo: no se dan la vuelta para luego volver a retirarse.

## Visual y sonido

- **Modelo:** militar de L4D1 con casco y chaleco de antidisturbios, uniforme gris y brazaletes rojos (ver [modelo_animaciones.md](modelo_animaciones.md)).
- **Aviso por radio** antes de la emboscada, y bombeo de escopeta más radio cuando carga el asalto.
- **Granada del lanzagranadas** (`LaunchGrenade`): estampido al salir, se ve volar (`w_he_grenade`) y estalla al chocar. Daño 15 en el centro (Normal, antes de `damage` y la dificultad), que baja a 0 en 220 u; a menos de 100 u el superviviente se tambalea. Vuela a ~1100 u/s en arco y no adelanta el tiro: corriendo se esquiva casi siempre. Su desvío sigue las mismas reglas que las balas.
- **Bomba de tubo** (solo si un soldado roba una): mecha de 4 s, unos 11–14 pitidos cada vez más rápidos, luz roja, daño 45 y radio 300.

## Daño medido

Medido con `py tareas.py medir` (ver [desarrollo.md](desarrollo.md#medir-el-daño-y-el-aguante)): `--modo fijo` para la primera tabla y `--modo escuadra` para la segunda.

Un soldado a unos 600 u de tres bots quietos y juntos que no responden (`sb_stop 1`), 30 s, Normal, c1m2. Daño total entre los tres bots, por segundo. Es el peor caso: contra supervivientes que se mueven y disparan, mucho menos.

| Rol y arma | Daño/s | Notas |
|---|---|---|
| Fusilero: subfusil, M16, AK47, SCAR | 0,6–2,0 | ~1,3–1,5 disparos/s, ~15–25 % de impactos a 600 u; mucha variación entre pruebas |
| Asalto: escopeta, SPAS | 1,9–2,1 | Carga hasta ~350 u |
| Francotirador: caza, AWP | 0,9–1,2 | Pocos disparos; busca sitio lejano |
| Granadero: lanzagranadas + Magnum | 1,5–5,1 | Con los tres juntos, cada granada alcanza a todos (1,5–1,7 por bot); separados, ~1,5–2,5 |

Aguante contra cuatro bots activos (subfusiles y escopetas de nivel 1, munición infinita, curación automática, Normal), la escuadra entera a la vez y apareciendo oculta, como en una emboscada. Cinco pruebas:

| Rol | Primer disparo | Vive | Daño recibido/s | Daño que hace/s |
|---|---|---|---|---|
| Asalto | 5–7 s | 18–42 s | 57–136 (mediana ~70) | 0,7–1,7 |
| Granadero | 9–15 s | 20–95 s | 13–59 | 2,2–3,9 |
| Fusilero | 9–28 s | 29–59 s | 20–41 | 0,1–0,3 |
| Francotirador | 7–25 s | 17–120 s | 1–70 (casi siempre 8–20) | 0,2–1,1 |

El asalto dispara primero y, mientras vive, recibe aproximadamente el doble de fuego por segundo que cualquier otro: hace de distracción. Con el chaleco, de lo que le llega para entre el 16 % y el 53 %, según cuánto le den de frente. Solo contra los cuatro bots, carga hasta ellos y cae en 13–17 s.

## Rendimiento

- **Una búsqueda cara por repaso** de la IA (0,1 s) para toda la escuadra (`MaySearch`, `SEARCH_BUDGET` = 1): flanqueo, cobertura, retirada y aparición. Quien no tiene turno sigue hacia su sitio y busca en el siguiente repaso: `ThinkFlank` deja `stateUntil` vencido y `ThinkCover`/`ThinkRetreat` dejan `spot` a null. `Stuck` apunta la hora: no llamarlo dos veces seguidas.
- **Aparición en dos repasos:** primero se busca sitio (`q.pos`) y después se crea el soldado (`SpawnQueued`).
- **Cola de reaparición** (`Queue`): se prueba un soldado por intento, por turnos. Con más de `ARRIVE_SEARCH_MAX` (3000 u) de recorrido posible no se comprueba el camino por la malla (`CanArrive`), basta la línea recta.
- **`AreasAround`** elige las zonas al azar intercambiándolas, sin `remove`.
- **Costes de referencia** (c1m3): un repaso normal de la IA o `UpdateHands`, menos de 1 ms; `FindFlank`, ~1,3 ms; `FindCover`/`FindAmbushPos`, hasta ~5 ms; `SeekWeapon`, ~0,6 ms cada 2 s; `MakeBody`, ~3 ms (lo crea el motor); `Dress` + `Equip`, ~0,5 ms. Con 8 soldados, el repaso más caro ronda los 7 ms.
- El aviso `SCRIPT PERF WARNING "<lambda or free run script>"` de 1,5–4 ms aparece en cualquier partida, con o sin el mod.

## Configuración (`left4dead2\ems\fallen_squad\config.txt`)

| Clave | Por defecto | Significado |
|---|---|---|
| `soldiers` | 4 | Caídos por capítulo |
| `health_easy` / `health_normal` / `health_advanced` / `health_expert` | 90 / 120 / 150 / 180 | Vida ×10 según la dificultad |
| `damage` | 1 | Multiplicador del daño que hacen |
| `accuracy` | 1 | Multiplicador de puntería |
| `range` | 1400 | Distancia máxima de disparo |
| `sniper_range` | 2400 | Distancia máxima de disparo del francotirador |
| `explosives` | 1 | 1 = el granadero lleva lanzagranadas y el francotirador una molotov; 0 = sin explosivos (el granadero lleva subfusil) |
| `healing` | 1 | Si usan botiquín y pastillas |
| `loot` | 1 | Si dejan botín al morir; con 0 solo devuelven lo que robaron o recogieron del mapa |
| `attack_with_witch` | 0 | Si atacan con una Witch cerca |
| `specials_in_ambush` | 0 | Si aparecen infectados especiales durante la emboscada |
| `backup_if_rushed` | 15 | Comunes que llegan si el grupo pasa de largo junto al escuadrón (0 = ninguno) |
| `loss_retreat` / `loss_stand` / `loss_molotov` | 15 / 50 / 35 | Pesos de la reacción a una baja |
| `damage_assault` / `damage_rifleman` / `damage_grenadier` / `damage_sniper` | 100 / 100 / 100 / 100 | Daño de cada papel en %, sobre `damage` |
| `health_assault` / `health_rifleman` / `health_grenadier` / `health_sniper` | 200 / 100 / 100 / 100 | Vida de cada papel en %, sobre `health_easy`... `health_expert` |
| `assault_armor` | 50 | % de daño que para el chaleco |
| `damage_cap` | 100 | % del tope de daño por segundo que recibe un superviviente entre todos (0 = sin tope) |
| `debug` | 0 | Registro detallado |

- El archivo se crea en la primera partida. Los cambios se aplican al empezar o reiniciar un capítulo.
- Las claves van en inglés. Un archivo con los nombres en español de la versión 0.4 conserva sus valores: `OldNames` traduce cada nombre antiguo al nuevo y el archivo se reescribe con los nuevos (si trae los dos, manda el nuevo).
- Si cambia un valor por defecto, añade el antiguo a `OldDefaults`: `LoadConfig` actualiza los archivos que lo conserven y respeta lo que el jugador haya editado.
- Comentarios en español e inglés (`// ES:` y `// EN:`), solo en ASCII, sacados de `CfgNotes` (uno por clave) y `CfgHeads` (antes de un grupo). Al leer se ignora todo lo que va desde `//`, también detrás de un valor. Un archivo sin `// EN:` se reescribe con comentarios conservando sus valores.
- Cada valor se recorta al rango de `CfgRange` (por ejemplo, `health_<papel>` entre 10 y 1000 y `damage_<papel>` entre 0 y 1000) y se avisa en la consola.
- Si añades una clave, añade también su comentario a `CfgNotes`, su rango a `CfgRange` y su nombre en el chat a `CfgLabels` (`menu.nut`).
- `SaveConfig` escribe el archivo: lo llaman `LoadConfig` (si hay que completarlo) y el menú `!fs` en cada cambio.

## Comandos de chat (solo el anfitrión)

- `!caidos` / `!fallen`: estado del escuadrón (vivos, en espera, % del mapa de la primera emboscada).
- `!emboscada` / `!ambush`: fuerza la emboscada ya. Si la primera ya salió, prepara un escuadrón nuevo. Responde en el chat cuántos vienen, si esperan a que el grupo salga del refugio o si el modo de juego no admite emboscadas.
- `!caidos` y `!caido` también valen con tilde (`!caídos`, `!caído`).
- `!fs` (`menu.nut`, `MenuCommand`): menú de ajustes. Lo puede usar cualquiera para verlos, pero solo el anfitrión los cambia. `!fs` lista `CfgOrder` por páginas de `MENU_LINES` (`!fs más` / `more` / `+` pasa a la siguiente); `!fs <n|clave>` da el detalle (valor, por defecto, rango, cuándo se aplica); `!fs <n|clave> <valor>` (o `<clave>=<valor>`) lo recorta al rango de `CfgRange`, redondea las claves enteras, lo guarda con `SaveConfig` y lo anuncia a todos; `!fs reset [n|clave]` vuelve a los valores por defecto. Lo que se lee al crear el escuadrón (`CfgNextChapter`: `soldiers`, `health_*`, `explosives`, `healing`) se aplica desde el siguiente capítulo; el resto, al momento.
- `!caido [rol] [arma]` / `!soldier [role] [weapon]`: hace aparecer uno delante (`!caido asalto spas`). Los nombres en inglés están en `RoleEn` y `WeaponEn`, y `FromEnglish` los pasa a la clave interna; los nombres en español también valen.

## Idioma

Los textos del chat salen en español a quien tiene el juego en `spanish` o `latam`, y en inglés al resto (`Spanish(player)` lee `cl_language` con `Convars.GetClientConvarValue`). Para añadir un texto usa `Tr(player, es, en)`, `Say`, o `SayAll(es, en)` para todos; nunca `ClientPrint` con el texto fijo. `Log` y `Debug` van en español.

## Limitaciones conocidas

- En mapas muy abiertos pasan poco tiempo en estado de fuego y pueden parecer menos agresivos.
- El francotirador no siempre encuentra tejados; cuando dispara desde uno, lo hace poco.
- El soldado son varias entidades (común oculto, esqueleto, cuerpo y arma). Un común puede reproducir las animaciones con arma por sí mismo, pero falta resolver la velocidad, la puntería y sus animaciones propias: ver *Una sola entidad* en [modelo_animaciones.md](modelo_animaciones.md#una-sola-entidad).
