// Fallen Squad - nucleo: modelos, mascaras, estado comun, arranque, repaso de la escuadra y utilidades.

local FS = ::FallenSquad;

// Cuerpo oculto que recibe las balas: el mismo soldado (huesos, hitboxes, secuencias) con
// materiales que no se dibujan. Con solo el desvanecido por distancia, en cuerpo a cuerpo
// se veia un segundo soldado dando punetazos. Al mostrar su muerte (Reveal) pasa a SOLDIER.
// No vale una skin invisible de SOLDIER: los trozos que arranca el cuerpo a cuerpo se dibujan
// con los materiales normales (ver adrs/0001-modelo-oculto-separado.md).
FS.MODEL <- "models/fallen_squad/fs_soldier_oculto.mdl";
FS.GENDER_FALLEN <- 14;
FS.SKELETON <- "models/fallen_squad/fs_skeleton.mdl";
// Militar de L4D1 con casco y chaleco antidisturbios, uniforme gris y brazaletes rojos
// (fuente_modelos\generar_soldado.py): no se confunde con los comunes.
FS.SOLDIER <- "models/fallen_squad/fs_soldier.mdl";
FS.LIGHT <- "sprites/glow01.vmt";								// luz de la bomba y punto de la mira laser
FS.LASER_BEAM <- "effects/laser1.vmt";							// rayo de la mira laser (el material del juego)

FS.MASK_SHOT <- 1174421507;
FS.MASK_SOLID <- 33570827;
FS.MASK_WALLS <- 16395;		// solo geometria del mapa
FS.DMG_BULLET <- 2;
FS.DMG_BLAST <- 64;
FS.DMG_SLASH <- 4;
FS.DMG_CLUB <- 128;
FS.Units <- [];
FS.Projectiles <- [];
FS.Counter <- 0;
FS.Active <- false;
FS.NextSpawnTry <- 0.0;

FS.Log <- function(msg) { printl("[FallenSquad] " + msg); };
FS.Debug <- function(msg) { if (Cfg.debug) Log(msg); };

FS.Start <- function()
{
	LoadConfig();
	Units.clear();
	Projectiles.clear();
	Corpses.clear();
	Heat.clear();

	local mode = Director.GetGameModeBase();
	Active = (mode == "coop" || mode == "versus" || mode == "realism");
	Log("modo " + mode + (Active ? ": activo" : ": inactivo"));
	HoldSpecials(false);		// pudo quedar puesto al salir del mapa en plena emboscada

	foreach (m in [MODEL, SKELETON, SOLDIER, LIGHT, LASER_BEAM]) PrecacheModel(m);
	foreach (pool in Radio) foreach (s in pool) PrecacheSound(s);
	foreach (s in ArmorSounds) PrecacheSound(s);
	BuildModelTables();
	foreach (w in Weapons) { PrecacheModel(w.model); if (w.sound != null) PrecacheSound(w.sound); }
	foreach (w in MeleeByModel) PrecacheModel(w.model);
	foreach (m in Throwables) PrecacheModel(m);
	PrecacheModel(GRENADE_MODEL);
	foreach (h in Heals) PrecacheModel(h.model);
	foreach (s in Sounds) PrecacheSound(s);
	foreach (s in NearMiss) PrecacheSound(s);

	local n = Cfg.soldiers.tointeger();
	RollWeapons(mode, n);
	SetupSquad(Active ? n : 0);

	MakeThinker("fallen_squad_ai", "UpdateUnits", 0.1);
	MakeThinker("fallen_squad_proj", "UpdateProjectiles", 0.03);
};

FS.BuildModelTables <- function()
{
	PrimaryByModel.clear();
	MeleeByModel.clear();
	foreach (name, w in Weapons)
	{
		w.name <- name;
		w.melee <- "melee" in w && w.melee;
		w.launcher <- "launcher" in w && w.launcher;
		if (w.tier == 2)
			PrimaryByModel[w.model] <- w;
	}
	foreach (m in MeleeModels)
	{
		local w = clone Weapons.hacha;
		w.name = m;
		w.script = m;
		w.model = "models/weapons/melee/w_" + m + ".mdl";
		MeleeByModel[w.model] <- w;
	}
	MeleeByModel[Weapons.hacha.model] <- Weapons.hacha;
	MeleeByModel[Weapons.motosierra.model] <- Weapons.motosierra;
};

