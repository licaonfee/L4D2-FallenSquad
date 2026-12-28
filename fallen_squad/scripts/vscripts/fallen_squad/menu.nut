// Fallen Squad - menu de ajustes en el chat (!fs): ver y cambiar config.txt durante la partida.
//   !fs                      primera pagina de ajustes; !fs mas (more, +) pasa a la siguiente
//   !fs <n|clave>            detalle de un ajuste: valor, por defecto, rango y cuando se aplica
//   !fs <n|clave> <valor>    lo cambia y lo guarda en config.txt (tambien <clave>=<valor>)
//   !fs reset [n|clave]      vuelve a los valores por defecto (todos o uno)
// Cualquiera puede ver los ajustes; solo el anfitrion los cambia.

local FS = ::FallenSquad;

FS.MENU_LINES <- 6;		// ajustes por pagina: que la pagina entera quepa en el chat
FS.MenuPage <- {};		// indice del jugador -> ultima pagina que vio

// Nombre corto de cada ajuste en el chat: [espanol, ingles].
FS.CfgLabels <-
{
	soldiers = ["Soldados por capítulo", "Soldiers per chapter"]
	health_easy = ["Vida en Fácil (x10)", "Health on Easy (x10)"]
	health_normal = ["Vida en Normal (x10)", "Health on Normal (x10)"]
	health_advanced = ["Vida en Avanzado (x10)", "Health on Advanced (x10)"]
	health_expert = ["Vida en Experto (x10)", "Health on Expert (x10)"]
	damage = ["Multiplicador de daño", "Damage multiplier"]
	accuracy = ["Puntería (más alto = más certeros)", "Aim (higher = more accurate)"]
	range = ["Distancia máxima de disparo", "Maximum firing distance"]
	explosives = ["Lanzagranadas y molotov (0 = no)", "Grenade launcher and molotov (0 = no)"]
	healing = ["Se curan (0 = no)", "They heal (0 = no)"]
	loot = ["Botín al morir (0 = solo lo que cogieron)", "Loot on death (0 = only what they took)"]
	attack_with_witch = ["Atacan con una Witch cerca", "Attack with a Witch nearby"]
	specials_in_ambush = ["Especiales durante la emboscada", "Specials during the ambush"]
	backup_if_rushed = ["Refuerzos si pasáis de largo (0 = no)", "Backup if you run past (0 = none)"]
	loss_retreat = ["Peso al caer uno: huir", "Weight when one falls: flee"]
	loss_stand = ["Peso al caer uno: resistir", "Weight when one falls: stand"]
	loss_molotov = ["Peso al caer uno: molotov y retroceder", "Weight when one falls: molotov, fall back"]
	damage_assault = ["Daño del asalto (%)", "Assault damage (%)"]
	damage_rifleman = ["Daño del fusilero (%)", "Rifleman damage (%)"]
	damage_grenadier = ["Daño del granadero (%)", "Grenadier damage (%)"]
	damage_sniper = ["Daño del francotirador (%)", "Sniper damage (%)"]
	health_assault = ["Vida del asalto (%)", "Assault health (%)"]
	health_rifleman = ["Vida del fusilero (%)", "Rifleman health (%)"]
	health_grenadier = ["Vida del granadero (%)", "Grenadier health (%)"]
	health_sniper = ["Vida del francotirador (%)", "Sniper health (%)"]
	assault_armor = ["Chaleco del asalto (% que para)", "Assault vest (% it stops)"]
	sniper_range = ["Alcance del francotirador", "Sniper range"]
	damage_cap = ["Tope de daño por segundo (%, 0 = sin tope)", "Damage per second cap (%, 0 = none)"]
	debug = ["Mensajes de depuración en la consola", "Debug messages in the console"]
};

FS.CfgLabel <- function(player, key)
{
	if (!(key in CfgLabels))
		return "";
	return CfgLabels[key][Spanish(player) ? 0 : 1];
};

// Los que se leen al crear el escuadron cambian a partir del siguiente capitulo; el resto, al momento.
FS.CfgNextChapter <- function(key)
{
	return key == "soldiers" || key == "explosives" || key == "healing" || key.find("health_") == 0;
};

// "3", "damage" o un nombre antiguo -> clave de Cfg; null si no es ninguna.
FS.MenuKey <- function(word)
{
	local digits = word.len() > 0;
	foreach (c in word)
		if (c < '0' || c > '9') digits = false;
	if (digits)
	{
		local n = word.tointeger();
		return n >= 1 && n <= CfgOrder.len() ? CfgOrder[n - 1] : null;
	}
	if (word in OldNames)
		word = OldNames[word];
	return word in Cfg ? word : null;
};

// Numero escrito en el chat (admite coma decimal, on/off y si/no); null si no es un numero.
FS.MenuValue <- function(text)
{
	if (["on", "si", "sí", "yes", "true"].find(text) != null) return 1.0;
	if (["off", "no", "false"].find(text) != null) return 0.0;
	local parts = split(text, ",");
	if (parts.len() == 2)
		text = parts[0] + "." + parts[1];
	try { return text.tofloat(); }
	catch (e) { return null; }
};

