// Bateria de pruebas de la IA de los soldados. bateria.py la copia a left4dead2\scripts\vscripts
// como fs_bat.nut (junto con medir_dano.nut como fs_bat_medir.nut) y la borra al terminar.
// Ver docs/desarrollo.md.
//
// Cada prueba se lanza con su funcion (FSBPuertas, FSBEscalada, FSBRetirada, FSBCombate, FSBCoste,
// FSBRush, FSBNatural) y avanza en un repaso cada 0,25 s. Escribe:
//   FSB DATO;prueba;repeticion;metrica;valor   un resultado
//   FSB AVISO ... / FSB ERROR ...               lo que hay que mirar
//   FSB FIN prueba                              ha terminado
// Las pruebas no cambian el mod: enganchan algunas de sus funciones (Think, Shoot, Store, CanSee,
// SeekWeapon, Ambush) y llaman al original salvo cuando la prueba lo pide.

if (!("FSB" in getroottable()))
	::FSB <- {};
::FSB.test <- null;
::FSB.tick <- null;
::FSB.rep <- 0;
::FSB.blind <- false;			// CanSee siempre falso (retirada sin contacto)
::FSB.heal <- false;			// cura a los bots en cada repaso
::FSB.noStray <- false;		// quita los infectados que no son soldados
::FSB.noBoss <- false;		// quita las Witch y los Tank (con ellos cerca no aparecen soldados)
::FSB.lastShot <- {};
::FSB.stores <- [];
::FSB.ambushes <- 0;
::FSB.watch <- null;			// registro de parados (combate)
::FSB.dt <- 0.25;

// Los ganchos van dentro de ::FallenSquad, que se crea de nuevo con cada mapa.
if (!("fsbHooked" in ::FallenSquad))
{
	local fs = ::FallenSquad;
	fs.fsbHooked <- true;
	fs.fsbThink <- fs.Think;
	fs.Think <- function(u, dist, survivors)
	{
		if ("fsbGo" in u)
			return GoTo(u, u.fsbGo);
		return fsbThink(u, dist, survivors);
	}
	fs.fsbShoot <- fs.Shoot;
	fs.Shoot <- function(u)
	{
		::FSB.lastShot[u.id] <- Time();
		if (::FSB.test != "campana")
			return fsbShoot(u);
		// Campana: como dispara cada papel (punteria, en marcha y como acaba el disparo).
		local r = FSBRoleRec(u.role), k = AimProgress(u);
		r.shots++;
		r.aim += k > 1.0 ? 1.0 : k < 0.0 ? 0.0 : k;
		if (u.moving) r.moving++;
		if (u.moving && fs.IsRifle(u.active.w)) r.rifleMoving++;
		u.shotOut <- -1;
		local res = fsbShoot(u);
		if (u.shotOut >= 0) r.out[u.shotOut]++;
		return res;
	}
	// Campana: donde y como muere el francotirador.
	fs.fsbCleanup <- fs.Cleanup;
	fs.Cleanup <- function(u)
	{
		if (::FSB.test == "campana" && u.died && "sniper" in Roles[u.role])
		{
			local near = null, best = 1e9;
			foreach (s in Survivors())
			{
				local d = (s.GetOrigin() - u.lastPos).Length();
				if (d < best) { best = d; near = s; }
			}
			printl(format("FSB FRANCO muere #%d: estado %s%s, superviviente mas cerca a %.0f u, %.0f u por encima",
				u.id, u.state, u.planted ? " en su nido" : "", near != null ? best : -1.0,
				near != null ? u.lastPos.z - near.GetOrigin().z : 0.0));
		}
		return fsbCleanup(u);
	}
	fs.fsbStore <- fs.Store;
	fs.Store <- function(u, where)
	{
		::FSB.stores.append({ id = u.id, where = where, t = Time() });
		return fsbStore(u, where);
	}
	fs.fsbCanSee <- fs.CanSee;
	fs.CanSee <- function(from, ignore, player)
	{
		if (::FSB.blind)
			return false;
		return fsbCanSee(from, ignore, player);
	}
	// Un soldado mandado a un punto no se desvia a recoger armas.
	fs.fsbSeekWeapon <- fs.SeekWeapon;
	fs.SeekWeapon <- function(u, dist)
	{
		if ("fsbGo" in u)
			return;
		return fsbSeekWeapon(u, dist);
	}
	// Campana: dano que reciben los bots (todo y el de cada papel) y como acaba el mapa (llegan,
	// caen todos, final).
	::FSBEvents <- {
		function OnGameEvent_player_hurt(params)
		{
			// Algunos eventos no traen dmg_health.
			if (::FSB.test != "campana" || !("userid" in params) || !("dmg_health" in params)) return;
			local v = GetPlayerFromUserID(params.userid);
			if (v == null || !::FSBSurv(v)) return;
			::FSB.N.hurt += params.dmg_health;
			if (!("attackerentid" in params)) return;
			foreach (u in ::FallenSquad.Units)
				if (u.ent.IsValid() && u.ent.GetEntityIndex() == params.attackerentid)
				{
					local r = ::FSBRoleRec(u.role);
					r.dealt += params.dmg_health;
					r.hits++;
					::FSB.N.hurtSquad += params.dmg_health;
					return;
				}
		}
		// El cambio de mapa llega justo antes de cargar el siguiente: los datos se escriben ya, sin
		// esperar al siguiente repaso (no llegaria a ejecutarse).
		function OnGameEvent_map_transition(params)
		{
			if (::FSB.test != "campana") return;
			::FSB.N.end_ <- "llegan";
			::FSBNaturalTick();
		}
		// Al ganar el final el juego vuelve al menu en pocos segundos: los datos se escriben ya.
		function OnGameEvent_finale_win(params)
		{
			if (::FSB.test != "campana") return;
			::FSB.N.end_ <- "llegan";
			::FSBNaturalTick();
		}
		// Caen todos: el juego reinicia la ronda (sin cargar el mapa) poco despues. FSBNaturalTick ya lo
		// ve antes (todos en el suelo); esto es por si el reinicio llega primero.
		function OnGameEvent_mission_lost(params)
		{
			if (::FSB.test != "campana") return;
			::FSB.N.end_ <- "caen";
			::FSBNaturalTick();
		}
		function OnGameEvent_finale_start(params)
		{
			if (::FSB.test != "campana") return;
			::FSB.N.finaleOn <- true;
			printl("FSB CAMPANA empieza el final");
		}
	};
	__CollectEventCallbacks(::FSBEvents, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);
	fs.fsbAmbush <- fs.Ambush;
	fs.Ambush <- function(list, final)
	{
		::FSB.ambushes++;
		if (final) ::FSB.finalAt <- Time();
		return fsbAmbush(list, final);
	}
}

// ---------------------------------------------------------------- utilidades

// Left 4 Bots 2 (addon de bots): su automatizacion guia a los bots por el mapa cuando no hay humanos
// en el equipo (como en las pruebas). En las pruebas con zona fija se apaga mientras duran.
function FSL4B() { return ("Left4Bots" in getroottable()) && ("Settings" in ::Left4Bots) && ("Automation" in ::Left4Bots); }

function FSL4BPause(on)
{
	if (!FSL4B()) return;
	local l = ::Left4Bots;
	if (on)
	{
		if (!("fsAuto" in l)) l.fsAuto <- l.Settings.automation;
		l.Settings.automation = 0;
		try { l.Automation.StopTasks(); } catch (e) {}
		local p = null;
		while (p = Entities.FindByClassname(p, "player"))
			if (FSBSurv(p) && IsPlayerABot(p))
			{
				local sc = p.GetScriptScope();
				if (sc != null && ("BotCancelAll" in sc)) try { sc.BotCancelAll(); } catch (e) {}
			}
		printl("FSB L4B automatizacion apagada");
	}
	else if ("fsAuto" in l)
	{
		l.Settings.automation = l.fsAuto;
		delete l.fsAuto;
	}
}


function FSBOut(metric, value)
{
	local v = typeof value == "float" ? format("%.3f", value) : value.tostring();
	printl("FSB DATO;" + ::FSB.test + ";" + ::FSB.rep + ";" + metric + ";" + v);
}

function FSBWarn(msg) { printl("FSB AVISO " + msg); }

// Superviviente del equipo de los jugadores (2). En The Passing los del primer juego son
// personajes del mapa (equipo 4): contarlos dejaba al jugador de superviviente, quieto, y los
// bots no salian sin el.
function FSBSurv(p) { return p.IsSurvivor() && NetProps.GetPropInt(p, "m_iTeamNum") == 2; }

function FSBBots()
{
	local list = [], p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (FSBSurv(p) && !p.IsDead() && IsPlayerABot(p))
			list.append(p);
	return list;
}

function FSBHola()
{
	local n = 0, p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (FSBSurv(p) && !p.IsDead()) n++;
	local fs = ::FallenSquad;
	printl("FSB HOLA supervivientes=" + n + " bots=" + FSBBots().len() + " mapa=" + Director.GetMapName()
		+ " especiales_en_emboscada=" + fs.Cfg.specials_in_ambush + " debug=" + fs.Cfg.debug
		+ " l4b=" + (FSL4B() ? ::Left4Bots.Settings.automation : -1));
}

// Ordena a mano: array.sort con funcion de comparacion cerro el juego.
function FSBMedian(list)
{
	if (list.len() == 0) return -1.0;
	local a = [];
	foreach (x in list)
	{
		local i = a.len();
		a.append(x);
		while (i > 0 && a[i - 1] > x) { a[i] = a[i - 1]; i--; }
		a[i] = x;
	}
	local n = a.len();
	return n % 2 ? a[n / 2].tofloat() : (a[n / 2 - 1] + a[n / 2]) / 2.0;
}

// Quita todos los soldados y deja la escuadra del mod como al empezar el capitulo, sin emboscadas
// pendientes y sin la del refugio (FinalNotBefore lejos: las pruebas mueven a los bots por el mapa).
function FSBClear()
{
	local fs = ::FallenSquad;
	while (fs.Units.len() > 0)
	{
		local u = fs.Units.remove(0);
		fs.Cleanup(u);
		fs.Remove(u.ent);
	}
	fs.First.clear();
	fs.Final.clear();
	fs.Queue.clear();
	fs.StrikeAt = 0.0;
	fs.Warn = false;
	fs.WarnEnd = 0.0;
	fs.Wary = false;
	fs.Deaths = 0;
	fs.Rushed = false;
	fs.LeftCount = 0;
	fs.BossUntil = 0.0;
	fs.NextSpawnTry = 0.0;
	fs.FinalNotBefore = Time() + 1e6;
	// Ni refuerzos pedidos ni fuego en el suelo del caso anterior.
	fs.HordeLeft = 0;
	fs.HordeSpot = null;
	local f = null, fires = [];
	while (f = Entities.FindByClassname(f, "inferno")) fires.append(f);
	foreach (x in fires) x.Kill();
	::FSB.blind = false;
	::FSB.stores = [];
	Convars.SetValue("director_no_specials", 0);
}

