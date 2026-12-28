// Fallen Squad - soldados infectados armados.
// Cada soldado es un infectado comun oculto, vestido de militar. Este archivo crea la tabla
// ::FallenSquad y carga sus modulos (fallen_squad/<nombre>.nut); cada uno anade a la tabla sus
// constantes y funciones (FS.Nombre <- ...). Las funciones se llaman entre si por la tabla, asi
// que el orden solo importa para events (registra los eventos) y para Start, que va al final.
//   core        modelos, estado comun, arranque, repaso de la escuadra y utilidades
//   settings    ajustes del jugador (ems/fallen_squad/config.txt)
//   loadout     papeles, armas, arrojadizos, botiquines, sonidos y radio
//   spawn       aparicion de un soldado
//   animation   movimiento, giro, piernas, trepadas y armas en la mano
//   laser       mira laser del francotirador
//   death       muerte, caida y cadaveres
//   targeting   objetivo de cada papel y punteria
//   ai          repaso de cada soldado (UpdateUnit)
//   attack      disparos y golpes
//   damage      dano recibido y hecho
//   doors       puertas que cortan el paso
//   healing     curacion
//   loot        armas que recogen del suelo
//   throwables  molotov, bomba, bilis y granadas
//   chat        comandos de chat y textos en dos idiomas
//   menu        menu de ajustes en el chat (!fs)
//   squad       tacticas de la escuadra: emboscadas, retirada y refuerzos
//   rush        el grupo pasa de largo: refuerzos en el refugio y horda
//   terrain     sitios donde aparecer, esconderse y disparar
//   states      estados de cada soldado y distancias de cada papel
//   rob         robo de botiquines y armas
//   events      eventos del juego

::FallenSquad <- {};
foreach (name in ["core", "settings", "loadout", "spawn", "animation", "laser", "death", "targeting", "ai",
	"attack", "damage", "doors", "healing", "loot", "throwables", "chat", "menu", "squad", "rush", "terrain",
	"states", "rob", "events"])
	IncludeScript("fallen_squad/" + name, getroottable());
::FallenSquad.Start();