FS.MenuPageShow <- function(player, page)
{
	local total = (CfgOrder.len() + MENU_LINES - 1) / MENU_LINES;
	page = page % total;
	MenuPage[player.GetEntityIndex()] <- page;
	Tell(player, Tr(player, "ajustes, página ", "settings, page ") + (page + 1) + "/" + total + Tr(player, " (* = cambiado)", " (* = changed)"));
	local last = (page + 1) * MENU_LINES;
	for (local i = page * MENU_LINES; i < last && i < CfgOrder.len(); i++)
	{
		local key = CfgOrder[i];
		Tell(player, (i + 1) + ". " + key + " = " + Cfg[key] + (Cfg[key] != Defaults[key] ? "*" : "") + "  \x05" + CfgLabel(player, key));
	}
	Tell(player, Tr(player, "!fs más: siguiente | !fs <n>: detalle | !fs <n> <valor>: cambiar",
		"!fs more: next | !fs <n>: details | !fs <n> <value>: change"));
};

FS.MenuDetail <- function(player, key)
{
	local r = CfgRange[key];
	Tell(player, (CfgOrder.find(key) + 1) + ". " + key + " = " + Cfg[key] + "  \x05" + CfgLabel(player, key));
	Tell(player, Tr(player, "por defecto ", "default ") + Defaults[key] + Tr(player, ", de ", ", from ") + r[0] + Tr(player, " a ", " to ") + r[1]
		+ (CfgNextChapter(key) ? Tr(player, "; se aplica desde el próximo capítulo", "; applies from the next chapter")
			: Tr(player, "; se aplica al momento", "; applies at once")));
};

// Cambia un ajuste, lo guarda en config.txt y lo anuncia a todos.
FS.MenuSet <- function(player, key, value)
{
	local r = CfgRange[key];
	local v = Clamp(value, r[0], r[1]);
	if (typeof Defaults[key] == "integer")
		v = floor(v + 0.5);
	v = v.tofloat();
	if (v != value)
		Tell(player, Tr(player, "fuera de rango o con decimales: se usa ", "out of range or not a whole number: using ") + v);
	local old = Cfg[key];
	Cfg[key] = v;
	SaveConfig();
	Log("config desde el chat: " + key + " = " + v);
	SayAll("[caidos] " + key + ": " + old + " -> " + v + (CfgNextChapter(key) ? " (desde el próximo capítulo)" : ""),
		"[fallen] " + key + ": " + old + " -> " + v + (CfgNextChapter(key) ? " (from the next chapter)" : ""));
};

FS.MenuReset <- function(player, key)
{
	local keys = key != null ? [key] : CfgOrder;
	foreach (k in keys)
		Cfg[k] = Defaults[k].tofloat();
	SaveConfig();
	Log("config desde el chat: " + (key != null ? key : "todo") + " por defecto");
	if (key != null)
		SayAll("[caidos] " + key + " vuelve a su valor por defecto: " + Cfg[key], "[fallen] " + key + " back to its default: " + Cfg[key]);
	else
		SayAll("[caidos] todos los ajustes vuelven a sus valores por defecto", "[fallen] all settings back to their defaults");
};

// words: el mensaje en minusculas y partido por espacios, con words[0] == "!fs".
FS.MenuCommand <- function(player, words, host)
{
	// <clave>=<valor> en una sola palabra
	if (words.len() == 2 && words[1].find("=") != null)
	{
		local parts = split(words[1], "=");
		words = parts.len() == 2 ? ["!fs", parts[0], parts[1]] : words;
	}
	if (words.len() == 1)
		return MenuPageShow(player, 0);
	local w = words[1];
	if (w == "más" || w == "mas" || w == "more" || w == "next" || w == "+")
	{
		local i = player.GetEntityIndex();
		return MenuPageShow(player, i in MenuPage ? MenuPage[i] + 1 : 0);
	}
	if (w == "?" || w == "ayuda" || w == "help")
	{
		Tell(player, Tr(player, "!fs: ajustes | !fs más: siguiente página | !fs <n>: detalle", "!fs: settings | !fs more: next page | !fs <n>: details"));
		return Tell(player, Tr(player, "!fs <n> <valor>: cambiar | !fs reset [n]: valores por defecto (solo el anfitrión cambia)",
			"!fs <n> <value>: change | !fs reset [n]: defaults (only the host can change)"));
	}
	local reset = w == "reset";
	local key = MenuKey(reset ? (words.len() > 2 ? words[2] : "") : w);
	if (key == null && !(reset && words.len() == 2))
		return Tell(player, Tr(player, "no hay ningún ajuste \"", "there is no setting \"") + (reset ? words[2] : w) + Tr(player, "\" (!fs para verlos)", "\" (!fs to list them)"));
	if (!reset && words.len() == 2)
		return MenuDetail(player, key);
	if (!host)
		return Tell(player, Tr(player, "solo el anfitrión puede cambiar los ajustes", "only the host can change settings"));
	if (reset)
		return MenuReset(player, key);
	local value = MenuValue(words[2]);
	if (value == null)
		return Tell(player, Tr(player, "\"" + words[2] + "\" no es un número", "\"" + words[2] + "\" is not a number"));
	MenuSet(player, key, value);
};