// Zona amplia lo mas cerca posible del punto pct (0-100) del recorrido.
function FSBArea(pct)
{
	local fs = ::FallenSquad, areas = {}, best = null, bd = 1e9;
	NavMesh.GetAllAreas(areas);
	foreach (a in areas)
	{
		if (a.GetSizeX() < 150 || a.GetSizeY() < 150 || a.HasSpawnAttributes(fs.NAV_CHECKPOINT)) continue;
		local d = fabs(GetFlowPercentForPosition(a.GetCenter(), false) - pct);
		if (d < bd) { bd = d; best = a; }
	}
	return best == null ? null : best.GetCenter();
}

function FSBGather(center)
{
	local offs = [Vector(0, 0, 0), Vector(70, 0, 0), Vector(35, 60, 0), Vector(-35, 60, 0)];
	foreach (i, b in FSBBots())
	{
		b.SetOrigin(center + offs[i % 4] + Vector(0, 0, 8));
		b.SetVelocity(Vector(0, 0, 0));
	}
}

function FSBUnit(pos, role, gun)
{
	local fs = ::FallenSquad, before = fs.Units.len();
	fs.Spawn(pos + Vector(0, 0, 4), fs.NewMember(-1, { role = role, primary = gun, secondary = "magnum" }, fs.Loadouts[0]));
	if (fs.Units.len() == before) return null;
	local u = fs.Units[fs.Units.len() - 1];
	u.heal = null;
	return u;
}

function FSBDrop(u)
{
	local fs = ::FallenSquad;
	if (u == null) return;
	foreach (i, x in fs.Units)
		if (x == u)
		{
			fs.Units.remove(i);
			fs.Cleanup(u);
			fs.Remove(u.ent);
			return;
		}
}

// Punto del suelo de la malla justo bajo p, a la altura del piso (no la zona mas cercana: un
// cuarto sin malla, como los del motel de c2m1, daria la de fuera y el soldado no podria salir).
function FSBGround(p, floorZ)
{
	local a = NavMesh.GetNavArea(Vector(p.x, p.y, floorZ + 40), 80);
	if (a == null) return null;
	local z = a.GetZ(p);
	if (fabs(z - floorZ) > 40) return null;
	return Vector(p.x, p.y, z);
}

// La malla une a y b por un camino corto (sin contar las puertas cerradas): si no, ningun soldado
// llegaria andando hasta ahi, o el camino da un rodeo (unas escaleras) y no pasa por la puerta.
function FSBLinked(a, b)
{
	local x = NavMesh.GetNavArea(a + Vector(0, 0, 20), 60), y = NavMesh.GetNavArea(b + Vector(0, 0, 20), 60);
	if (x == null || y == null) return false;
	return x == y || NavMesh.NavAreaBuildPath(x, y, b, 2 * (b - a).Length(), 3, true);
}

// Hueco para el soldado alrededor de p: un mueble (el de la tele en el motel de c2m1) lo dejaria
// atascado al aparecer.
function FSBRoomAt(p)
{
	foreach (z in [12, 40])
		for (local k = 0; k < 8; k++)
		{
			local ang = k * PI / 4, s = p + Vector(0, 0, z);
			local t = { start = s, end = s + Vector(cos(ang) * 24, sin(ang) * 24, 0), mask = ::FallenSquad.MASK_SOLID };
			TraceLine(t);
			if (t.hit) return false;
		}
	return true;
}

function FSBKillBosses()
{
	local w = null, list = [], found = false;
	while (w = Entities.FindByClassname(w, "witch")) list.append(w);
	foreach (x in list) { x.Kill(); found = true; }
	local p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (!p.IsSurvivor() && !p.IsDead() && p.GetZombieType() == 8)
		{
			p.TakeDamage(100000, 0, null);
			found = true;
		}
	// Muertos ya, sin la tregua que el mod deja tras ellos (con ella no aparecen soldados).
	if (found) ::FSB.bossAt <- Time();
	else if ("bossAt" in ::FSB && Time() - ::FSB.bossAt > 1.0)
	{
		::FallenSquad.BossUntil = 0.0;
		delete ::FSB.bossAt;
	}
}

// El juego lleva junto al humano (el espectador) a los bots que se alejan mas de
// sb_enforce_proximity_range: la retirada los aleja a proposito y lo sube mientras dura.
function FSBFarBots(on)
{
	if (on)
	{
		local v = Convars.GetFloat("sb_enforce_proximity_range");
		if (v == null) return printl("FSB AVISO: no existe sb_enforce_proximity_range");
		if (!("proximity" in ::FSB) || ::FSB.proximity == null) ::FSB.proximity <- v;
		Convars.SetValue("sb_enforce_proximity_range", 100000);
		printl("FSB PROXIMIDAD " + v + " -> " + Convars.GetFloat("sb_enforce_proximity_range"));
	}
	else if ("proximity" in ::FSB && ::FSB.proximity != null)
	{
		Convars.SetValue("sb_enforce_proximity_range", ::FSB.proximity);
		::FSB.proximity = null;
	}
}

function FSBDone()
{
	FSBFarBots(false);
	FSL4BPause(false);
	::FSB.noBoss = false;
	printl("FSB FIN " + ::FSB.test);
	::FSB.tick = null;
	::FSB.test = null;
	::FSB.watch = null;
	::FSB.blind = false;
}

function FSBStart(name, tick)
{
	::FSB.test = name;
	::FSB.tick = tick;
	// La campana la juega Left 4 Bots 2 si esta; las demas pruebas tienen su zona y sus ordenes.
	if (name != "campana") FSL4BPause(true);
	::FSB.rep = 1;
	local e = Entities.FindByName(null, "fs_bat");
	if (e == null)
	{
		e = SpawnEntityFromTable("info_target", { targetname = "fs_bat" });
		e.ValidateScriptScope();
		e.GetScriptScope().Think <- function() { ::FSBTick(); return 0.25; };
		AddThinkToEnt(e, "Think");
	}
	printl("FSB EMPIEZA " + name);
}

function FSBTick()
{
	if (::FSB.heal)
		foreach (b in FSBBots())
		{
			if (b.IsIncapacitated()) b.ReviveFromIncap();
			if (b.GetHealth() < 100) b.SetHealth(100);
		}
	if (::FSB.noStray)
	{
		local fs = ::FallenSquad, z = null, stray = [];
		while (z = Entities.FindByClassname(z, "infected"))
			if (!fs.IsUnit(z)) stray.append(z);
		foreach (x in stray) x.Kill();
	}
	if (::FSB.noBoss)
		FSBKillBosses();
	if (::FSB.watch != null)
		FSBWatchTick();
	if (::FSB.tick == null)
		return;
	try { ::FSB.tick(); }
	catch (e)
	{
		printl("FSB ERROR en " + ::FSB.test + ": " + e);
		FSBClear();
		FSBDone();
	}
}

// Deja la partida como estaba (con --dejar-abierto).
function FSBStop()
{
	local e = Entities.FindByName(null, "fs_bat");
	if (e != null) e.Kill();
	FSBFarBots(false);
	FSL4BPause(false);
	::FSB.tick = null;
	::FSB.watch = null;
	::FSB.blind = false;
	::FSB.heal = false;
	::FSB.noStray = false;
	::FSB.noBoss = false;
	printl("FSB PARADA");
}

// ---------------------------------------------------------------- P3 puertas

// Un soldado a cada lado de cada puerta que el mod puede romper o abrir, con su destino al otro
// lado (si la malla une los dos lados por un camino corto y hay hueco para el soldado), y DOOR_TIME s
// para llegar. Las protegidas (cerradas con llave, con nombre o del refugio) deben quedar como estaban.
DOOR_TIME <- 20.0;

function FSBPuertas(max)
{
	local fs = ::FallenSquad;
	FSBClear();
	::FSB.heal = true;
	::FSB.noStray = true;
	Convars.SetValue("sb_stop", 1);
	local S = { doors = [], guard = [], i = 0, u = null, t0 = 0.0, wait = 0.0, res = [], skipped = 0, unlinked = 0, cramped = 0 };
	local d = null, all = [];
	while (d = Entities.FindByClassname(d, "prop_door_rotating")) all.append(d);
	foreach (x in all)
	{
		local act = fs.DoorAction(x);
		if (act == null)
		{
			S.guard.append({ ent = x, hp = x.GetHealth(), st = NetProps.GetPropInt(x, "m_eDoorState") });
			continue;
		}
		local c = x.GetCenter(), f = x.GetForwardVector(), floorZ = c.z - 56, plan = null, room = false, linked = false;
		f.z = 0;
		f.Norm();
		foreach (side in [1, -1])
		{
			local a = FSBGround(c + f * (side * 110), floorZ), b = FSBGround(c - f * (side * 150), floorZ);
			if (a == null || b == null) continue;
			room = true;
			if (!FSBLinked(a, b)) continue;
			linked = true;
			if (FSBRoomAt(a)) { plan = { door = x, idx = x.GetEntityIndex(), act = act, from = a, to = b, center = c, side = f * side }; break; }
		}
		if (plan == null && linked) S.cramped++;
		else if (plan == null && room) S.unlinked++;
		else if (plan == null) S.skipped++;
		else S.doors.append(plan);
	}
	d = null;
	while (d = Entities.FindByClassname(d, "prop_door_rotating_checkpoint"))
		S.guard.append({ ent = d, hp = d.GetHealth(), st = NetProps.GetPropInt(d, "m_eDoorState") });
	// Como mucho max, al azar.
	while (S.doors.len() > max) S.doors.remove(RandomInt(0, S.doors.len() - 1));
	printl("FSB PUERTAS " + S.doors.len() + " a probar, " + S.skipped + " sin sitio a los dos lados, " + S.unlinked
		+ " sin camino corto por la malla, " + S.cramped + " sin hueco para el soldado, " + S.guard.len() + " protegidas");
	::FSB.P <- S;
	FSBStart("puertas", FSBPuertasTick);
}

