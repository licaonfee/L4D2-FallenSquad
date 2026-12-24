# Fallen Squad (beta)

*[English below](#english)*

Mod para **Left 4 Dead 2**. En cada capítulo, un escuadrón de cuatro soldados infectados y armados espera a los sobrevivientes. No atacan en masa como la horda: preparan una emboscada, flanquean, se cubren entre ellos y atacan al sobreviviente más herido.

El mod está en **beta**: sigue en desarrollo y puede presentar fallos. Este repositorio sirve para reportarlos y proponer mejoras en la sección [Issues](https://github.com/licaonfee/L4D2-FallenSquad/issues). El mod se instala desde el Steam Workshop de Left 4 Dead 2 (buscar "Fallen Squad").

## El escuadrón

| Soldado | Armas | Función |
|---|---|---|
| Asalto | Escopeta | Tiene el doble de vida que los demás y un chaleco antibalas que detiene la mitad del daño recibido de frente. Inicia el ataque corriendo a la vista hacia los sobrevivientes, para distraerlos. |
| Fusilero | Subametralladora, AK47 o M16 | Dispara ráfagas cortas a media distancia. |
| Granadero | Lanzagranadas y Magnum | Castiga a los grupos que se mantienen juntos. Si los sobrevivientes permanecen inmóviles detrás de una cobertura, los obliga a salir con granadas lanzadas en arco. |
| Francotirador | Rifle de precisión | Se ubica en techos y puntos altos, fuera del alcance de los sobrevivientes. |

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

## Modos y configuración

- Funciona en los modos **cooperativo, realismo y versus**. En versus, ambas rondas tienen las mismas armas y reacciones.
- **Todos los jugadores deben tener el mod instalado** para ver a los soldados.
- En versus, el servidor o la partida local deben permitir los addons.
- La primera partida crea el archivo `left4dead2/ems/fallen_squad/config.txt`. En él se pueden ajustar, entre otros valores, la vida y el daño (también por función), el límite de daño, el alcance del francotirador, el chaleco del asalto y los refuerzos. Los cambios se aplican al iniciar o reiniciar un capítulo. Al eliminar el archivo se restablecen los valores predeterminados.
- Los mensajes del chat se muestran en el idioma del juego de cada jugador: español o inglés.

Comandos de chat (solo para el anfitrión):

| Comando | Función |
|---|---|
| `!caidos` / `!fallen` | Muestra el estado del escuadrón. |
| `!emboscada` / `!ambush` | Inicia una emboscada. |
| `!caido [rol] [arma]` / `!soldier [role] [weapon]` | Hace aparecer un soldado frente al jugador. Ejemplo: `!caido asalto spas`. |

## Reportar un fallo

Para reportar un fallo, abra un [issue](https://github.com/licaonfee/L4D2-FallenSquad/issues) e indique, en lo posible:

- el mapa o capítulo, el modo y la dificultad;
- qué ocurrió y qué se esperaba que ocurriera;
- qué otros addons estaban activados;
- si aparecieron errores en la consola: inicie el juego con la opción `-condebug` y adjunte las líneas que contienen `[FallenSquad]` en el archivo `left4dead2/console.log`.

## Créditos

Mod creado por **Denken**. Es un mod no oficial: no tiene relación con Valve ni cuenta con su respaldo. Left 4 Dead y Left 4 Dead 2 son marcas comerciales de Valve Corporation.

Todo lo que se ve y se escucha en el mod proviene de Left 4 Dead 2, de Valve:

- **Soldados:** el infectado militar de Left 4 Dead, incluido en Left 4 Dead 2, con el casco y el chaleco del infectado antidisturbios.
- **Texturas del uniforme:** son las texturas del infectado militar del juego con otros colores: el camuflaje pasa a tonos grises y se agregan brazaletes rojos.
- **Animaciones:** las de Bill, el sobreviviente caído.
- **Sonidos, armas y objetos:** los del propio juego.

---

## English

A mod for **Left 4 Dead 2**. In every chapter, a squad of four armed infected soldiers is waiting for the survivors. They don't rush in like the horde: they set up an ambush, flank you, cover each other and go after the most wounded survivor.

The mod is in **beta**: it is still in development and may have bugs. This repository is the place to report them and to suggest improvements, under [Issues](https://github.com/licaonfee/L4D2-FallenSquad/issues). Install the mod from the Left 4 Dead 2 Steam Workshop (search for "Fallen Squad").

### The squad

| Soldier | Weapons | Role |
|---|---|---|
| Assault | Shotgun | Twice the health of the others and body armor that stops half the damage from the front. Opens the attack by rushing at you in plain sight, as a distraction. |
| Rifleman | SMG, AK47 or M16 | Short bursts at mid range. |
| Grenadier | Grenade launcher and Magnum | Punishes groups that bunch up. If you stay still behind cover, he lobs grenades over it. |
| Sniper | Sniper rifle | Looks for rooftops and high ground out of your reach. |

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

### Modes and settings

- Works in **co-op, realism and versus**. In versus, both rounds get the same weapons and reactions.
- **Every player needs the mod installed** to see the soldiers.
- In versus, the server or local game must allow add-ons.
- The first game creates `left4dead2/ems/fallen_squad/config.txt`. There you can adjust health and damage (per role too), the damage cap, sniper range, the assault's armor, backup and more. Changes apply when a chapter starts or restarts, and deleting the file restores the defaults.
- Chat messages appear in each player's game language: Spanish or English.

Chat commands (host only):

| Command | What it does |
|---|---|
| `!fallen` / `!caidos` | Squad status. |
| `!ambush` / `!emboscada` | Triggers an ambush. |
| `!soldier [role] [weapon]` / `!caido [rol] [arma]` | Spawns a soldier in front of you. Example: `!soldier assault spas`. |

### Reporting a bug

Open an [issue](https://github.com/licaonfee/L4D2-FallenSquad/issues) and, if you can, include:

- the map or chapter, game mode and difficulty;
- what happened and what you expected;
- which other add-ons were enabled;
- any console errors: launch the game with the `-condebug` option and attach the lines containing `[FallenSquad]` from `left4dead2/console.log`.

### Credits

A mod by **Denken**. It is unofficial: it is not affiliated with or endorsed by Valve. Left 4 Dead and Left 4 Dead 2 are trademarks of Valve Corporation.

Everything you see and hear in the mod comes from Left 4 Dead 2, by Valve:

- **Soldiers:** the military infected from Left 4 Dead, included in Left 4 Dead 2, with the helmet and vest of the riot infected.
- **Uniform textures:** a recolor of the game's military infected textures: the camouflage is turned to shades of gray, with red armbands added.
- **Animations:** those of Bill, the fallen survivor.
- **Sounds, weapons and items:** the game's own.
