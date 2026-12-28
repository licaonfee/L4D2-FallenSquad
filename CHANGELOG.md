# Cambios / Changelog

*[English below](#english)*

En el Workshop se publica un resumen de cada versión ([workshop/cambios.txt](workshop/cambios.txt)). Este archivo tiene todos los cambios de todas las versiones.

## 0.6

**Animaciones**

- **Movimiento más natural:** al avanzar a trompicones, los soldados ya no alternan a cada momento entre quieto, andar y correr, ni hacen la animación de caer al bajar un bordillo.
- **Giros suaves:** aceleran y frenan al girarse, en vez de dar un giro brusco cada vez que cambian de objetivo o de dirección. El asalto, al girar más despacio, también tarda algo más en poner el chaleco de cara a los sobrevivientes.
- **Disparo y recarga:** en ráfaga ya no tiemblan, el retroceso se ve entero, y pasan de correr a disparar o recargar con una transición más suave.
- Un soldado herido ya no se endereza de golpe en cada disparo.

**Escuadrón**

- **Cada papel elige a su presa:** el asalto va a por el que tiene menos vida para tumbarlo; el fusilero reparte el daño y prefiere a quien no ataca otro soldado; el granadero apunta a donde están juntos la mayoría y, si alguien cae, dispara junto a él para que no lo levanten; el francotirador va a por el que tiene más vida, pero dispara a otro si lo tiene a tiro. Antes todos iban a por el más herido.
- **Francotirador más certero:** con el rifle no dispara hasta haber terminado de apuntar, cuando el punto de su láser ya apenas se mueve. Dispara menos, pero acierta más.
- **El francotirador siempre lleva el rifle de caza:** ya no sale con el scout ni lo cambia por otro rifle que encuentre.
- **Fusilero con fusil y fuego de supresión:** lleva siempre un M16 o un AK47. Protege a sus compañeros: va a por quien está hiriendo a otro soldado, con ráfagas más largas y seguidas. Apunta mejor que el resto y moverse no le resta puntería.
- **Nido del francotirador:** busca para disparar sitios altos y difíciles de alcanzar a pie, a los que tendríais que dar un rodeo largo para llegar. Siempre que puede, aparece ya en uno: escondido, pero dominando el camino por el que vais a pasar, y espera allí a que entréis en su línea de tiro. Desde allí sigue disparando aunque os acerquéis, aunque caiga un compañero y aunque paséis de largo: entonces os dispara por la espalda mientras os tenga a tiro y luego se retira. Si tiene que cambiar de nido, elige uno cercano; con el rifle no dispara en marcha, pero si os acercáis mientras se mueve, saca la magnum. Si no encuentra nido pronto, no se esconde: se arrodilla donde está y dispara, con mejor puntería, aunque se le acerquen o le hieran.
- **Molotov del francotirador:** la guarda para quemar a un caído, sacar a alguien de su escondite o cortar el paso si el grupo avanza corriendo. Con `explosives = 0` no la lleva.
- **Mira láser del francotirador:** con el rifle lleva mira láser, como la de los sobrevivientes. Cuando te apunta se ve el rayo rojo desde su arma y el punto sobre ti: tiembla mucho al empezar a apuntar y cada vez menos a medida que afina la puntería.
- **Retirada más rápida, al ritmo de los especiales:** si pierden de vista a los sobrevivientes, se retiran a los 22,5 s (antes, 35) y, si no encuentran dónde esconderse, se van a los 45 s (antes, 65). Mientras el escuadrón está en la emboscada no aparecen especiales, así que ya no los bloquea más de medio ciclo del director. Los tiempos salen del intervalo de aparición de especiales del servidor: si una mutación o un servidor lo cambia, la retirada se ajusta.

**Ajustes (config.txt)**

- **Menú de ajustes en el chat (`!fs`):** lista los ajustes con su valor y los cambia durante la partida (`!fs damage 1.5`), guardándolos en `config.txt`. Cualquiera puede verlos; solo el anfitrión los cambia, y cada cambio se anuncia en el chat. `!fs reset` vuelve a los valores por defecto. `!fallen`, `!ambush` y `!soldier` siguen igual.
- `loot`: 0 = al morir no sueltan botín; solo devuelven lo que robaron o recogieron del mapa (1 por defecto).

**Correcciones**

- Al empezar un final, el juego borra los infectados comunes, y con ellos a los soldados que esperaban junto al refugio: esa emboscada desaparecía sin pelear. Ahora vuelven a aparecer y siguen con ella.
- En The Passing, los soldados contaban como sobrevivientes a los del primer juego, que son personajes del mapa: podían apuntarles y colocarse o retirarse según dónde estaban ellos. Ahora solo cuentan los del grupo.
- Al empezar la emboscada, a veces solo atacaba uno y los demás se iban al refugio como si los sobrevivientes hubieran pasado de largo. Los soldados que se colocan a la espalda del grupo contaban como adelantados. Ahora solo cuenta si los sobrevivientes dejan atrás al escuadrón sin pelear con él: un grupo rápido que va disparando ya no cuenta como si pasara de largo.
- Un soldado podía quedarse quieto recibiendo disparos sin responder: si le disparaba alguien al que no apuntaba, o si su objetivo asomaba y se escondía, volvía a empezar a reaccionar cada vez. Ahora responde a quien le dispara y no pierde la puntería por perder de vista un momento a su objetivo.

**Desarrollo**

- El código del mod está repartido en módulos por tema (`scripts/vscripts/fallen_squad/`: ajustes, armas, aparición, animación, puntería, combate, tácticas…) en vez de dos archivos grandes. No cambia nada en el juego.

## 0.5

**Escuadrón**

- **Pasar de largo ya no sale gratis:** si los sobrevivientes corren más allá del escuadrón sin enfrentarlo, los que quedan se van al refugio, esperan cerca de la puerta y abren fuego en cuanto se acercan. Además piden refuerzos por radio: llega una horda por delante.

**Ajustes (config.txt)**

- Los nombres de los ajustes pasan a inglés: `soldiers`, `damage`, `accuracy`, `health_normal`, `damage_assault`, `health_assault`... Un `config.txt` anterior conserva los valores editados: al cargarlo se reescribe con los nombres nuevos.
- `backup_if_rushed`: cuántos infectados llegan si los sobrevivientes pasan de largo (15; 0 = ninguno).

**Correcciones**

- Un soldado que moría trepando un muro o una escalera podía quedarse colgado en la pose de trepar. Ahora cae de espaldas hasta el suelo.
- Un soldado que se quedaba atrás seguía en la emboscada y, mientras tanto, no aparecían infectados especiales. Ahora la escuadra ataca hasta el final o se retira: quien se queda atrás, o lleva un rato sin encontrar a los sobrevivientes, se va.
- Los soldados se quedaban atascados ante las puertas cerradas. Ahora las revientan a culatazos y, si la puerta no se puede romper, la abren de un empujón.
- A veces un soldado se quedaba quieto recibiendo disparos: atascado contra un obstáculo, enganchado al trepar o curándose bajo fuego. Ahora cambia de sitio y responde.

## 0.4

**Escuadrón**

- **Asalto:** ahora es la distracción. Abre el ataque unos segundos antes que los demás, de frente y a la vista, y carga hasta tener a tiro de escopeta a los sobrevivientes aunque le estén disparando. Cuando se lanza, se le oye cargar la escopeta y hablar por radio. Tiene el doble de vida que los demás (antes, una vez y media).
- **Granadero:** cambia el subfusil y las bombas de tubo por un lanzagranadas y una Magnum. Dispara una granada cada 4 s; si los sobrevivientes se quedan escondidos sin moverse, se la lanza en arco por encima de la cobertura. Corriendo se esquivan. Al morir suelta el lanzagranadas.
- **Fusilero:** sus armas hacen un 50 % más de daño.

**Ajustes (config.txt)**

- Daño y vida de cada papel por separado (en %, 100 = normal).
- Los valores fuera de rango se recortan y se avisa en la consola, y se puede escribir un comentario detrás de un valor.
- Si nunca se cambió la vida del asalto, pasa sola de 150 a 200. Lo editado se respeta.

**Correcciones**

- Versus: las dos mitades tienen de verdad la misma escuadra (armas, objetos y reacción a la primera baja) y la primera emboscada en el mismo punto.
- Un soldado que aparecía tarde, en pleno combate, hacía que todo el escuadrón dejara de disparar unos segundos. Ahora se une al ataque.

**Otros**

- `!emboscada` responde en el chat: cuántos soldados vienen o por qué no hay emboscada.
- `!caidos` y `!caido` se pueden escribir con o sin tilde.
- Nueva sección en la descripción: "Cómo enfrentarlos".

---

## English

The Workshop gets a short summary of each version ([workshop/cambios.txt](workshop/cambios.txt)). This file has every change of every version.

### 0.6

**Animations**

- **More natural movement:** when moving in fits and starts, soldiers no longer keep flipping between standing, walking and running, or play the falling animation when stepping off a curb.
- **Smooth turning:** they speed up and slow down as they turn, instead of snapping around whenever they change target or direction. Since he turns more slowly, the assault also takes a little longer to bring his vest around to face the survivors.
- **Shooting and reloading:** bursts no longer make them shake, the full recoil plays, and they blend more smoothly from running into shooting or reloading.
- A wounded soldier no longer snaps upright on every shot.

**Squad**

- **Each role picks its prey:** the assault goes after whoever has the least health to bring them down; the rifleman spreads the damage, preferring whoever no other soldier is attacking; the grenadier aims where most survivors are bunched up and, if someone goes down, fires next to them so they can't be picked up; the sniper goes after the healthiest survivor, but shoots another one if he has a clear shot. They all used to go after the most wounded.
- **More accurate sniper:** with his rifle he doesn't fire until he has finished aiming, when his laser dot has nearly stopped moving. He fires less often, but hits more.
- **The sniper always carries the hunting rifle:** he no longer spawns with the scout or swaps it for another rifle he finds.
- **Rifleman with a rifle and suppressive fire:** he always carries an M16 or an AK47. He covers his squadmates: he goes after whoever is hurting another soldier, with longer, closer bursts. He aims better than the rest and moving doesn't hurt his aim.
- **Sniper's nest:** he looks for high spots that are hard to reach on foot, where you would have to take a long way round to get at him. Whenever he can, he spawns already in one: hidden, but overlooking the way you are heading, and waits there until you walk into his line of fire. From there he keeps firing even if you close in, a squadmate goes down or you run past: then he shoots you in the back while he has a shot, and only then falls back. If he has to change nests, he picks a nearby one; he doesn't fire his rifle on the move, but if you close in while he is moving, he draws his magnum. If he can't find a nest quickly, he doesn't hide: he kneels where he is and fires, with better aim, even if you close in or hit him.
- **Sniper molotov:** he saves it to burn a downed survivor, flush someone out of cover or cut the group off if they run ahead. With `explosives = 0` he doesn't carry it.
- **Sniper laser sight:** with his rifle he carries a laser sight, like the survivors'. When he aims at you, you see the red beam from his gun and the dot on you: it wobbles a lot when he starts aiming and less and less as he lines up.
- **Faster retreat, in step with the specials:** if they lose sight of the survivors, they fall back after 22.5 s (was 35) and, if they can't find cover, leave after 45 s (was 65). No specials spawn while the squad is in its ambush, so it no longer holds them back for more than half a director cycle. The timings come from the server's special infected spawn interval: if a mutation or a server changes it, the retreat follows.

**Settings (config.txt)**

- **Settings menu in the chat (`!fs`):** lists the settings with their values and changes them mid-game (`!fs damage 1.5`), saving them to `config.txt`. Anyone can view them; only the host can change them, and every change is announced in the chat. `!fs reset` restores the defaults. `!fallen`, `!ambush` and `!soldier` stay the same.
- `loot`: 0 = they drop no loot when they die; they only give back what they stole or picked up from the map (default 1).

**Fixes**

- When a finale started, the game cleared the common infected, and with them the soldiers waiting by the saferoom: that ambush vanished without a fight. Now they spawn again and carry on.
- In The Passing, the soldiers counted the first game's survivors, who are map characters, as survivors: they could aim at them and position or fall back based on where they stood. Now only your group counts.
- When the ambush started, sometimes only one soldier attacked and the rest fell back to the saferoom as if the survivors had run past. Soldiers taking position behind the group counted as overtaken. Now it only counts when the survivors leave the squad behind without fighting it: a fast group that keeps shooting no longer counts as running past.
- A soldier could stand still taking fire without shooting back: if someone other than his target shot him, or his target kept popping in and out of sight, he started reacting all over again each time. Now he answers whoever shoots him and keeps his aim when he loses sight of his target for a moment.

**Development**

- The mod's code is split into modules by topic (`scripts/vscripts/fallen_squad/`: settings, weapons, spawning, animation, aiming, combat, tactics…) instead of two large files. Nothing changes in game.

### 0.5

**Squad**

- **Rushing past is no longer free:** run past the squad without fighting it and the remaining soldiers fall back to the saferoom, waiting near the door and opening fire as you approach. They also radio for backup: a horde comes at you from ahead.

**Settings (config.txt)**

- Setting names are now in English: `soldiers`, `damage`, `accuracy`, `health_normal`, `damage_assault`, `health_assault`... An older `config.txt` keeps the values you edited: it rewrites itself with the new names when loaded.
- `backup_if_rushed`: how many infected come if you rush past (15; 0 = none).

**Fixes**

- A soldier killed while climbing a wall or a ladder could stay hanging in his climbing pose. He now falls back to the ground.
- A soldier left behind stayed in the ambush, and no special infected spawned in the meantime. The squad now fights to the end or retreats: a soldier who falls behind, or can't find you for a while, leaves.
- Soldiers got stuck at closed doors. They now smash them with their rifle butts, and shove open the ones that can't be broken.
- A soldier sometimes stood still while getting shot: stuck against an obstacle, caught mid-climb or healing under fire. He now moves and fights back.

### 0.4

**Squad**

- **Assault:** he's now the distraction. He opens the attack a few seconds before the others, head-on and in plain sight, and charges into shotgun range even while you're hitting him. When he rushes in, you'll hear him rack his shotgun and call it over the radio. He has twice the health of the others (up from one and a half).
- **Grenadier:** swaps the SMG and pipe bombs for a grenade launcher and a Magnum. Fires a grenade every 4 s; if you hide and stay still, he lobs it over your cover. Keep moving to dodge them. Drops the grenade launcher when he dies.
- **Rifleman:** his weapons deal 50% more damage.

**Settings (config.txt)**

- Damage and health per role (in %, 100 = normal).
- Out-of-range values are clamped with a console warning, and you can add a comment after a value.
- If you never changed the assault's health, it moves from 150 to 200 on its own. Anything you edited is kept.

**Fixes**

- Versus: both halves really get the same squad (weapons, items and reaction to the first loss) and the first ambush in the same spot.
- A soldier spawning late, mid-fight, made the whole squad stop shooting for a few seconds. He now joins the attack.

**Other**

- `!ambush` replies in chat: how many soldiers are coming, or why there's no ambush.
- `!caidos` and `!caido` work with or without the accent.
- New section in the description: "How to beat them".