function FSBPuertasTick()
{
	local S = ::FSB.P, now = Time();
	if (S.u == null)
	{
		if (now < S.wait) return;
		if (S.i >= S.doors.len()) return FSBPuertasEnd();
		local p = S.doors[S.i];
		if (!p.door.IsValid() || FSBDoorClosed(p.door) == false) { S.i++; return; }
		S.u = FSBUnit(p.from, "fusilero", "m16");
		if (S.u == null) { S.res.append({ p = p, ok = false, t = -1.0, hits = 0, seen = false, state = "sin soldado" }); S.i++; return; }
		S.u.fsbGo <- p.to;
		S.t0 = now; S.hits <- 0; S.lastAt <- 0.0; S.seen <- false; S.acted <- false;
		return;
	}
	local u = S.u, p = S.doors[S.i];
	if (!u.ent.IsValid() || u.died)
		return FSBPuertasNext(false, "muere");
	if (u.visible) S.seen = true;
	if (u.door != null)
	{
		S.acted = true;
		if (u.doorAt != S.lastAt && u.doorAt - now > 0.65) S.hits++;
		S.lastAt = u.doorAt;
	}
	local here = u.ent.GetOrigin(), d = p.to - here;
	if (Vector(d.x, d.y, 0).Length() < 80 && fabs(d.z) < 60)
		return FSBPuertasNext(true, "cruza");
	// O ya ha pasado al otro lado por el hueco de la puerta: el destino puede quedar detras de un
	// mueble (el mostrador de la armeria de c1m2) y eso no es cosa de la puerta.
	if (FSBThrough(p, here))
		return FSBPuertasNext(true, "cruza");
	// Sin moverse nada en 3 s esta encajado donde aparecio: es cosa del sitio, no de la puerta.
	if (now - S.t0 > 3.0 && (here - p.from).Length() < 10)
		return FSBPuertasNext(false, "atascado al aparecer");
	if (now - S.t0 > DOOR_TIME)
		return FSBPuertasNext(false, format("no cruza (a %d u, %s)", d.Length().tointeger(), u.state));
}

function FSBDoorClosed(d) { return NetProps.GetPropInt(d, "m_eDoorState") == 0; }

// Al otro lado de la puerta, a mas de 50 u de su plano y frente al hueco (a menos de 100 u del
// centro a lo largo del plano). p.side: la normal de la puerta, apuntando hacia donde aparecio.
function FSBThrough(p, here)
{
	local off = here - p.center, f = p.side;
	local s = f.x * off.x + f.y * off.y;
	local lx = off.x - f.x * s, ly = off.y - f.y * s;
	return s < -50 && sqrt(lx * lx + ly * ly) < 100 && fabs(off.z) < 90;
}

function FSBPuertasNext(ok, what)
{
	local S = ::FSB.P, p = S.doors[S.i], now = Time();
	local state = !p.door.IsValid() ? "rota" : (FSBDoorClosed(p.door) ? "cerrada" : "abierta");
	S.res.append({ p = p, ok = ok, t = now - S.t0, hits = S.hits, seen = S.seen, state = state, acted = S.acted, stuck = what == "atascado al aparecer" });
	printl(format("FSB PUERTA %d %s: %s en %.1f s, %d golpes, queda %s%s", p.idx, p.act, what,
		now - S.t0, S.hits, state, S.seen ? " (vio a un superviviente)" : ""));
	FSBDrop(S.u);
	S.u = null;
	S.i++;
	S.wait = now + 1.0;
}

function FSBPuertasEnd()
{
	local S = ::FSB.P, tested = 0, crossed = 0, times = [], hits = [], opened = 0, broken = 0, seen = 0, idle = 0, stuck = 0;
	foreach (r in S.res)
	{
		if (r.seen) { seen++; continue; }		// a la vista no golpea: no cuenta
		if ("stuck" in r && r.stuck) { stuck++; continue; }
		tested++;
		if (r.ok) { crossed++; times.append(r.t); }
		if (r.state == "rota") { broken++; hits.append(r.hits); }
		if (r.state == "abierta") opened++;
		if (!r.ok && !r.acted) idle++;
	}
	local touched = 0;
	foreach (g in S.guard)
		if (!g.ent.IsValid() || g.ent.GetHealth() != g.hp || NetProps.GetPropInt(g.ent, "m_eDoorState") != g.st)
		{
			touched++;
			printl("FSB PUERTA PROTEGIDA TOCADA " + (g.ent.IsValid() ? g.ent.GetEntityIndex() + " '" + g.ent.GetName() + "'" : "(ya no existe)"));
		}
	FSBOut("probadas", tested);
	FSBOut("cruzadas_pct", tested > 0 ? 100.0 * crossed / tested : -1.0);
	FSBOut("tiempo_cruce_s", FSBMedian(times));
	local most = -1.0;
	foreach (t in times) if (t > most) most = t;
	FSBOut("tiempo_cruce_max_s", most);
	FSBOut("golpes_por_rotura", FSBMedian(hits));
	FSBOut("rotas", broken);
	FSBOut("abiertas", opened);
	FSBOut("sin_intentar", idle);
	FSBOut("a_la_vista", seen);
	FSBOut("atascados_al_aparecer", stuck);
	FSBOut("protegidas_tocadas", touched);
	FSBClear();
	FSBDone();
}

// ---------------------------------------------------------------- P5 escalada

// Pares de zonas vecinas con 90-320 u de desnivel: el soldado sube trepando. En la mitad se le
// mata a media subida y se comprueba que el cadaver llega al suelo. La malla se recorre por
// tandas de ESC_SCAN zonas en cada repaso: en un mapa grande, de una vez, el motor corta el script.
ESC_SCAN <- 300;

function FSBEscalada(max)
{
	local areas = {}, list = [];
	FSBClear();
	::FSB.heal = true;
	::FSB.noStray = true;
	Convars.SetValue("sb_stop", 1);
	NavMesh.GetAllAreas(areas);
	foreach (a in areas) list.append(a);
	::FSB.E <- { max = max, areas = list, scan = 0, cands = [], list = null, i = 0, u = null, t0 = 0.0, wait = 0.0, res = [] };
	FSBStart("escalada", FSBEscaladaTick);
}

// Una tanda de la busqueda de subidas; al acabar, elige hasta S.max separadas 400 u.
function FSBEscaladaScan()
{
	local fs = ::FallenSquad, S = ::FSB.E, end = S.scan + ESC_SCAN;
	if (end > S.areas.len()) end = S.areas.len();
	for (; S.scan < end; S.scan++)
	{
		local a = S.areas[S.scan];
		if (a.HasSpawnAttributes(fs.NAV_CHECKPOINT)) continue;
		local ca = a.GetCenter(), flow = null;
		for (local dir = 0; dir < 4; dir++)
		{
			local t = {};
			a.GetAdjacentAreas(dir, t);
			foreach (b in t)
			{
				local cb = b.GetCenter(), dz = cb.z - ca.z;
				if (dz < 90 || dz > 320 || b.GetSizeX() < 30 || b.GetSizeY() < 30 || b.HasSpawnAttributes(fs.NAV_CHECKPOINT)) continue;
				// El flujo solo en las que tienen subida, y una vez: es lo que mas cuesta.
				if (flow == null) flow = GetFlowPercentForPosition(ca, false);
				if (flow >= 3 && flow <= 97) S.cands.append({ from = ca, to = cb });
			}
		}
	}
	if (S.scan < S.areas.len()) return;
	local pick = [];
	for (local k = 0; k < 400 && pick.len() < S.max && S.cands.len() > 0; k++)
	{
		local c = S.cands.remove(RandomInt(0, S.cands.len() - 1)), ok = true;
		foreach (q in pick) if ((q.from - c.from).Length() < 400) ok = false;
		if (ok) pick.append(c);
	}
	S.areas = null;
	S.cands = null;
	S.list = pick;
	printl("FSB ESCALADA " + pick.len() + " subidas a probar");
}

function FSBEscaladaTick()
{
	local fs = ::FallenSquad, S = ::FSB.E, now = Time();
	if (S.list == null) return FSBEscaladaScan();
	if (S.u == null)
	{
		if (now < S.wait) return;
		if (S.i >= S.list.len()) return FSBEscaladaEnd();
		local c = S.list[S.i];
		S.u = FSBUnit(c.from, "fusilero", "m16");
		if (S.u == null) { S.i++; return; }
		S.u.fsbGo <- c.to;
		S.t0 = now;
		S.r <- { kill = S.i % 2 == 1, climbed = false, climbT = 0.0, stalls = 0, wasStalled = false, killed = false, killAt = 0.0,
			skel = null, reached = false, t = -1.0, hung = -1 };
		return;
	}
	local u = S.u, r = S.r, c = S.list[S.i];
	if (r.killed)
	{
		if (now - r.killAt < 3.0) return;
		// Cadaver: a cuantas unidades del suelo queda.
		if (r.skel != null && r.skel.IsValid())
		{
			local o = r.skel.GetOrigin(), t = { start = o + Vector(0, 0, 8), end = o - Vector(0, 0, 600), mask = fs.MASK_SOLID, ignore = r.skel };
			TraceLine(t);
			local h = o.z - t.pos.z;
			r.hung = h > 24 ? 1 : 0;
			if (r.hung) printl(format("FSB CADAVER COLGADO a %.0f u del suelo en %s", h, o.ToKVString()));
		}
		return FSBEscaladaNext();
	}
	if (!u.ent.IsValid() || u.died)
		return FSBEscaladaNext();
	local climbing = u.climb != 0 || fs.Climbing(u.ent) != null;
	if (climbing) { r.climbed = true; r.climbT += ::FSB.dt; }
	if (u.stalled && !r.wasStalled) r.stalls++;
	r.wasStalled = u.stalled;
	local here = u.ent.GetOrigin();
	if (r.kill && climbing && here.z > c.from.z + 48)
	{
		local bots = FSBBots();
		r.skel = u.skel;
		u.ent.SetHealth(1);
		u.ent.TakeDamage(10.0, fs.DMG_BULLET, bots.len() > 0 ? bots[0] : u.ent);		// nunca null
		r.killed = true;
		r.killAt = now;
		return;
	}
	local d = c.to - here;
	if (!r.kill && Vector(d.x, d.y, 0).Length() < 90 && fabs(d.z) < 50)
	{
		r.reached = true;
		r.t = now - S.t0;
		return FSBEscaladaNext();
	}
	if (now - S.t0 > 15.0)
		return FSBEscaladaNext();
}

