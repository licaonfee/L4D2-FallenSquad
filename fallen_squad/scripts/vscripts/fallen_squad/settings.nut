// Fallen Squad - ajustes del jugador (ems/fallen_squad/config.txt): valores, rangos, textos y carga.

local FS = ::FallenSquad;

FS.CONFIG_FILE <- "fallen_squad/config.txt";		// left4dead2/ems/fallen_squad/config.txt

// Valores por defecto; el archivo de configuracion los reemplaza.
FS.Cfg <-
{
	soldiers = 4			// caidos por capitulo
	// Aguante segun la dificultad: 100 = un superviviente recibiendo fuego amigo en Normal.
	health_easy = 90
	health_normal = 120
	health_advanced = 150
	health_expert = 180
	damage = 1.0				// multiplicador de dano de armas y bomba
	accuracy = 1.0			// mayor = mas punteria
	range = 1400			// distancia maxima de disparo
	explosives = 1			// 0 = sin explosivos: el granadero lleva subfusil y el francotirador, sin molotov
	healing = 1			// 0 = no usan botiquin ni pastillas
	loot = 1				// 0 = al morir solo sueltan lo que robaron o recogieron del mapa
	attack_with_witch = 0	// 1 = con una Witch cerca atacan y la aprovechan; 0 = se apartan
	specials_in_ambush = 0	// 0 = sin especiales nuevos durante la emboscada; en versus salen siempre
	backup_if_rushed = 15	// si el grupo pasa de largo junto al escuadron, piden refuerzos: estos comunes; 0 = no
	// Que hacen los demas cuando cae uno (pesos, no hace falta que sumen 100):
	loss_retreat = 15		// huyen y esperan junto al refugio
	loss_stand = 50		// se quedan y pelean hasta el final
	loss_molotov = 35		// uno lanza una molotov de cobertura; retroceden y siguen disparando
	// Dano y vida de cada papel, en % (100 = normal). El dano multiplica el de sus armas y
	// explosivos, ademas de "damage"; la vida, la base de cada dificultad (health_easy... health_expert).
	damage_assault = 100
	damage_rifleman = 100
	damage_grenadier = 100
	damage_sniper = 100
	health_assault = 200		// aguanta mas: es la distraccion, el que va de frente
	health_rifleman = 100
	health_grenadier = 100
	health_sniper = 100
	assault_armor = 50	// % del dano que para el chaleco del de asalto cuando le disparan de frente
	sniper_range = 2400
	// Dano maximo por segundo que puede recibir un superviviente entre todos los soldados, en %
	// del valor de cada dificultad (ver DPS_CAP). 0 = sin tope.
	damage_cap = 100
	debug = 0
};
FS.CfgOrder <- ["soldiers", "health_easy", "health_normal", "health_advanced", "health_expert", "damage", "accuracy", "range", "explosives", "healing", "loot", "attack_with_witch", "specials_in_ambush", "backup_if_rushed", "loss_retreat", "loss_stand", "loss_molotov",
	"damage_assault", "damage_rifleman", "damage_grenadier", "damage_sniper", "health_assault", "health_rifleman", "health_grenadier", "health_sniper",
	"assault_armor", "sniper_range", "damage_cap", "debug"];