// En versus se guarda el sorteo para que ambos equipos tengan los mismos rivales. La segunda
// ronda vuelve a cargar los scripts: el sorteo se guarda fuera de la maquina virtual
// (SaveTable), con el mapa, y solo se reutiliza en la segunda mitad del mismo mapa.
FS.VERSUS_KEY <- "fallen_squad_versus";

FS.MapName <- function()
{
	try { return GetMapName().tolower(); } catch (e) {}
	return Convars.GetStr("host_map").tolower();
};

// true/false segun la mitad de la ronda de versus; null si el juego no lo dice.
FS.SecondHalf <- function()
{
	local rules = Entities.FindByClassname(null, "terror_gamerules");
	if (rules == null || !NetProps.HasProp(rules, "m_bInSecondHalfOfRound"))
		return null;
	return NetProps.GetPropInt(rules, "m_bInSecondHalfOfRound") != 0;
};

// RestoreTable borra lo guardado: se vuelve a guardar en cada carga (SaveVersus). Si no
// existiera, queda la copia de la tabla raiz. Las claves vuelven con las mayusculas que el
// motor tenga registradas para ese nombre ("map" vuelve como "Map", "n" como "N"): se pasan
// a minusculas.
FS.LoadVersus <- function()
{
	local raw = {};
	try { RestoreTable(VERSUS_KEY, raw); }
	catch (e) { if ("FallenSquadVersus" in getroottable()) raw = ::FallenSquadVersus; }
	local s = {};
	foreach (k, v in raw) s[k.tolower()] <- v;
	return s;
};

FS.SaveVersus <- function(s)
{
	::FallenSquadVersus <- s;
	try { SaveTable(VERSUS_KEY, s); } catch (e) {}
};

FS.MakeThinker <- function(name, method, interval)
{
	local old = null;
	while (old = Entities.FindByName(old, name))
		old.Kill();
	local ent = SpawnEntityFromTable("info_target", { targetname = name });
	if (!ent)
	{
		Log("ERROR: no se pudo crear " + name);
		return;
	}
	ent.ValidateScriptScope();
	local scope = ent.GetScriptScope();
	scope.method <- method;
	scope.interval <- interval;
	scope.FSThink <- function()
	{
		// Un error puntual no debe detener el mod.
		try { ::FallenSquad[method](); }
		catch (e) { ::FallenSquad.Log("ERROR en " + method + ": " + e); }
		return interval;
	};
	AddThinkToEnt(ent, "FSThink");
};

// Los del equipo de los jugadores (2): en The Passing, los supervivientes del primer juego son
// personajes del mapa (equipo 4) y no cuentan.
FS.Survivors <- function()
{
	local list = [];
	local p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (OnSurvivorTeam(p) && !p.IsDead() && !p.IsDying())
			list.append(p);
	return list;
};

FS.OnSurvivorTeam <- function(p) { return p.IsSurvivor() && NetProps.GetPropInt(p, "m_iTeamNum") == 2; };

FS.Eye <- function(ent) { return ent.GetOrigin() + Vector(0, 0, 60); };

FS.Chest <- function(player)
{
	return player.GetOrigin() + Vector(0, 0, player.IsIncapacitated() ? 14 : 44);
};

FS.CanSee <- function(from, ignore, player)
{
	local t = { start = from, end = Chest(player), mask = MASK_SHOT, ignore = ignore };
	TraceLine(t);
	return !t.hit || ("enthit" in t && t.enthit == player);
};

// Para areas de efecto: los cuerpos no protegen, las paredes si.
FS.WallBetween <- function(from, player)
{
	local t = { start = from, end = Chest(player), mask = MASK_WALLS };
	TraceLine(t);
	return t.hit;
};

// Dano real que hacen segun la dificultad (Normal = 1).
FS.Difficulty <- function()
{
	switch (Convars.GetStr("z_difficulty").tolower())
	{
		case "easy": return 0.5;
		case "hard": return 1.5;
		case "impossible": return 2.5;
	}
	return 1.0;
};