function FSBEscaladaNext()
{
	local S = ::FSB.E;
	S.res.append(S.r);
	FSBDrop(S.u);		// si murio ya no esta en Units y no hace nada
	S.u = null;
	S.i++;
	S.wait = Time() + 1.0;
}

function FSBEscaladaEnd()
{
	local S = ::FSB.E, climbs = 0, tries = 0, reached = 0, times = [], stalls = 0, kills = 0, hung = 0, unknown = 0;
	foreach (r in S.res)
	{
		if (r.climbed) climbs++;
		stalls += r.stalls;
		if (r.killed)
		{
			kills++;
			if (r.hung == 1) hung++;
			if (r.hung == -1) unknown++;
			continue;
		}
		if (!r.climbed) continue;		// sin trepar (escaleras, rampa): no mide la escalada
		tries++;
		if (r.reached) { reached++; times.append(r.t); }
	}
	FSBOut("subidas_probadas", S.res.len());
	FSBOut("trepan", climbs);
	FSBOut("llegan_pct", tries > 0 ? 100.0 * reached / tries : -1.0);
	FSBOut("tiempo_subida_s", FSBMedian(times));
	FSBOut("enganches_por_trepada", climbs > 0 ? stalls.tofloat() / climbs : -1.0);
	FSBOut("muertes_trepando", kills);
	FSBOut("cadaveres_colgados", hung);
	FSBOut("cadaveres_sin_comprobar", unknown);
	FSBClear();
	FSBDone();
}

// ---------------------------------------------------------------- P4 retirada

// Casos: el grupo los deja atras, lo mismo en la emboscada del refugio, el motor borra a uno
// (antes y despues del ataque) y sin contacto (no ven a nadie). Los bots estan quietos (sb_stop 1).
// Los bots van desarmados: si hieren o matan a un soldado, se mide su muerte o la reaccion a una
// baja, no la retirada.
function FSBRetirada(reps)
{
	::FSB.heal = true;
	::FSB.noStray = true;
	Convars.SetValue("sb_stop", 1);
	FSBFarBots(true);
	local fs = ::FallenSquad;
	printl(format("FSB ESPECIALES cada %.1f s: sin contacto se retiran a los %.1f s", fs.SpecialGap(), fs.NoContact()));
	::FSB.R <- { reps = reps, cases = ["atras", "refugio", "borrado", "sincontacto"], ci = 0, step = "nuevo", t = 0.0,
		held = false, pre = -1, post = -1, strike = 0.0, retreat = {}, n = 0, t0 = 0.0, gone = -1.0, spec = -1.0 };
	FSBStart("retirada", FSBRetiradaTick);
}

function FSBDisarm()
{
	foreach (b in FSBBots())
	{
		local guns = [];
		for (local i = 0; i < 48; i++)
		{
			local w = NetProps.GetPropEntityArray(b, "m_hMyWeapons", i);
			if (w != null && w.IsValid()) guns.append(w);
		}
		foreach (w in guns) w.Kill();
	}
}

function FSBSquad()
{
	local list = [];
	foreach (u in ::FallenSquad.Units) if (u.index >= 0 && u.ent.IsValid()) list.append(u);
	return list;
}

// Lo mas lejos posible de la escuadra y fuera de su vista (el soldado que aun ve al grupo no lo da
// por perdido, por lejos que este), sin acercarse al refugio de salida. El flujo y la vista solo se
// miran en las zonas que mejoran la distancia: son lo que mas cuesta.
function FSBFarSpot()
{
	local fs = ::FallenSquad, areas = {}, best = null, bd = 0.0, squad = FSBSquad();
	NavMesh.GetAllAreas(areas);
	foreach (a in areas)
	{
		if (a.GetSizeX() < 100 || a.GetSizeY() < 100 || a.HasSpawnAttributes(fs.NAV_CHECKPOINT)) continue;
		local c = a.GetCenter(), near = 1e9;
		foreach (u in squad) { local x = (u.ent.GetOrigin() - c).Length(); if (x < near) near = x; }
		if (near <= bd) continue;
		local f = GetFlowPercentForPosition(c, false);
		if (f < 2 || f > 85 || FSBSeenBySquad(squad, c)) continue;
		bd = near;
		best = c;
	}
	return { pos = best, dist = bd };
}

// Algun soldado ve el sitio a la altura del pecho de un superviviente.
function FSBSeenBySquad(squad, pos)
{
	local fs = ::FallenSquad, chest = pos + Vector(0, 0, 48);
	foreach (u in squad)
	{
		local t = { start = fs.Eye(u.ent), end = chest, mask = fs.MASK_SHOT, ignore = u.ent };
		TraceLine(t);
		if (!t.hit) return true;
	}
	return false;
}

function FSBRetiradaTick()
{
	local fs = ::FallenSquad, R = ::FSB.R, now = Time(), kind = R.cases[R.ci];
	local squad = FSBSquad();
	if (Convars.GetFloat("director_no_specials").tointeger() == 2) R.held = true;
	if (R.step == "nuevo")
	{
		FSBClear();
		local c = FSBArea(35);
		if (c == null) { FSBWarn("retirada: no hay zona en el 35 % del mapa"); return FSBDone(); }
		FSBGather(c);
		FSBDisarm();		// en cada caso: pueden haber cogido un arma del suelo (lo que sueltan los soldados)
		::FSB.blind = kind == "sincontacto";
		fs.ForceAmbush();
		R.step = "aparecen"; R.t = now; R.held = false; R.pre = -1; R.post = -1; R.strike = 0.0;
		R.retreat = {}; R.n = 0; R.t0 = 0.0; R.gone = -1.0; R.spec = -1.0;
		return;
	}
	if (kind == "refugio")
		foreach (u in squad) u.atRefuge = true;
	// Borrado antes del ataque: el primero que aparece, mientras aun espera.
	if (kind == "borrado" && R.pre < 0)
		foreach (u in squad)
			if (now < fs.StrikeTime(u) - 0.5)
			{
				R.pre = u.id;
				u.ent.Kill();
				break;
			}
	if (R.step == "aparecen")
	{
		if (fs.StrikeAt > 0.0 && now >= fs.StrikeAt && fs.Queue.len() == 0 && squad.len() > 0)
		{
			R.step = "atacan"; R.strike = now; R.n = squad.len();
		}
		else if (now - R.t > 45.0)
		{
			FSBWarn("retirada/" + kind + ": la emboscada no llego a atacar en 45 s");
			return FSBRetiradaNext();
		}
		return;
	}
	if (kind == "sincontacto")
	{
		foreach (u in squad)
			if (u.state == "retreat" && !(u.id in R.retreat)) R.retreat[u.id] <- now - R.strike;
		if (squad.len() == 0 && fs.Queue.len() == 0)
		{
			local t = [];
			foreach (k, v in R.retreat) t.append(v);
			FSBOut("sincontacto_retirada_s", FSBMedian(t));
			FSBOut("sincontacto_fuera_s", now - R.strike);
			return FSBRetiradaNext();
		}
		if (now - R.strike > 100.0)
		{
			FSBWarn("retirada/sincontacto: siguen " + squad.len() + " soldados 100 s despues del ataque; " + FSBSquadState(squad));
			FSBOut("sincontacto_retirada_s", R.retreat.len() > 0 ? fs.NoContact() : 100.0);
			FSBOut("sincontacto_fuera_s", 100.0);
			return FSBRetiradaNext();
		}
		return;
	}
	if (R.step == "atacan")
	{
		if (now - R.strike < 8.0) return;
		if (kind == "borrado")
		{
			foreach (u in squad)
				if (u.state != "retreat") { R.post = u.id; u.ent.Kill(); break; }
			R.step = "comprueba"; R.t = now;
			return;
		}
		local far = FSBFarSpot();
		if (far.pos == null || far.dist < 2000)
		{
			FSBWarn("retirada/" + kind + ": no hay sitio lejos de la escuadra (" + far.dist.tointeger() + " u)");
			return FSBRetiradaNext();
		}
		foreach (i, b in FSBBots()) b.SetOrigin(far.pos + Vector((i % 2) * 40, (i / 2) * 40, 8));
		R.step = "lejos"; R.t0 = now; R.n = squad.len(); R.far <- far.dist; R.farPos <- far.pos; R.back <- false;
		return;
	}
	if (R.step == "comprueba")
	{
		if (now - R.t < 1.5) return;
		local preOk = 0, postOk = 0;
		foreach (s in ::FSB.stores)
		{
			if (s.id == R.pre && s.where == "queue") preOk = 1;
			if (s.id == R.post && s.where == "final") postOk = 1;
		}
		FSBOut("borrado_antes_vuelve_cola", R.pre >= 0 ? preOk : -1);
		FSBOut("borrado_despues_se_retira", R.post >= 0 ? postOk : -1);
		return FSBRetiradaNext();
	}
	if (R.step == "lejos")
	{
		// Un bot que vuelve de donde se le puso: cuando, adonde y donde esta el espectador.
		if (!R.back)
			foreach (b in FSBBots())
				if ((b.GetOrigin() - R.farPos).Length() > 500)
				{
					R.back = true;
					local h = GetListenServerHost();
					printl(format("FSB BOT DEVUELTO a los %.1f s: %s; espectador en %s", now - R.t0, b.GetOrigin().ToKVString(),
						h != null ? h.GetOrigin().ToKVString() : "?"));
					break;
				}
		if (R.gone < 0 && squad.len() == 0 && fs.Queue.len() == 0) R.gone = now - R.t0;
		if (R.spec < 0 && R.gone >= 0 && Convars.GetFloat("director_no_specials").tointeger() == 0) R.spec = now - R.t0;
		if ((R.gone >= 0 && R.spec >= 0) || now - R.t0 > 30.0)
		{
			local toFinal = 0, toGone = 0;
			foreach (s in ::FSB.stores)
			{
				if (s.where == "final") toFinal++;
				if (s.where == "gone") toGone++;
			}
			FSBOut(kind + "_fuera_s", R.gone >= 0 ? R.gone : 30.0);
			if (!fs.Cfg.specials_in_ambush)
			{
				FSBOut(kind + "_especiales_s", R.spec >= 0 ? R.spec : 30.0);
				FSBOut("especiales_bloqueados", R.held ? 1 : 0);
			}
			// Todos los que se fueron, adonde tocaba (R.n son los que habia a los 8 s; alguno puede
			// haberse ido antes).
			local ok = kind == "atras" ? toFinal >= R.n && toGone == 0 && fs.Final.len() == toFinal
				: toGone >= R.n && toFinal == 0 && fs.Final.len() == 0;
			FSBOut(kind == "atras" ? "atras_van_al_refugio" : "refugio_desaparecen", ok ? 1 : 0);
			if (!ok)
				FSBWarn(format("retirada/%s: %d soldados, %d guardados para el refugio, %d se van, %d en el refugio, %d por aparecer; bots a %d u; ",
					kind, R.n, toFinal, toGone, fs.Final.len(), fs.Queue.len(), R.far.tointeger()) + FSBSquadState(squad));
			return FSBRetiradaNext();
		}
	}
}

