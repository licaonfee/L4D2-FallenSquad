// Fallen Squad - comandos de chat y textos en espanol e ingles (!caidos, !emboscada, !caido; !fs en menu.nut).

local FS = ::FallenSquad;

// Crea un caido delante del jugador, sin contar para el cupo del capitulo.
FS.SpawnInFront <- function(player, guns, load)
{
	local f = player.GetForwardVector();
	f.z = 0;
	f.Norm();
	local from = player.GetOrigin() + Vector(0, 0, 40);
	local t = { start = from, end = from + f * 450, mask = MASK_SOLID, ignore = player };
	TraceLine(t);
	local pos = t.hit ? t.pos - f * 40 : t.end;
	local g = { start = pos, end = pos - Vector(0, 0, 500), mask = MASK_SOLID, ignore = player };
	TraceLine(g);
	Spawn(g.hit ? g.pos + Vector(0, 0, 4) : pos, NewMember(-1, guns, load));
};

// Adelanta la primera emboscada; si ya paso, prepara otra escuadra. Devuelve cuantos vienen.
FS.ForceAmbush <- function()
{
	if (First.len() == 0)
		for (local i = 0; i < Cfg.soldiers.tointeger(); i++)
			First.append(NewMember(i, RandomWeapons(RoleOf(i)), Loadouts[i % Loadouts.len()]));
	local n = First.len();
	Ambush(First, false);
	return n;
};

// Idioma: los textos del chat salen en el idioma del juego de cada jugador (cl_language).
// Español con spanish y latam; inglés con cualquier otro.
FS.Spanish <- function(player)
{
	if (player == null || !player.IsValid())
		return false;
	local lang = "";
	try { lang = Convars.GetClientConvarValue("cl_language", player.GetEntityIndex()); } catch (e) {}
	return lang == "spanish" || lang == "latam";
};

FS.Tr <- function(player, es, en) { return Spanish(player) ? es : en; };

// Nombres en ingles para el chat y para las claves de config.txt (damage_<papel>, health_<papel>). Las claves internas siguen en espanol.
FS.RoleEn <- { granadero = "grenadier", francotirador = "sniper", asalto = "assault", fusilero = "rifleman" };
FS.WeaponEn <- { lanzagranadas = "launcher", escopeta = "shotgun", autoescopeta = "autoshotgun", caza = "hunting", militar = "military", hacha = "axe", motosierra = "chainsaw" };

FS.RoleName <- function(player, role) { return Spanish(player) || !(role in RoleEn) ? role : RoleEn[role]; };
FS.WeaponName <- function(player, w) { return Spanish(player) || !(w in WeaponEn) ? w : WeaponEn[w]; };

// Alias en inglés que aceptan los comandos de chat: nombre en inglés -> clave interna.
FS.FromEnglish <- function(table, word)
{
	foreach (key, en in table)
		if (en == word) return key;
	return word;
};

// Mensaje en el chat de un jugador; Say ademas lo deja en la consola.
FS.Tell <- function(player, text)
{
	ClientPrint(player, 3, "\x04" + Tr(player, "[caidos] ", "[fallen] ") + "\x01" + text);
};

FS.Say <- function(player, text)
{
	Tell(player, text);
	Log(text);
};

// Mensaje para todos los jugadores humanos, cada uno en su idioma.
FS.SayAll <- function(es, en)
{
	local p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (p.IsValid() && !IsPlayerABot(p))
			ClientPrint(p, 3, "\x04" + (Spanish(p) ? es : en));
};

// Estado de la escuadra en el chat de quien lo pide (y en la consola).
FS.Info <- function(player)
{
	local waiting = Queue.len();
	Say(player, Tr(player,
		"vivos " + Units.len() + " | 1a emboscada: " + (First.len() > 0 ? First.len() + " al " + FirstFlow.tointeger() + "% del mapa" : "ya salio")
			+ " | por aparecer " + waiting + " | en el refugio " + Final.len(),
		"alive " + Units.len() + " | 1st ambush: " + (First.len() > 0 ? First.len() + " at " + FirstFlow.tointeger() + "% of the map" : "already out")
			+ " | still to come " + waiting + " | at the saferoom " + Final.len()));
	local survivors = Survivors();
	foreach (u in Units)
	{
		if (!IsAlive(u.ent))
			continue;
		local near = survivors.len() > 0 ? NearestDist(u.ent.GetOrigin(), survivors).tointeger() : 0;
		Say(player, "#" + u.id + " " + RoleName(player, u.role) + " (" + WeaponName(player, u.primary.w.name) + Carried(u) + ") "
			+ Tr(player, "vida ", "health ") + (u.ent.GetHealth() * 100 / u.life) + "% | " + u.state + Tr(player, " a ", " at ") + near
			+ (u.visible ? Tr(player, " | os ve", " | sees you") : ""));
	}
	foreach (list in [First, Final])
		foreach (m in list)
			Say(player, Tr(player, "espera: ", "waiting: ") + RoleName(player, m.role) + " (" + WeaponName(player, m.primary.w.name) + Carried(m) + ") "
				+ Tr(player, "vida ", "health ") + (m.health * 100 / m.life) + "%");
};

// " + pipe x2" para el estado del chat; "" si no lleva arrojadizos.
FS.Carried <- function(u)
{
	if (u.throwable == null)
		return "";
	return " + " + u.throwable + (u.extra > 0 ? " x" + (u.extra + 1) : "");
};