FS.IsAlive <- function(ent)
{
	return ent != null && ent.IsValid() && ent.GetHealth() > 0 && NetProps.GetPropInt(ent, "m_lifeState") == 0;
};

FS.Remove <- function(ent) { if (ent != null && ent.IsValid()) ent.Kill(); };

FS.PlaySound <- function(name, ent) { EmitAmbientSoundOn(name, 1.0, 90, 100, ent); };

FS.WallAt <- function(a, b)
{
	local t = { start = a + Vector(0, 0, 30), end = b + Vector(0, 0, 30), mask = MASK_WALLS };
	TraceLine(t);
	return t.hit;
};

FS.FinaleAt <- -99.0;		// cuando empezo el final del mapa (finale_start)
FS.FINALE_CLEAR <- 3.0;		// segundos tras empezar el final en que el juego borra a los comunes

FS.Clamp <- function(x, lo, hi) { return x < lo ? lo : x > hi ? hi : x; };

FS.UpdateUnits <- function()
{
	UpdateCorpses();
	local survivors = Survivors();
	Searches = 0;		// presupuesto de busquedas caras de este repaso (ver MaySearch)
	UpdateSquad(survivors);
	UpdateStill(survivors);
	local dead = [];
	for (local i = Units.len() - 1; i >= 0; i--)
	{
		local u = Units[i];
		if (!IsAlive(u.ent) && !SurviveFire(u))
		{
			Units.remove(i);
			// Si desaparecio sin morir lo quito el motor (suele ser por quedarse muy atras): antes
			// de atacar vuelve a la cola para aparecer de nuevo; ya atacando deja la emboscada. Al
			// empezar un final el juego borra los infectados comunes (y con ellos a los soldados):
			// esos vuelven a la cola y siguen con la emboscada.
			if (!u.died && !u.ent.IsValid() && u.lastHealth > 0)
			{
				local finale = Time() - FinaleAt < FINALE_CLEAR;
				Store(u, u.state == "retreat" && !finale ? u.exit : finale || Time() < StrikeTime(u) ? "queue" : WithdrawTo(u));
				Log("soldado #" + u.id + " retirado por el juego" + (finale ? " al empezar el final: vuelve a aparecer" : ""));
				if (u.state != "retreat" && Time() >= StrikeTime(u))
					RanPast(u);		// el grupo lo dejo tan atras que el juego lo quito
			}
			else
			{
				u.died = true;
				dead.append(u);
				Log("soldado #" + u.id + " eliminado");
			}
			Cleanup(u);
			continue;
		}
		local hp = u.ent.GetHealth();
		if (hp < u.lastHealth)
		{
			u.pain = Pain(u) + u.lastHealth - hp;
			u.painT = Time();
			u.hurtAt = Time();
			Flinch(u);
		}
		u.lastHealth = hp;
		PutOutFlames(u);
		u.lastPos = u.ent.GetOrigin();
		if (survivors.len() > 0)
			UpdateUnit(u, survivors);
		if (u.leave != null)
		{
			Units.remove(i);
			Store(u, u.leave);
			Log("soldado #" + u.id + (u.leave == "final" ? " se retira al refugio con " : u.leave == "first" ? " se aparta con "
				: u.leave == "gone" ? " deja la emboscada del refugio con " : " se recoloca con ") + hp + " de vida");
			Cleanup(u);
			Remove(u.ent);
		}
	}
	foreach (u in dead)
		OnDeath(u);
	ProtectUnits(survivors);
	HoldSpecials(InAmbush());
	Chatter();
};

FS.IsUnit <- function(ent)
{
	foreach (u in Units)
		if (u.ent == ent) return true;
	return false;
};

FS.MASK_OPAQUE <- 16577;		// lo que tapa la vista; el cristal no cuenta
FS.NAV_CHECKPOINT <- 2048;

FS.NearestDist <- function(pos, survivors)
{
	local near = 99999.0;
	foreach (s in survivors)
	{
		local d = (s.GetOrigin() - pos).Length();
		if (d < near) near = d;
	}
	return near;
};

FS.LooksAt <- function(player, pos)
{
	local d = pos - player.EyePosition();
	d.Norm();
	return player.EyeAngles().Forward().Dot(d) > 0.6;
};