// Por que siguen: estado, si ven a un bot, distancia al bot mas cercano y segundos sin verlos.
function FSBSquadState(squad)
{
	local out = [], now = Time();
	foreach (u in squad)
	{
		local o = u.ent.GetOrigin(), near = 1e9;
		foreach (b in FSBBots()) { local d = (b.GetOrigin() - o).Length(); if (d < near) near = d; }
		out.append(format("#%d %s%s%s a %.0f u, sin verlos %.0f s", u.id, u.state, u.atRefuge ? " (refugio)" : "",
			u.visible ? " LOS VE" : "", near, u.visible ? 0.0 : now - u.lostSince));
	}
	return out.len() ? FSBJoin(out) : "ninguno en el mapa";
}

function FSBRetiradaNext()
{
	local R = ::FSB.R;
	FSBClear();
	R.ci++;
	R.step = "nuevo";
	if (R.ci >= R.cases.len())
	{
		R.ci = 0;
		if (++::FSB.rep > R.reps) return FSBDone();
	}
}

// ---------------------------------------------------------------- P1/P2 combate y P7 coste

// Combate: lo mide medir_dano.nut (FSM). Aqui se registra, por prueba, cuanto tiempo pasan
// quietos recibiendo dano o con el objetivo a tiro sin disparar.
function FSBWatchNew()
{
	return { n = -1, life = 0.0, still = 0, inRange = 0.0, idle = 0.0, doors = 0, stalls = 0, hist = {}, cool = {}, door = {}, stall = {},
		bot = 0.0, returned = 0, unarmed = 0.0 };
}

// Validez de la prueba: los bots deben seguir en la zona (a menos de BOT_AWAY) y armados.
BOT_AWAY <- 800;

function FSBWatchBots()
{
	local W = ::FSB.watch;
	if (::FSM.center == null) return;
	W.returned += FSBHoldBots();
	foreach (b in FSBBots())
	{
		W.bot += ::FSB.dt;
		if (FSBPrimary(b) == null) W.unarmed += ::FSB.dt;
	}
}

function FSBPrimary(b)
{
	for (local i = 0; i < 48; i++)
	{
		local w = NetProps.GetPropEntityArray(b, "m_hMyWeapons", i);
		if (w != null && w.IsValid() && w.GetClassname().find("pistol") == null && w.GetClassname().find("melee") == null
			&& (w.GetClassname().find("smg") != null || w.GetClassname().find("shotgun") != null || w.GetClassname().find("rifle") != null
				|| w.GetClassname().find("sniper") != null || w.GetClassname().find("grenade_launcher") != null))
			return w;
	}
	return null;
}

// Devuelve a la zona a los bots que se alejan: en una partida solo de bots siguen el capitulo
// hacia el refugio (tras otras pruebas, casi todo el combate). Devuelve cuantos ha movido.
// Con --sin-devolver (::FSB.hold falso) los deja ir, como en una partida.
function FSBHoldBots()
{
	local n = 0;
	if (::FSM.center == null || (("hold" in ::FSB) && !::FSB.hold)) return n;
	foreach (i, b in FSBBots())
		if ((b.GetOrigin() - ::FSM.center).Length() > BOT_AWAY)
		{
			b.SetOrigin(::FSM.center + Vector((i % 2) * 40, (i / 2) * 40, 8));
			n++;
		}
	return n;
}

// Por que un soldado no dispara ahora mismo: repite en orden las condiciones de UpdateUnit.
function FSBWhyIdle(u, now)
{
	local fs = ::FallenSquad;
	if (u.target == null || !u.target.IsValid()) return "sin objetivo";
	if (u.climb != 0 || fs.Climbing(u.ent) != null) return "trepa";
	if (u.healEnd > 0.0) return "se cura";
	if (u.leave != null) return "se va";
	if (!u.visible) return "no lo ve";
	if ((u.target.GetOrigin() - u.ent.GetOrigin()).Length() > fs.Range(u)) return "fuera de alcance";
	if (!fs.MayFire(u, (u.target.GetOrigin() - u.ent.GetOrigin()).Length())) return "no le toca disparar";
	if (now - u.sawSince < 0.7) return "reacciona";
	if (now < u.nextShot) return "pausa entre disparos";
	if ("sniper" in fs.Roles[u.role] && fs.IsRifle(u.active.w) && fs.AimProgress(u) < 1.0 && now - u.hurtAt > fs.SNIPER_HURT_FIRE)
		return "asienta la punteria";
	if ("sniper" in fs.Roles[u.role] && fs.IsRifle(u.active.w) && u.moving) return "en marcha";
	if (!u.active.w.melee && now < u.active.reloadUntil) return "recarga";
	return "puede disparar";
}

function FSBWatchTick()
{
	local fs = ::FallenSquad, W = ::FSB.watch, now = Time();
	if (::FSM.on) FSBWatchBots();
	if (!::FSM.on)
	{
		if (W.n >= 0) FSBWatchFlush();
		if (::FSM.done && ::FSM.queue.len() == 0 && ::FSB.test == "combate" && ("FSMStarted" in ::FSB)) FSBDone();
		return;
	}
	::FSB.FSMStarted <- true;
	if (W.n != ::FSM.n) { if (W.n >= 0) FSBWatchFlush(); W.n = ::FSM.n; }
	foreach (u in fs.Units)
	{
		if (!u.ent.IsValid() || u.died) continue;
		W.life += ::FSB.dt;
		local id = u.id, here = u.ent.GetOrigin(), hp = u.ent.GetHealth();
		if (!(id in W.hist)) W.hist[id] <- [];
		local h = W.hist[id];
		h.append({ t = now, pos = here, hp = hp, why = FSBWhyIdle(u, now) });
		while (h.len() > 0 && now - h[0].t > 3.0) h.remove(0);
		local shot = id in ::FSB.lastShot ? ::FSB.lastShot[id] : -99.0;
		// Parado: pierde el 6 % de su vida en 3 s, apenas se mueve y no dispara.
		if (h.len() > 8 && now - h[0].t > 2.7 && (!(id in W.cool) || now > W.cool[id]))
			if (h[0].hp - hp >= u.life * 0.06 && (here - h[0].pos).Length() < 40 && now - shot > 3.0)
			{
				W.still++;
				W.cool[id] <- now + 5.0;
				printl(format("FSB PARADO #%d %s estado %s, pierde %d en 3 s, ve %s, trepa %s, cura %s", id, u.role, u.state,
					h[0].hp - hp, u.visible.tostring(), (u.climb != 0).tostring(), (u.healEnd > 0).tostring()));
				// Con que arma y por que no disparaba (% de los ultimos 3 s por motivo).
				local whys = {}, order = [];
				foreach (e in h)
				{
					if (!(e.why in whys))
					{
						whys[e.why] <- 0;
						order.append(e.why);
					}
					whys[e.why] = whys[e.why] + 1;
				}
				local txt = "";
				foreach (k in order) txt += (txt == "" ? "" : ", ") + k + " " + (100 * whys[k] / h.len()) + "%";
				local a = u.active;
				printl(format("FSB PARADO_MOTIVO #%d arma %s (principal %s, cargador %d/%d), objetivo a %d u: %s", id, a.w.name,
					u.primary.w.name, a.w.melee ? 0 : a.clip, a.w.melee ? 0 : a.w.clip,
					u.target != null && u.target.IsValid() ? (u.target.GetOrigin() - here).Length().tointeger() : -1, txt));
			}
		if (u.visible && u.target != null && u.target.IsValid() && now >= fs.StrikeTime(u) && u.climb == 0
			&& (u.target.GetOrigin() - here).Length() <= fs.Range(u))
		{
			W.inRange += ::FSB.dt;
			if (now - shot > 3.0 && now >= u.active.reloadUntil && u.healEnd == 0.0) W.idle += ::FSB.dt;
		}
		local hasDoor = u.door != null;
		if (hasDoor && !((id in W.door) && W.door[id])) W.doors++;
		W.door[id] <- hasDoor;
		if (u.stalled && !((id in W.stall) && W.stall[id])) W.stalls++;
		W.stall[id] <- u.stalled;
	}
}

function FSBWatchFlush()
{
	local W = ::FSB.watch;
	::FSB.rep = W.n;
	FSBOut("vida_soldados_s", W.life);
	FSBOut("parados", W.still);
	FSBOut("parados_por10min", W.life > 0 ? W.still * 600.0 / W.life : -1.0);
	FSBOut("sin_disparar_pct", W.inRange > 0 ? 100.0 * W.idle / W.inRange : -1.0);
	FSBOut("puertas_en_combate", W.doors);
	FSBOut("enganches", W.stalls);
	FSBOut("bots_devueltos", W.returned);
	FSBOut("bots_sin_arma_pct", W.bot > 0 ? 100.0 * W.unarmed / W.bot : -1.0);
	local fresh = FSBWatchNew();
	foreach (k, v in fresh) W[k] = v;
}

function FSBCombate()
{
	::FSB.watch = FSBWatchNew();
	if ("FSMStarted" in ::FSB) delete ::FSB.FSMStarted;
	// Sin devolver: tampoco el juego, que lleva junto al espectador a los que se alejan (ver FSBFarBots).
	if (("hold" in ::FSB) && !::FSB.hold) FSBFarBots(true);
	FSBStart("combate", null);
}