// Comentarios que se escriben en config.txt sobre cada clave: [espanol, ingles]. Solo ASCII
// (sin tildes), por la codificacion del archivo. CfgHeads va antes de un grupo de claves.
FS.CfgNotes <-
{
	soldiers = ["Soldados por capitulo.", "Soldiers per chapter."]
	damage = ["Multiplicador del dano de sus armas y bombas (1 = normal, 0.5 = la mitad).", "Damage multiplier for their guns and bombs (1 = normal, 0.5 = half)."]
	accuracy = ["Punteria: mas alto = mas certeros (1 = normal).", "Aim: higher = more accurate (1 = normal)."]
	range = ["Distancia maxima de disparo (unidades del juego).", "Maximum firing distance (game units)."]
	explosives = ["1 = el granadero lleva lanzagranadas y el francotirador una molotov; 0 = sin explosivos (el granadero lleva subfusil).", "1 = the grenadier carries a grenade launcher and the sniper a molotov; 0 = no explosives (the grenadier carries an SMG)."]
	healing = ["1 = usan botiquines y pastillas; 0 = no se curan.", "1 = they use medkits and pills; 0 = they never heal."]
	loot = ["1 = al morir sueltan sus armas, sus consumibles y unas pastillas o adrenalina; 0 = solo devuelven lo que robaron o recogieron del mapa.", "1 = when they die they drop their weapons, their supplies and pills or adrenaline; 0 = they only give back what they stole or picked up from the map."]
	attack_with_witch = ["1 = con una Witch cerca atacan y la aprovechan; 0 = se apartan.", "1 = with a Witch nearby they attack and use her; 0 = they keep away."]
	specials_in_ambush = ["0 = no salen infectados especiales nuevos durante la emboscada (en versus salen siempre).", "0 = no new special infected spawn during the ambush (in versus they always do)."]
	backup_if_rushed = ["Si pasais de largo junto al escuadron, piden refuerzos por radio: llegan estos infectados por delante. 0 = no.", "If you run past the squad, they radio for backup: this many infected come at you from ahead. 0 = none."]
	loss_retreat = ["Huyen y esperan junto al refugio.", "They flee and wait by the saferoom."]
	loss_stand = ["Se quedan y pelean hasta el final.", "They stay and fight to the end."]
	loss_molotov = ["Uno lanza una molotov de cobertura y retroceden disparando.", "One throws a covering molotov and they fall back shooting."]
	assault_armor = ["% del dano que para el chaleco del asalto cuando le disparan de frente.", "% of damage the assault's vest stops when shot from the front."]
	health_assault = ["Vida, en %: el asalto lleva mas porque va de frente para distraeros.", "Health, in %: the assault gets more because he comes at you head-on as a distraction."]
	sniper_range = ["Distancia maxima de disparo del francotirador.", "Sniper's maximum firing distance."]
	damage_cap = ["Dano maximo por segundo que puede recibir un superviviente entre todos los soldados, en % del valor de cada dificultad. 0 = sin tope.", "Maximum damage per second a survivor can take from all soldiers combined, as a % of each difficulty's value. 0 = no cap."]
	debug = ["1 = mensajes de depuracion en la consola.", "1 = debug messages in the console."]
};
FS.CfgHeads <-
{
	health_easy = ["Vida segun la dificultad (Facil, Normal, Avanzado, Experto): cada punto son 10 de vida (120 = 1200).", "Health per difficulty (Easy, Normal, Advanced, Expert): each point is 10 health (120 = 1200)."]
	loss_retreat = ["Que hacen los demas cuando cae uno. Son pesos: no hace falta que sumen 100.", "What the others do when one goes down. These are weights: they don't need to add up to 100."]
	damage_assault = ["Dano y vida de cada papel, en % (100 = normal). El dano se multiplica por el ajuste general 'damage'; la vida parte de health_easy... health_expert.", "Damage and health of each role, in % (100 = normal). Damage is multiplied by the general 'damage' setting; health is based on health_easy... health_expert."]
};
// Valores admitidos de cada clave: [minimo, maximo].
FS.CfgRange <-
{
	soldiers = [0, 12], health_easy = [1, 10000], health_normal = [1, 10000], health_advanced = [1, 10000], health_expert = [1, 10000]
	damage = [0, 10], accuracy = [0.05, 10], range = [100, 10000], explosives = [0, 1], healing = [0, 1], loot = [0, 1], attack_with_witch = [0, 1]
	specials_in_ambush = [0, 1], backup_if_rushed = [0, 40], loss_retreat = [0, 1000], loss_stand = [0, 1000], loss_molotov = [0, 1000], assault_armor = [0, 100]
	damage_assault = [0, 1000], damage_rifleman = [0, 1000], damage_grenadier = [0, 1000], damage_sniper = [0, 1000]
	health_assault = [10, 1000], health_rifleman = [10, 1000], health_grenadier = [10, 1000], health_sniper = [10, 1000]
	sniper_range = [100, 10000], damage_cap = [0, 1000], debug = [0, 1]
};

// Nombres de las claves hasta la version 0.4: un config.txt antiguo conserva sus valores.
FS.OldNames <- { cantidad = "soldiers", aguante_facil = "health_easy", aguante_normal = "health_normal", aguante_avanzado = "health_advanced",
	aguante_experto = "health_expert", dano = "damage", precision = "accuracy", alcance = "range", arrojadizos = "explosives", curacion = "healing",
	baja_retirada = "loss_retreat", baja_resistir = "loss_stand", baja_molotov = "loss_molotov", dano_asalto = "damage_assault",
	dano_fusilero = "damage_rifleman", dano_granadero = "damage_grenadier", dano_francotirador = "damage_sniper", vida_asalto = "health_assault",
	vida_fusilero = "health_rifleman", vida_granadero = "health_grenadier", vida_francotirador = "health_sniper", armadura_asalto = "assault_armor",
	alcance_francotirador = "sniper_range", tope_dano = "damage_cap" };
