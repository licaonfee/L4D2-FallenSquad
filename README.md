# Fallen Squad (beta)

*[English below](#english)*

Mod para **Left 4 Dead 2**. En cada capítulo, un escuadrón de cuatro soldados infectados y armados espera a los sobrevivientes. No atacan en masa como la horda: preparan una emboscada, flanquean, se cubren entre ellos y cada uno elige a quién atacar según su papel.

El mod está en **beta**: sigue en desarrollo y puede presentar fallos. Este repositorio contiene su código y sirve para reportar fallos y proponer mejoras en la sección [Issues](https://github.com/licaonfee/L4D2-FallenSquad/issues). El mod se instala desde el Steam Workshop de Left 4 Dead 2 (buscar "Fallen Squad").

## El escuadrón

| Soldado | Armas | Función |
|---|---|---|
| Asalto | Escopeta | Tiene el doble de vida que los demás y un chaleco antibalas que detiene la mitad del daño recibido de frente. Inicia el ataque corriendo a la vista hacia los sobrevivientes, para distraerlos. Va a por el que tiene menos vida para tumbarlo. |
| Fusilero | M16 o AK47 | Dispara ráfagas cortas a media distancia y reparte el daño: prefiere a quien no está atacando otro soldado. Protege a sus compañeros: si le disparas a otro soldado, te cubre de balas. |
| Granadero | Lanzagranadas y Magnum | Apunta a donde están juntos la mayoría de los sobrevivientes. Si alguien cae, dispara junto a él para que no lo levanten. Si los sobrevivientes permanecen inmóviles detrás de una cobertura, los obliga a salir con granadas lanzadas en arco. |
| Francotirador | Rifle de caza con mira láser | Se ubica en techos y puntos altos, fuera del alcance de los sobrevivientes. Va a por el sobreviviente con más vida, pero dispara a otro si lo tiene a tiro. Cuando te apunta se ve su láser rojo. Guarda una molotov para quemar a un caído, sacarte de tu escondite o cortarte el paso si avanzas corriendo. |

## Cómo combaten

- Un aviso por radio anuncia su llegada. El asalto ataca de frente y, unos segundos después, los demás atacan al mismo tiempo por los costados.
- Cambian de posición de uno en uno mientras los demás disparan para cubrirlos.
- Si cae uno, el resto decide si retirarse, mantener la posición o cubrir la retirada con una bomba molotov. Después vuelven a esperar a los sobrevivientes junto al refugio.
- Si los sobrevivientes pasan corriendo sin enfrentarlos, piden refuerzos por radio: aparece una horda más adelante y el escuadrón los espera junto al refugio.
- Se alejan cuando aparece un Tank.
- Usan botiquines y analgésicos, roban suministros a los sobrevivientes incapacitados y dejan objetos al morir.

## Difíciles, pero justos

- Su puntería tarda en estabilizarse y empeora si el objetivo corre, si ellos se mueven o si reciben disparos: el fuego de supresión es efectivo.
- Cada bala que falla se escucha pasar cerca, de modo que siempre es posible saber desde dónde disparan.
- Un límite de daño por segundo impide que eliminen a un sobreviviente de forma instantánea.
- Antes de lanzar una bomba molotov, lo advierten en voz alta.
- Resisten como jefes menores, pero un hacha, un bate o una motosierra los derriba en unos diez golpes.

## Cómo enfrentarlos

- Al oír la radio, conviene agruparse cerca de una cobertura: la emboscada llega en segundos.
- Si se oye cargar una escopeta y una voz por radio, el asalto se lanza al ataque. Es un cebo: basta con que uno o dos lo frenen mientras el resto vigila los costados y la espalda, que es por donde llegan los demás.
- Su chaleco solo detiene el daño de frente: hay que dispararle desde un lado o por la espalda.
- El granadero es el que más daño hace: conviene derribarlo pronto. Separarse y seguir en movimiento evita que una granada alcance a todos, y las que lanza en arco se pueden esquivar.
- Contra el francotirador, cortar su línea de visión y avanzar de cobertura en cobertura. Si se ve su láser, está apuntando: cuanto menos tiembla el punto, mejor apunta.
- Bajo fuego intenso fallan más: el fuego de supresión da tiempo para curarse o cambiar de posición.
- Pasar corriendo sin enfrentarlos sale caro: llega una horda y la emboscada del refugio ataca en cuanto llegan los sobrevivientes. Es mejor acabar con ellos donde aparecen.

## Modos y configuración

- Funciona en los modos **cooperativo, realismo y versus**. En versus, ambas rondas tienen las mismas armas y reacciones.
- **Todos los jugadores deben tener el mod instalado** para ver a los soldados.
- En versus, el servidor o la partida local deben permitir los addons.
- La primera partida crea el archivo `left4dead2/ems/fallen_squad/config.txt`, con los ajustes de la tabla siguiente. Los cambios se aplican al iniciar o reiniciar un capítulo, o al momento con `!fs` en el chat (ver más abajo). Al eliminar el archivo se restablecen los valores predeterminados.
- Un `config.txt` de la versión 0.4, con los nombres en español, conserva sus valores: al cargarlo se reescribe con los nombres nuevos.
- Los mensajes del chat se muestran en el idioma del juego de cada jugador: español o inglés.

| Ajuste | Por defecto | Qué controla |
|---|---|---|
| `soldiers` | 4 | Soldados por capítulo. |
| `health_easy` / `health_normal` / `health_advanced` / `health_expert` | 90 / 120 / 150 / 180 | Vida según la dificultad: cada punto equivale a 10 de vida. |
| `health_assault` / `health_rifleman` / `health_grenadier` / `health_sniper` | 200 / 100 / 100 / 100 | Vida de cada función, en % de la anterior. |
| `damage` | 1 | Multiplicador del daño de sus armas y explosivos. |
| `damage_assault` / `damage_rifleman` / `damage_grenadier` / `damage_sniper` | 100 | Daño de cada función, en %. |
| `accuracy` | 1 | Puntería: un valor mayor los hace más certeros. |
| `range` / `sniper_range` | 1400 / 2400 | Distancia máxima de disparo, general y del francotirador. |
| `damage_cap` | 100 | Límite de daño por segundo que recibe cada sobreviviente, en % (0 = sin límite). |
| `assault_armor` | 50 | % del daño recibido de frente que detiene el chaleco del asalto. |
| `explosives` | 1 | 0 = el granadero lleva subametralladora en lugar del lanzagranadas y el francotirador no lleva molotov. |
| `healing` | 1 | 0 = no usan botiquines ni analgésicos. |
| `loot` | 1 | 0 = al morir no sueltan botín: solo devuelven lo que robaron o recogieron del mapa. |
| `backup_if_rushed` | 15 | Infectados que llegan si los sobrevivientes pasan corriendo sin enfrentarlos (0 = ninguno). |
| `loss_retreat` / `loss_stand` / `loss_molotov` | 15 / 50 / 35 | Probabilidad relativa de cada reacción cuando cae un soldado: retirarse, mantener la posición o cubrir la retirada con una molotov. |
| `attack_with_witch` | 0 | 1 = atacan aunque haya una Witch cerca. |
| `specials_in_ambush` | 0 | 1 = aparecen infectados especiales durante la emboscada (en versus aparecen siempre). |
| `debug` | 0 | 1 = mensajes de depuración en la consola. |

Comandos de chat (solo para el anfitrión):

| Comando | Función |
|---|---|
| `!caidos` / `!fallen` | Muestra el estado del escuadrón. |
| `!emboscada` / `!ambush` | Inicia una emboscada. |
| `!caido [rol] [arma]` / `!soldier [role] [weapon]` | Hace aparecer un soldado frente al jugador. Ejemplo: `!caido asalto spas`. |

Ajustes desde el chat, durante la partida:

| Comando | Función |
|---|---|
| `!fs` | Lista los ajustes con su valor, por páginas (`!fs más` pasa a la siguiente; `*` marca los cambiados). Cualquiera puede verlos. |
| `!fs <n\|ajuste>` | Detalle: valor, valor por defecto, rango y cuándo se aplica. Ejemplo: `!fs 6` o `!fs damage`. |
| `!fs <n\|ajuste> <valor>` | Lo cambia y lo guarda en `config.txt` (solo el anfitrión). Ejemplo: `!fs damage 1.5`; `on`/`off` valen para los de 0 y 1. |
| `!fs reset [n\|ajuste]` | Vuelve al valor por defecto: uno o todos (solo el anfitrión). |

La cantidad de soldados, su vida, `explosives` y `healing` se aplican desde el siguiente capítulo; los demás, al momento. Cada cambio se anuncia a todos en el chat.

## Reportar un fallo

Para reportar un fallo, abra un [issue](https://github.com/licaonfee/L4D2-FallenSquad/issues) e indique, en lo posible:

- el mapa o capítulo, el modo y la dificultad;
- qué ocurrió y qué se esperaba que ocurriera;
- qué otros addons estaban activados;
- si aparecieron errores en la consola: inicie el juego con la opción `-condebug` y adjunte las líneas que contienen `[FallenSquad]` en el archivo `left4dead2/console.log`.

## Desarrollo

- [DOCS.md](DOCS.md): cómo está organizado el proyecto, cómo se compila y cómo se publica (en español).
- [docs/pruebas.md](docs/pruebas.md): cómo correr las pruebas en el juego, registrar los resultados de cada versión y sacar los gráficos.
- [CHANGELOG.md](CHANGELOG.md): cambios de cada versión.
- El repositorio no incluye los modelos ni las texturas del soldado, que derivan de los del juego: cada uno los genera desde su copia de Left 4 Dead 2 ([fuente_modelos/README.md](fuente_modelos/README.md)).

## Créditos

Mod creado por **Denken**. El código y la documentación tienen licencia [MIT](LICENSE). Es un mod no oficial: no tiene relación con Valve ni cuenta con su respaldo. Left 4 Dead y Left 4 Dead 2 son marcas comerciales de Valve Corporation.

Todo lo que se ve y se escucha en el mod proviene de Left 4 Dead 2, de Valve:

- **Soldados:** el infectado militar de Left 4 Dead, incluido en Left 4 Dead 2, con el casco y el chaleco del infectado antidisturbios.
- **Texturas del uniforme:** son las texturas del infectado militar del juego con otros colores: el camuflaje pasa a tonos grises y se agregan brazaletes rojos.
- **Animaciones:** las de Bill, el sobreviviente caído.
- **Sonidos, armas y objetos:** los del propio juego.

---

## English

A mod for **Left 4 Dead 2**. In every chapter, a squad of four armed infected soldiers is waiting for the survivors. They don't rush in like the horde: they set up an ambush, flank you, cover each other and each one picks a target according to his role.

The mod is in **beta**: it is still in development and may have bugs. This repository holds its source code and is the place to report bugs and suggest improvements, under [Issues](https://github.com/licaonfee/L4D2-FallenSquad/issues). Install the mod from the Left 4 Dead 2 Steam Workshop (search for "Fallen Squad").

### The squad

| Soldier | Weapons | Role |
|---|---|---|
| Assault | Shotgun | Twice the health of the others and body armor that stops half the damage from the front. Opens the attack by rushing at you in plain sight, as a distraction. Goes after the survivor with the least health to bring them down. |
| Rifleman | M16 or AK47 | Short bursts at mid range, spreading the damage: he prefers whoever no other soldier is attacking. He covers his squadmates: shoot another soldier and he pins you down with fire. |
| Grenadier | Grenade launcher and Magnum | Aims where most of you are bunched up. If someone goes down, he fires next to them so you can't pick them up. If you stay still behind cover, he lobs grenades over it. |
| Sniper | Hunting rifle with laser sight | Looks for rooftops and high ground out of your reach. Goes after the healthiest survivor, but shoots another one if he has a clear shot. When he aims at you, you can see his red laser. He saves a molotov to burn a downed survivor, flush you out of cover or cut you off if you run ahead. |

### How they fight

- A radio call gives them away. The assault rushes in from the front and, a few seconds later, the rest strike together from the sides.
- They move one at a time while the others lay down covering fire.
- Drop one and the rest decide: fall back, hold their ground or cover the retreat with a molotov. Then they wait for you again by the saferoom.
- Run past them and they radio for backup: a horde comes at you from ahead and they wait for you by the saferoom.
- They back off when a Tank shows up.
- They use medkits and pills, steal supplies from downed survivors and drop loot when they die.

### Tough, but fair

- Their aim takes time to settle and gets worse when you run, when they move or when you hit them: suppressing fire works.
- Every bullet that misses whizzes past your ear, so you always know where the fire is coming from.
- A damage-per-second cap means they can't wipe you out in an instant.
- They shout before throwing a molotov.
- They take hits like mini-bosses, but an axe, a bat or a chainsaw brings one down in about ten hits.

### How to beat them

- When you hear the radio, regroup near cover: the ambush is seconds away.
- If you hear a shotgun being racked and a voice over the radio, the assault is charging. He's bait: let one or two of you hold him off while the rest watch the flanks and the back, where the others come from.
- His armor only stops damage from the front: shoot him from the side or from behind.
- Take out the grenadier early, he deals the most damage. Don't bunch up and keep moving: one grenade won't catch you all, and his lobbed shots can be dodged.
- Against the sniper, break his line of sight and move from cover to cover. If you see his laser, he's aiming at you: the less the dot wobbles, the better his aim.
- Pour fire on them and they miss more: suppressing fire buys you time to heal or reposition.
- Rushing past them costs you: a horde lands on you and the saferoom ambush greets you the moment you arrive. Better to finish them where they show up.

### Modes and settings

- Works in **co-op, realism and versus**. In versus, both rounds get the same weapons and reactions.
- **Every player needs the mod installed** to see the soldiers.
- In versus, the server or local game must allow add-ons.
- The first game creates `left4dead2/ems/fallen_squad/config.txt`, with the settings in the table below. Changes apply when a chapter starts or restarts, or straight away with `!fs` in the chat (see below), and deleting the file restores the defaults.
- A `config.txt` from version 0.4, with the Spanish names, keeps its values: it is rewritten with the new names when loaded.
- Chat messages appear in each player's game language: Spanish or English.

| Setting | Default | What it controls |
|---|---|---|
| `soldiers` | 4 | Soldiers per chapter. |
| `health_easy` / `health_normal` / `health_advanced` / `health_expert` | 90 / 120 / 150 / 180 | Health per difficulty: each point is 10 health. |
| `health_assault` / `health_rifleman` / `health_grenadier` / `health_sniper` | 200 / 100 / 100 / 100 | Health of each role, as a % of the above. |
| `damage` | 1 | Damage multiplier for their guns and explosives. |
| `damage_assault` / `damage_rifleman` / `damage_grenadier` / `damage_sniper` | 100 | Damage of each role, in %. |
| `accuracy` | 1 | Aim: higher makes them more accurate. |
| `range` / `sniper_range` | 1400 / 2400 | Maximum firing distance, general and for the sniper. |
| `damage_cap` | 100 | Damage per second each survivor can take, in % (0 = no cap). |
| `assault_armor` | 50 | % of frontal damage the assault's vest stops. |
| `explosives` | 1 | 0 = the grenadier carries an SMG instead of the grenade launcher, and the sniper carries no molotov. |
| `healing` | 1 | 0 = they never use medkits or pills. |
| `loot` | 1 | 0 = they drop no loot when they die: they only give back what they stole or picked up from the map. |
| `backup_if_rushed` | 15 | Infected that come if you run past them without fighting (0 = none). |
| `loss_retreat` / `loss_stand` / `loss_molotov` | 15 / 50 / 35 | Relative odds of each reaction when a soldier goes down: fall back, hold their ground or cover the retreat with a molotov. |
| `attack_with_witch` | 0 | 1 = they attack even with a Witch nearby. |
| `specials_in_ambush` | 0 | 1 = special infected spawn during the ambush (in versus they always do). |
| `debug` | 0 | 1 = debug messages in the console. |

Chat commands (host only):

| Command | What it does |
|---|---|
| `!fallen` / `!caidos` | Squad status. |
| `!ambush` / `!emboscada` | Triggers an ambush. |
| `!soldier [role] [weapon]` / `!caido [rol] [arma]` | Spawns a soldier in front of you. Example: `!soldier assault spas`. |

Settings from the chat, mid-game:

| Command | What it does |
|---|---|
| `!fs` | Lists the settings with their values, page by page (`!fs more` for the next one; `*` marks changed ones). Anyone can view them. |
| `!fs <n\|setting>` | Details: value, default, range and when it applies. Example: `!fs 6` or `!fs damage`. |
| `!fs <n\|setting> <value>` | Changes it and saves it to `config.txt` (host only). Example: `!fs damage 1.5`; `on`/`off` work for 0/1 settings. |
| `!fs reset [n\|setting]` | Back to the default: one or all (host only). |

The number of soldiers, their health, `explosives` and `healing` apply from the next chapter; the rest at once. Every change is announced to everyone in the chat.

### Reporting a bug

Open an [issue](https://github.com/licaonfee/L4D2-FallenSquad/issues) and, if you can, include:

- the map or chapter, game mode and difficulty;
- what happened and what you expected;
- which other add-ons were enabled;
- any console errors: launch the game with the `-condebug` option and attach the lines containing `[FallenSquad]` from `left4dead2/console.log`.

### Development

- [DOCS.md](DOCS.md): how the project is organized, built and published (in Spanish).
- [docs/pruebas.md](docs/pruebas.md): how to run the in-game tests, record each version's results and plot them (in Spanish).
- [CHANGELOG.md](CHANGELOG.md): changes in each version.
- The repository doesn't include the soldier's models and textures, which derive from the game's: everyone generates them from their own copy of Left 4 Dead 2 ([fuente_modelos/README.md](fuente_modelos/README.md)).

### Credits

A mod by **Denken**. The code and documentation are licensed under [MIT](LICENSE). It is unofficial: it is not affiliated with or endorsed by Valve. Left 4 Dead and Left 4 Dead 2 are trademarks of Valve Corporation.

Everything you see and hear in the mod comes from Left 4 Dead 2, by Valve:

- **Soldiers:** the military infected from Left 4 Dead, included in Left 4 Dead 2, with the helmet and vest of the riot infected.
- **Uniform textures:** a recolor of the game's military infected textures: the camouflage is turned to shades of gray, with red armbands added.
- **Animations:** those of Bill, the fallen survivor.
- **Sounds, weapons and items:** the game's own.