// Coste: 60 s sin soldados, la escuadra (4) que aparece uno cada 0,5 s como en las emboscadas (6 s) y
// luego atacando. bateria.py
// cuenta los avisos de rendimiento de scripts que el motor escribe en la consola en cada tramo.
// Los bots se curan: si caen los cuatro, el mapa se reinicia y la prueba se pierde.
function FSBCoste(len)
{
	FSBClear();
	::FSB.heal = true;
	::FSB.C <- { t = Time(), step = "base", len = len };
	printl("FSB COSTE BASE");
	FSBStart("coste", FSBCosteTick);
}

function FSBCosteTick()
{
	local C = ::FSB.C, now = Time();
	if (C.step != "base") FSBHoldBots();		// si se van al refugio, el mapa cambia a media prueba
	if (C.step == "base" && now - C.t >= 60.0)
	{
		printl("FSB COSTE SOLDADOS");
		local s = [["granadero", "lanzagranadas"], ["francotirador", "caza"], ["asalto", "escopeta"], ["fusilero", "m16"]];
		FSMRun([{ mode = "escuadra", soldiers = s, len = C.len, stagger = 0.5 }]);
		C.step = "aparecen";
		C.t = now;
		return;
	}
	// Los primeros segundos, las apariciones; luego, el coste en marcha.
	if (C.step == "aparecen" && now - C.t >= 6.0)
	{
		printl("FSB COSTE MARCHA");
		C.step = "soldados";
		return;
	}
	if (C.step == "soldados" && now - C.t > 8.0 && ::FSM.done)
	{
		printl("FSB COSTE FIN");
		FSBDone();
	}
}

// ---------------------------------------------------------------- P6 natural

// Los 4 bots recorren el capitulo con el director normal; el anfitrion mira de espectador (con un
// humano en la partida, el juego lleva junto a el a los bots que se quedan lejos). Si en
// NAT_STALL s no avanzan, se les manda a una zona algo mas adelante (cuenta como empujon) y se
// les suelta al llegar o a los NAT_PUSH s.
// ---------------------------------------------------------------- P9 rush
// Emboscada al 35 % del mapa con los bots armados; al empezar el ataque corren sin parar hasta el
// refugio de salida (CommandABot cada 2 s). Mide si el mod lo detecta (Rushed), la horda (comunes
// nuevos en los 25 s siguientes, con el director en marcha; sin Witch ni Tank, que apartan a los
// soldados) y la emboscada del refugio: a que
// distancia del grupo aparece y ataca, si ataca antes de que entren y cuantos tienen la puerta a
// tiro. Los bots se curan; al llegar tres (a 400 u del centro del refugio) se les devuelve al 35 % antes
// de que cierren la puerta.
RUSH_MAX <- 200.0;

function FSBRush(reps)
{
	local fs = ::FallenSquad, areas = {}, best = null, bf = -1.0;
	NavMesh.GetAllAreas(areas);
	foreach (a in areas)
	{
		if (!a.HasSpawnAttributes(fs.NAV_CHECKPOINT)) continue;
		local f = GetFlowPercentForPosition(a.GetCenter(), false);
		if (f > bf) { bf = f; best = a; }
	}
	if (best == null || bf < 80)
	{
		FSBWarn("rush: no hay refugio de salida (final de campana?)");
		::FSB.test = "rush";
		FSBOut("rush_detectado", -1);
		return FSBDone();
	}
	::FSB.heal = true;
	::FSB.noStray = false;
	::FSB.noBoss = true;
	Convars.SetValue("sb_stop", 0);
	local guns = ["smg", "pumpshotgun", "smg_silenced", "shotgun_chrome"];
	foreach (i, b in FSBBots()) b.GiveItem(guns[i % 4]);
	::FSB.U <- { reps = reps, end = best.GetCenter(), endFlow = bf, step = "nuevo", t = 0.0, run = 0.0, order = 0.0,
		rushAt = -1.0, commons = 0, most = 0, finalDist = -1.0, strikeDist = -1.0, struck = false, door = -1.0, inside = false, fell = false };
	FSBStart("rush", FSBRushTick);
}

function FSBCommons()
{
	local fs = ::FallenSquad, n = 0, z = null;
	while (z = Entities.FindByClassname(z, "infected"))
		if (!fs.IsUnit(z)) n++;
	return n;
}

function FSBRushTick()
{
	local fs = ::FallenSquad, U = ::FSB.U, now = Time(), bots = FSBBots();
	if (U.step == "nuevo")
	{
		FSBClear();
		local c = FSBArea(35);
		if (c == null) { FSBWarn("rush: no hay zona en el 35 % del mapa"); return FSBDone(); }
		FSBGather(c);
		fs.ForceAmbush();
		if ("finalAt" in ::FSB) delete ::FSB.finalAt;
		U.step = "aparecen"; U.t = now; U.rushAt = -1.0; U.commons = 0; U.most = 0; U.finalDist = -1.0;
		U.strikeDist = -1.0; U.struck = false; U.door = -1.0; U.inside = false; U.fell = false;
		return;
	}
	if (U.step == "aparecen")
	{
		// Todos en el mapa, o 8 s de ataque aunque alguno no encuentre sitio para aparecer.
		if (fs.StrikeAt > 0.0 && now >= fs.StrikeAt + (fs.Queue.len() == 0 ? 3.0 : 8.0) && FSBSquad().len() > 0)
		{
			U.step = "corren"; U.run = now; U.order = 0.0;
			fs.FinalNotBefore = now;		// FSBClear la aparta: aqui se mide
		}
		else if (now - U.t > 45.0)
		{
			FSBWarn("rush: la emboscada no llego a atacar en 45 s");
			return FSBRushNext();
		}
		return;
	}
	// Corren hacia el refugio sin pararse a pelear.
	if (now >= U.order)
	{
		U.order = now + 2.0;
		foreach (b in bots) CommandABot({ cmd = 1, pos = U.end, bot = b });
	}
	local door = fs.DoorOut != null ? fs.DoorOut : U.end, near = 1e9, there = 0;
	foreach (b in bots)
	{
		local d = (b.GetOrigin() - door).Length();
		if (d < near) near = d;
		if ((b.GetOrigin() - U.end).Length() < 400) there++;		// el recorrido da saltos cerca del final
	}
	local home = there > 0 && there >= (bots.len() < 3 ? bots.len() : 3);	// el grupo, no uno adelantado
	if (U.rushAt < 0 && fs.Rushed) { U.rushAt = now; U.commons = FSBCommons(); U.most = U.commons; }
	// Tras una baja la primera emboscada ya se retira (o ha caido entera) antes de que el grupo pase:
	// no queda nadie a quien dejar atras y el rush no aplica.
	if (U.rushAt < 0 && !U.fell && fs.Deaths > 0 && fs.Queue.len() == 0 && FSBFirstLeft() == 0) U.fell = true;
	if (U.rushAt >= 0 && now - U.rushAt < 25.0) { local n = FSBCommons(); if (n > U.most) U.most = n; }
	if (U.finalDist < 0 && "finalAt" in ::FSB) U.finalDist = near;
	// La del refugio ataca: StrikeAt ya pasado con soldados del refugio en el mapa.
	if (!U.struck && "finalAt" in ::FSB && now >= fs.StrikeAt)
	{
		local mine = [];
		foreach (u in FSBSquad()) if (u.atRefuge) mine.append(u);
		if (mine.len() > 0)
		{
			U.struck = true;
			U.strikeDist = near;
			local sees = 0;
			foreach (u in mine) if (!fs.WallAt(u.ent.GetOrigin(), door)) sees++;
			U.door = 100.0 * sees / mine.len();
			FSBOut("final_soldados", mine.len());
		}
	}
	if (home || now - U.run > RUSH_MAX)
	{
		FSBOut("rush_detectado", U.rushAt >= 0 ? 1 : U.fell ? -1 : 0);
		FSBOut("rush_s", U.rushAt >= 0 ? U.rushAt - U.run : -1.0);
		FSBOut("horda_comunes", U.rushAt >= 0 ? U.most - U.commons : -1);
		FSBOut("final_aparece_a_u", U.finalDist);
		FSBOut("final_ataca_a_u", U.strikeDist);
		FSBOut("final_ataca_antes", U.struck ? 1 : 0);
		FSBOut("puerta_a_tiro_pct", U.door);
		FSBOut("llegan_s", home ? now - U.run : -1.0);
		if (U.rushAt < 0 && U.fell) printl("FSB rush: no aplica, la emboscada se retiro tras una baja antes de que pasara el grupo");
		else if (U.rushAt < 0) FSBWarn("rush: sin detectar; " + FSBRushState(bots));
		if (!home)
		{
			local at = [];
			foreach (b in bots) { local o = b.GetOrigin(); at.append(format("%.0f", GetFlowPercentForPosition(o, false)) + " %" + format(" (%.0f %.0f %.0f)", o.x, o.y, o.z)); }
			FSBWarn("rush: los bots no llegaron al refugio en " + RUSH_MAX.tointeger() + " s; bots en " + FSBJoin(at));
		}
		return FSBRushNext();
	}
}

// Soldados de la primera emboscada que aun pelean en ella: los que cuenta CheckRush.
function FSBFirstLeft()
{
	local n = 0;
	foreach (u in FSBSquad()) if (!u.atRefuge && u.state != "retreat") n++;
	return n;
}

// Por que no salto el rush: flujo del penultimo bot (el que cuenta, ver CheckRush) y de cada soldado.
function FSBRushState(bots)
{
	local fs = ::FallenSquad, flows = [], out = [];
	foreach (b in bots) flows.append(GetFlowPercentForPosition(b.GetOrigin(), false));
	flows.sort();
	local last = flows.len() ? flows[flows.len() >= 3 ? 1 : 0] : -1.0;
	foreach (u in FSBSquad())
	{
		local o = u.ent.GetOrigin(), near = 1e9;
		foreach (b in bots) { local d = (b.GetOrigin() - o).Length(); if (d < near) near = d; }
		out.append(format("#%d %s%s %.0f", u.id, u.state, u.atRefuge ? " (refugio)" : "", GetFlowPercentForPosition(o, false)) + " %" + format(" a %.0f u", near));
	}
	return format("penultimo bot al %.0f", last) + " %" + format(", bajas %d, dejados atras %d; ", fs.Deaths, fs.LeftCount) + (out.len() ? FSBJoin(out) : "sin soldados en el mapa");
}

function FSBJoin(list)
{
	local s = "";
	foreach (i, x in list) s += (i ? ", " : "") + x;
	return s;
}