// Defaults de versiones anteriores (ver LoadConfig).
FS.OldDefaults <- { health_easy = [60, 150], health_normal = [80, 250], health_advanced = [100, 320], health_expert = [120, 400],
	loss_retreat = [40], loss_stand = [30], loss_molotov = [30], health_assault = [150] };
FS.Defaults <- {};

FS.LoadConfig <- function()
{
	if (Defaults.len() == 0)
		foreach (key, value in Cfg)
			Defaults[key] <- value;
	local text = FileToString(CONFIG_FILE), found = {}, renamed = false;
	foreach (line in split(text == null ? "" : text, "\r\n"))
	{
		// Un comentario detras del valor tambien vale (soldiers = 4 // ...).
		local cut = line.find("//");
		if (cut != null)
			line = line.slice(0, cut);
		local parts = split(line, "=");
		if (parts.len() != 2)
			continue;
		local key = strip(parts[0]).tolower();
		if (key in OldNames)
		{
			// Si el archivo trae los dos nombres, manda el nuevo.
			renamed = true;
			key = OldNames[key];
			if (key in found)
				continue;
		}
		if (!(key in Cfg))
			continue;
		try { Cfg[key] = strip(parts[1]).tofloat(); found[key] <- true; }
		catch (e) { Log("valor no valido en config: " + line); }
	}
	// Fuera de rango se recorta: con health_assault = 0, por ejemplo, aparecerian muertos.
	foreach (key, range in CfgRange)
	{
		local v = Clamp(Cfg[key], range[0], range[1]);
		if (v != Cfg[key])
		{
			Log("config: " + key + " = " + Cfg[key] + " fuera de rango, se usa " + v);
			Cfg[key] = v;
		}
	}
	// Valores por defecto que cambiaron: si el archivo aun tiene el antiguo, pasa al nuevo.
	// Lo que el jugador edito a mano se respeta.
	local changed = false;
	foreach (key, values in OldDefaults)
		if (key in found && values.find(Cfg[key].tointeger()) != null && Cfg[key] != Defaults[key])
		{
			Cfg[key] = Defaults[key];
			changed = true;
		}
	// Archivo nuevo, de una version anterior o sin comentarios: se completa sin perder lo editado.
	if (found.len() == CfgOrder.len() && !changed && !renamed && text.find("// EN:") != null)
		return;
	SaveConfig();
};

// Escribe Cfg en config.txt, con los comentarios de cada clave (tambien desde el menu !fs).
FS.SaveConfig <- function()
{
	local out = "// Fallen Squad\n"
		+ "// ES: Cambia un valor y empieza o reinicia un capitulo para aplicarlo, o usa !fs en el chat. Borra este archivo para volver a los valores por defecto.\n"
		+ "// EN: Change a value, then start or restart a chapter to apply it, or use !fs in the chat. Delete this file to restore the defaults.\n";
	// Una linea en blanco antes de cada comentario; las claves sin el suyo van seguidas.
	foreach (key in CfgOrder)
	{
		if (key in CfgHeads)
			out += "\n// ES: " + CfgHeads[key][0] + "\n// EN: " + CfgHeads[key][1] + "\n";
		if (key in CfgNotes)
			out += "\n// ES: " + CfgNotes[key][0] + "\n// EN: " + CfgNotes[key][1] + "\n";
		out += key + " = " + Cfg[key] + "\n";
	}
	StringToFile(CONFIG_FILE, out);
};

FS.MaxLife <- function()
{
	local hp = Cfg.health_normal;
	switch (Convars.GetStr("z_difficulty").tolower())
	{
		case "easy": hp = Cfg.health_easy; break;
		case "hard": hp = Cfg.health_advanced; break;
		case "impossible": hp = Cfg.health_expert; break;
	}
	// El fuego amigo en Normal quita el 10% del dano del arma: 100 puntos valen 1000.
	return hp < 1 ? 10 : (hp * 10).tointeger();
};