function FSBRushNext()
{
	local U = ::FSB.U;
	foreach (b in FSBBots()) CommandABot({ cmd = 3, bot = b });
	FSBClear();
	local c = FSBArea(35);
	if (c != null) FSBGather(c);		// fuera del refugio antes de que cierren la puerta
	U.step = "nuevo";
	if (++::FSB.rep > U.reps) return FSBDone();
}

NAT_STALL <- 25.0;
NAT_PUSH <- 20.0;

function FSBNatural(minutes)
{
	// El flujo de cada zona se calcula aqui, una vez: en cada empujon costaba 30-50 ms.
	local fs = ::FallenSquad, areas = {}, best = null, bf = -1.0, spots = [];
	NavMesh.GetAllAreas(areas);
	foreach (a in areas)
	{
		local c = a.GetCenter(), f = GetFlowPercentForPosition(c, false);
		if (!a.HasSpawnAttributes(fs.NAV_CHECKPOINT)) { spots.append({ c = c, f = f }); continue; }
		if (f > bf) { bf = f; best = a; }
	}
	if (best == null || bf < 80)
	{
		FSBWarn("natural: no hay refugio de salida (final de campana?)");
		::FSB.test = "natural";
		FSBOut("llegan", -1);
		return FSBDone();
	}
	::FSB.heal = false;
	::FSB.noStray = false;
	Convars.SetValue("sb_stop", 0);
	::FSB.N <- { end = best, endFlow = bf, t0 = Time(), max = minutes * 60.0, seen = {}, gone = { killed = 0, left = 0 },
		idle = 0.0, idleMax = 0.0, streak = 0.0, held = 0.0, dead = {}, incap = {}, incaps = 0, spawned = 0,
		lead = -1.0, leadAt = Time(), pushes = 0, pushTo = null, pushEnd = 0.0, spots = spots };
	::FSB.ambushes = 0;
	FSBStart("natural", FSBNaturalTick);
}

function FSBNaturalTick()
{
	local fs = ::FallenSquad, N = ::FSB.N, now = Time(), dt = ::FSB.dt;
	// Soldados: los que aparecen y como se van.
	local present = {};
	foreach (u in fs.Units)
		if (u.index >= 0)
		{
			present[u.id] <- true;
			if (!(u.id in N.seen)) { N.seen[u.id] <- u; N.spawned++; }
		}
	foreach (id, u in N.seen)
		if (!(id in present) && !("counted" in u))
		{
			u.counted <- true;
			if (u.died) N.gone.killed++;
			else N.gone.left++;
		}
	local fighting = false;
	foreach (u in fs.Units)
	{
		if (u.index < 0 || !u.ent.IsValid()) continue;
		local shot = u.id in ::FSB.lastShot ? ::FSB.lastShot[u.id] : -99.0;
		if (u.visible || now - u.hurtAt < 10.0 || now - shot < 10.0 || now < fs.StrikeTime(u)) fighting = true;
	}
	if ("camp" in N) FSBSniperTick(now, dt);
	// Especiales bloqueados sin que nadie este combatiendo.
	if (Convars.GetFloat("director_no_specials").tointeger() == 2)
	{
		N.held += dt;
		if (!fighting) { N.idle += dt; N.streak += dt; if (N.streak > N.idleMax) N.idleMax = N.streak; }
		else N.streak = 0.0;
	}
	else N.streak = 0.0;
	// Bots.
	local bots = [], p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (FSBSurv(p) && IsPlayerABot(p))
		{
			local k = p.GetEntityIndex();
			if (p.IsDead()) { N.dead[k] <- true; continue; }
			bots.append(p);
			local inc = p.IsIncapacitated();
			if (inc && !((k in N.incap) && N.incap[k])) N.incaps++;
			N.incap[k] <- inc;
		}
	local home = 0, lead = -1.0, leader = null;
	foreach (b in bots)
	{
		local f = GetFlowPercentForPosition(b.GetOrigin(), false);
		if (f >= N.endFlow - 3.0) home++;
		if (f > lead) { lead = f; leader = b; }
	}
	if ("camp" in N) FSBCampGuide(bots, lead, leader, fighting, now);
	else FSBNaturalPush(bots, lead, leader, fighting, now);
	local arrived = bots.len() > 0 && home == bots.len(), over = now - N.t0 > N.max;
	if ("camp" in N)
	{
		// Campana: llega cuando el juego cambia de mapa o gana el final (eventos); dentro del refugio
		// sin que nadie cierre, la prueba cierra la puerta y espera el cambio de mapa (30 s).
		if (arrived)
		{
			if (N.homeSince == 0.0) N.homeSince = now;
			if (N.doorAt == 0.0 && now - N.homeSince > CAMP_DOOR) { N.doorAt = now; FSBCloseExit(); }
			if (N.doorAt > 0.0 && now - N.doorAt > 30.0) N.end_ = "llegan";
		}
		else N.homeSince = 0.0;
		// Todos en el suelo (o muertos) es perder la partida: el juego reinicia la ronda unos segundos
		// despues, sin cargar el mapa, y la prueba ya no seguiria. Los datos se escriben en este repaso.
		local up = 0;
		foreach (b in bots) if (!b.IsIncapacitated() && !b.IsHangingFromLedge()) up++;
		if (up == 0 && N.end_ == null) N.end_ = "caen";
		arrived = N.end_ == "llegan";
		if (N.end_ == null && !over) return;
	}
	if (arrived || bots.len() == 0 || over || ("camp" in N))
	{
		local hp = 0, left = 0;
		foreach (b in bots) hp += b.GetHealth() + b.GetHealthBuffer().tointeger();
		foreach (u in fs.Units) if (u.index >= 0 && u.ent.IsValid()) left++;
		FSBOut("llegan", arrived ? 1 : 0);
		FSBOut("minutos", (now - N.t0) / 60.0);
		FSBOut("emboscadas", ::FSB.ambushes);
		FSBOut("soldados", N.spawned);
		FSBOut("soldados_muertos", N.gone.killed);
		FSBOut("soldados_retirados", N.gone.left);
		FSBOut("soldados_al_final", left);
		FSBOut("especiales_bloqueados_s", N.held);
		FSBOut("bloqueo_sin_combate_s", N.idle);
		FSBOut("bloqueo_sin_combate_max_s", N.idleMax);
		FSBOut("bots_muertos", N.dead.len());
		FSBOut("bots_incapacitados", N.incaps);
		FSBOut("vida_bots_final", hp);
		FSBOut("empujones", N.pushes);
		if ("camp" in N)
		{
			FSBOut("caen_todos", N.end_ == "caen" ? 1 : 0);
			FSBOut("dano_recibido_bots", N.hurt);
			if (N.hurt > 0)
				FSBOut("dano_escuadron_pct", 100.0 * N.hurtSquad / N.hurt);
			FSBOut("botones", N.buttons);
			FSBOut("bots_vivos", bots.len());
			FSBOut("left4bots", N.l4b ? 1 : 0);
			FSBOut("guiados_pct", 100.0 * N.guided / (now - N.t0 > 1.0 ? now - N.t0 : 1.0));
			FSBCampanaRoles();
		}
		if (over) FSBWarn(::FSB.test + ": los bots no llegaron en " + (N.max / 60).tointeger() + " min");
		foreach (b in bots) CommandABot({ cmd = 3, bot = b });
		FSBDone();
	}
}

// Empuja a los bots si llevan NAT_STALL s sin avanzar (y nadie combate): a una zona entre un 4 y un
// 10 % mas adelante, la mas cercana al que va primero, o al refugio si ya estan cerca.
function FSBNaturalPush(bots, lead, leader, fighting, now)
{
	local N = ::FSB.N;
	if (lead >= N.lead + 1.0) { N.lead = lead; N.leadAt = now; }
	if (N.pushTo != null)
	{
		local near = leader != null && (leader.GetOrigin() - N.pushTo).Length() < 150;
		if (near || fighting || now > N.pushEnd)
		{
			foreach (b in bots) CommandABot({ cmd = 3, bot = b });
			N.pushTo = null;
			N.leadAt = now;
		}
		return;
	}
	if (fighting || leader == null || now - N.leadAt < NAT_STALL)
		return;
	if (("camp" in N) && FSBPressNear(leader)) { N.leadAt = now; return; }
	local to = null;
	if (lead >= N.endFlow - 12.0)
		to = N.end.GetCenter();
	else
	{
		local bd = 1e9, here = leader.GetOrigin();
		foreach (s in N.spots)
		{
			if (s.f < lead + 4.0 || s.f > lead + 10.0) continue;
			local d = (s.c - here).Length();
			if (d < bd) { bd = d; to = s.c; }
		}
	}
	if (to == null) { N.leadAt = now; return; }
	foreach (b in bots) CommandABot({ cmd = 1, pos = to, bot = b });
	N.pushTo = to;
	N.pushEnd = now + NAT_PUSH;
	N.pushes++;
	printl(format("FSB EMPUJON %d con el primero en el %.0f", N.pushes, lead) + "% del recorrido");
}

// ---------------------------------------------------------------- campana

// Campana: los bots juegan la campana mapa a mapa con el director normal; bateria.py encadena los
// mapas (el cambio de mapa del juego si llegan al refugio; si caen los cuatro, carga el siguiente).
// Mantiene los empujones de natural y, atascados junto a un evento (ascensor, generador, alarma,
// montana rusa), pulsa el boton por ellos. Con todos dentro del refugio, si nadie cierra la puerta
// en CAMP_DOOR s, la cierra la prueba. Cada mapa se juega una vez (repeticion 1).
CAMP_DOOR <- 8.0;
CAMP_BUTTON_RANGE <- 700;

function FSBRoleRec(role)
{
	if (!("C" in ::FSB) || ::FSB.C == null) ::FSB.C <- {};
	if (!(role in ::FSB.C))
		::FSB.C[role] <- { shots = 0, aim = 0.0, moving = 0, rifleMoving = 0, out = array(::FallenSquad.SHOT_OUTCOMES.len(), 0), dealt = 0, hits = 0 };
	return ::FSB.C[role];
}

function FSBCampana(minutes, attempt)
{
	local fs = ::FallenSquad, areas = {}, best = null, bf = -1.0, spots = [];
	NavMesh.GetAllAreas(areas);
	foreach (a in areas)
	{
		local c = a.GetCenter(), f = GetFlowPercentForPosition(c, false);
		if (!a.HasSpawnAttributes(fs.NAV_CHECKPOINT)) { spots.append({ c = c, f = f }); continue; }
		if (f > bf) { bf = f; best = a; }
	}
	::FSB.heal = false;
	::FSB.noStray = false;
	::FSB.C <- {};
	::FSB.S <- { life = 0.0, state = {}, why = {} };
	Convars.SetValue("sb_stop", 0);
	// Sin refugio de salida es el final: termina al ganar (finale_win) o al caer todos.
	local finale = best == null || bf < 80;
	::FSB.N <- { end = best, endFlow = finale ? 101.0 : bf, finale = finale, t0 = Time(), max = minutes * 60.0, seen = {},
		gone = { killed = 0, left = 0 }, idle = 0.0, idleMax = 0.0, streak = 0.0, held = 0.0, dead = {}, incap = {}, incaps = 0,
		spawned = 0, lead = -1.0, leadAt = Time(), pushes = 0, pushTo = null, pushEnd = 0.0, spots = spots, camp = true,
		buttons = 0, pressed = {}, homeSince = 0.0, doorAt = 0.0, end_ = null, finaleOn = false, hurt = 0, hurtSquad = 0,
		hp = {}, hurtAt = -99.0, calmSince = Time(), legEnd = 0.0, guided = 0.0,
		l4b = FSL4B() && ::Left4Bots.Settings.automation != 0 };
	::FSB.ambushes = 0;
	FSBStart("campana", FSBNaturalTick);
	::FSB.rep = attempt;
	printl("FSB CAMPANA " + Director.GetMapName() + " intento " + attempt + (finale ? " (final)" : "")
		+ (::FSB.N.l4b ? "; guia Left 4 Bots 2" : "; guia la prueba"));
}

// Guia: sin humanos, los bots no avanzan (esperan a alguien a quien seguir). Sin peligro durante
// CAMP_CALM s, se les manda a un punto un 2-5 % del recorrido mas adelante (el mas cercano al que va
// primero; cerca del final, al refugio) y, al llegar, al siguiente. Con peligro (un bot herido hace
// menos de CAMP_CALM s, un especial o una Witch a menos de 900 u, 3 comunes a menos de 350 u del
// primero o el escuadron combatiendo) se les suelta: con la orden de moverse no se defienden. En el
// final no se les guia (defienden). Si en NAT_STALL s no avanza el primero, pulsa un boton cercano.
CAMP_CALM <- 3.0;
CAMP_LEG <- 15.0;
// Con Left 4 Bots 2, su automatizacion guia el mapa (trae guion para cada mapa de las campanas
// oficiales: botones, eventos y final). La prueba solo saca a los bots del refugio de salida (la
// automatizacion empieza cuando sale el primero) y, si en CAMP_L4B_STALL s no avanza el primero,
// vuelve a guiarlos un tramo y busca un boton.
CAMP_L4B_START <- 4.0;		// % del recorrido
CAMP_L4B_STALL <- 90.0;

function FSBCampDanger(bots, leader, fighting, now)
{
	local N = ::FSB.N;
	foreach (b in bots)
	{
		local k = b.GetEntityIndex(), hp = b.GetHealth() + b.GetHealthBuffer().tointeger();
		if ((k in N.hp) && hp < N.hp[k]) N.hurtAt = now;
		N.hp[k] <- hp;
	}
	if (fighting || now - N.hurtAt < CAMP_CALM || leader == null) return true;
	local p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (!p.IsSurvivor() && !p.IsDead() && p.GetZombieType() >= 1 && p.GetZombieType() <= 8)
			foreach (b in bots)
				if ((p.GetOrigin() - b.GetOrigin()).Length() < 900) return true;
	local w = null;
	while (w = Entities.FindByClassname(w, "witch"))
		foreach (b in bots)
			if ((w.GetOrigin() - b.GetOrigin()).Length() < 900) return true;
	local z = null, near = 0;
	while (z = Entities.FindByClassnameWithin(z, "infected", leader.GetOrigin(), 350))
		if (!::FallenSquad.IsUnit(z) && z.GetHealth() > 0 && ++near >= 3) return true;
	return false;
}

function FSBCampRelease(bots)
{
	local N = ::FSB.N;
	if (N.pushTo == null) return;
	foreach (b in bots) CommandABot({ cmd = 3, bot = b });
	N.pushTo = null;
}

function FSBCampGuide(bots, lead, leader, fighting, now)
{
	local N = ::FSB.N;
	if (lead >= N.lead + 1.0) { N.lead = lead; N.leadAt = now; }
	if (N.finaleOn || leader == null) return FSBCampRelease(bots);
	if (N.l4b && lead >= CAMP_L4B_START && now - N.leadAt < CAMP_L4B_STALL) return FSBCampRelease(bots);
	if (FSBCampDanger(bots, leader, fighting, now))
	{
		N.calmSince = now;
		return FSBCampRelease(bots);
	}
	if (N.pushTo != null)
	{
		N.guided += ::FSB.dt;
		local there = (leader.GetOrigin() - N.pushTo).Length() < 150;
		if (!there && now < N.legEnd) return;
		FSBCampRelease(bots);
	}
	if (now - N.calmSince < CAMP_CALM) return;
	// Atascados (ni guiandolos avanzan): un evento con boton cerca.
	if (now - N.leadAt > NAT_STALL && FSBPressNear(leader)) { N.leadAt = now; return; }
	local to = null;
	if (lead >= N.endFlow - 8.0 && N.end != null)
		to = N.end.GetCenter();
	else
	{
		local bd = 1e9, here = leader.GetOrigin();
		foreach (s in N.spots)
		{
			if (s.f < lead + 2.0 || s.f > lead + 5.0) continue;
			local d = (s.c - here).Length();
			if (d < bd) { bd = d; to = s.c; }
		}
	}
	if (to == null) return;
	foreach (b in bots) CommandABot({ cmd = 1, pos = to, bot = b });
	N.pushTo = to;
	N.legEnd = now + CAMP_LEG;
	N.pushes++;
}

// Pulsa el boton de un evento cerca del que va primero (uno que no haya pulsado ya y no este
// bloqueado). true si ha pulsado alguno.
function FSBPressNear(leader)
{
	local N = ::FSB.N, here = leader.GetOrigin();
	foreach (cls in ["func_button", "func_button_timed", "trigger_finale", "func_elevator"])
	{
		local e = null;
		while (e = Entities.FindByClassnameWithin(e, cls, here, CAMP_BUTTON_RANGE))
		{
			local k = e.GetEntityIndex();
			if (k in N.pressed) continue;
			if (NetProps.HasProp(e, "m_bLocked") && NetProps.GetPropInt(e, "m_bLocked") != 0) continue;
			N.pressed[k] <- true;
			// Con el bot como quien lo usa (algunos eventos miran quien pulsa).
			local input = cls == "trigger_finale" ? "ForceFinaleStart" : cls == "func_button" ? "Press" : "Use";
			DoEntFire("!self", input, "", 0.0, leader, e);
			N.buttons++;
			printl(format("FSB BOTON %s '%s' a %.0f u del primero", cls, e.GetName(), (e.GetOrigin() - here).Length()));
			return true;
		}
	}
	return false;
}

// Cierra las puertas del refugio de salida (los bots no siempre la cierran).
function FSBCloseExit()
{
	local N = ::FSB.N, e = null, n = 0;
	if (N.end == null) return;
	while (e = Entities.FindByClassnameWithin(e, "prop_door_rotating_checkpoint", N.end.GetCenter(), 900))
	{
		DoEntFire("!self", "Close", "", 0.0, null, e);
		n++;
	}
	printl("FSB PUERTA REFUGIO cerrada por la prueba (" + n + ")");
}

// Datos del combate de cada papel en el mapa.
// Campana: en que se le va el tiempo al francotirador. Cada repaso suma dt a su estado (con el
// nido: el de aparicion, camino de otro o ya en el; "espera" antes del ataque) y al motivo por el que no dispara
// (FSBWhyIdle). FSBCampanaRoles lo escribe en una linea FSB FRANCO.
function FSBSniperTick(now, dt)
{
	local fs = ::FallenSquad, S = ::FSB.S;
	foreach (u in fs.Units)
	{
		if (u.index < 0 || u.died || !u.ent.IsValid() || !("sniper" in fs.Roles[u.role])) continue;
		S.life += dt;
		local st = now < fs.StrikeTime(u) ? "espera" : u.state;
		if (u.planted)
			st += "/nido_inicial";
		else if (u.kneel)
			st += "/arrodillado";
		else if (u.nest != null && u.spot == u.nest)
			st += fs.Arrived(u) ? "/en_nido" : "/camino_nido";
		S.state[st] <- (st in S.state ? S.state[st] : 0.0) + dt;
		local why = FSBWhyIdle(u, now);
		S.why[why] <- (why in S.why ? S.why[why] : 0.0) + dt;
	}
}

function FSBSniperLine()
{
	local S = ::FSB.S;
	if (S.life <= 0.0) return;
	// En % del tiempo vivo, sin el signo: la consola del juego lo escribe doble.
	local line = format("FSB FRANCO vivo=%.0f s; estado (pct):", S.life);
	foreach (k, v in S.state) line += " " + k + "=" + format("%.0f", 100.0 * v / S.life);
	line += "; motivo (pct):";
	foreach (k, v in S.why) line += " " + k + "=" + format("%.0f", 100.0 * v / S.life);
	printl(line);
}

function FSBCampanaRoles()
{
	local fs = ::FallenSquad;
	FSBSniperLine();
	foreach (role, r in ::FSB.C)
	{
		FSBOut("dano_" + role, r.dealt);
		FSBOut("disparos_" + role, r.shots);
		if (r.shots > 0)
		{
			FSBOut("impactos_pct_" + role, 100.0 * r.out[5] / r.shots);
			FSBOut("punteria_pct_" + role, 100.0 * r.aim / r.shots);
			FSBOut("en_marcha_pct_" + role, 100.0 * r.moving / r.shots);
			if (role == "francotirador")
				FSBOut("en_marcha_rifle_pct_" + role, 100.0 * r.rifleMoving / r.shots);
		}
		local outs = "";
		foreach (i, name in fs.SHOT_OUTCOMES) outs += ";" + name + "=" + r.out[i];
		printl("FSB TIROS;" + role + outs);
	}
}

printl("FSB CARGADO");
