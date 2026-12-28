// Medicion del dano que hacen los soldados y de lo que aguantan contra los cuatro bots.
// medir_dano.py (y bateria.py) la copia a left4dead2\scripts\vscripts como fs_medir.nut, junto con
// fs_medir_cola.nut, y las borra al terminar. Ver docs/desarrollo.md.
//   fijo: bots quietos que no responden (sb_stop 1); el soldado aparece a 520-850 u, a la vista.
//   duelo: bots activos contra soldados que aparecen a la vista y atacan ya.
//   escuadra: bots activos contra soldados que aparecen ocultos, con el ataque preparado como
//   en una emboscada (20 s de plazo, como SpawnQueued en el refugio).
// Los bots tienen municion infinita y se curan solos: es el peor caso para los soldados.
// Cada soldado medido escribe una linea "FSM DATO;..." que leen medir_dano.py y bateria.py.

if (!("FSM" in getroottable()))
	::FSM <- { on = false, test = null, queue = [], center = null, recs = [], start = 0.0, n = 0, tries = 0, done = true };
if (!("pending" in ::FSM))
{
	::FSM.pending <- [];
	::FSM.nextSpawn <- 0.0;
}

// Los ganchos van dentro de ::FallenSquad: la tabla raiz sobrevive a un reinicio del mapa,
// pero ::FallenSquad y los manejadores de eventos no.
if (!("fsmHooked" in ::FallenSquad))
{
	::FallenSquad.fsmHooked <- true;
	::FallenSquad.fsmSurvivors <- ::FallenSquad.Survivors;
	::FSM.on = false;
	::FSM.test = null;
	::FSMEvents <- {
		function OnGameEvent_player_hurt(params)
		{
			local r = ::FSMRec(("attackerentid" in params) ? params.attackerentid : -1);
			if (r == null) return;
			r.dealt += params.dmg_health;
			r.hits++;
		}
		function OnGameEvent_infected_hurt(params)
		{
			local r = ::FSMRec(params.entityid);
			if (r == null || r.death != null) return;
			r.raw += params.amount;
		}
	};
	__CollectEventCallbacks(::FSMEvents, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);
	::FSMOrigShoot <- ::FallenSquad.Shoot;
	::FallenSquad.Shoot <- function(u)
	{
		local rec = null;
		foreach (r in ::FSM.recs)
			if (r.ent == u.ent)
			{
				rec = r;
				r.shots++;
				if (r.first < 0) r.first = Time() - ::FSM.start;
			}
		u.shotOut <- -1;
		if (rec != null && ::FallenSquad.Suppressing(u)) rec.suppress++;
		// Con que punteria dispara (AimProgress, 0-1) y si se mueve.
		if (rec != null)
		{
			local k = ::FallenSquad.AimProgress(u);
			rec.aim += k > 1.0 ? 1.0 : k < 0.0 ? 0.0 : k;
			if (u.moving) rec.moving++;
		}
		::FSMOrigShoot.call(this, u);
		// Como acabo el disparo (ver SHOT_OUTCOMES) y a que distancia estaba el objetivo.
		if (rec != null && u.shotOut >= 0)
		{
			rec.out[u.shotOut]++;
			if (u.target != null && u.target.IsValid())
			{
				rec.dist += (u.target.GetOrigin() - u.ent.GetOrigin()).Length();
				rec.aimed++;
			}
		}
	}
}

function FSMRec(idx)
{
	if (!::FSM.on) return null;
	foreach (r in ::FSM.recs)
		if (r.idx == idx) return r;
	return null;
}

function FSMBots()
{
	local list = [];
	local p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (p.IsSurvivor() && !p.IsDead() && IsPlayerABot(p))
			list.append(p);
	return list;
}

// Prepara la zona: la mas cercana al punto pct (0-100) del recorrido del mapa, con sitio para
// los cuatro bots. Los soldados solo ven a los bots (el jugador esta de espectador).
// Left 4 Bots 2: su automatizacion se lleva a los bots de la zona; se apaga mientras dura la medicion.
// (Las mismas funciones que en bateria.nut, por si se usa sola.)
if (!("FSL4BPause" in getroottable()))
{
	::FSL4B <- function() { return ("Left4Bots" in getroottable()) && ("Settings" in ::Left4Bots) && ("Automation" in ::Left4Bots); }
	::FSL4BPause <- function(on)
	{
		if (!::FSL4B()) return;
		local l = ::Left4Bots;
		if (on)
		{
			if (!("fsAuto" in l)) l.fsAuto <- l.Settings.automation;
			l.Settings.automation = 0;
			try { l.Automation.StopTasks(); } catch (e) {}
			local p = null;
			while (p = Entities.FindByClassname(p, "player"))
				if (p.IsSurvivor() && IsPlayerABot(p))
				{
					local sc = p.GetScriptScope();
					if (sc != null && ("BotCancelAll" in sc)) try { sc.BotCancelAll(); } catch (e) {}
				}
			printl("FSM L4B automatizacion apagada");
		}
		else if ("fsAuto" in l)
		{
			l.Settings.automation = l.fsAuto;
			delete l.fsAuto;
		}
	}
}

function FSMSetup(pct)
{
	local fs = ::FallenSquad;
	FSL4BPause(true);
	::FSM.center = null;
	fs.Survivors <- function() { return ::FSMBots(); }
	fs.First.clear();
	fs.Final.clear();
	fs.Queue.clear();
	local areas = {};
	NavMesh.GetAllAreas(areas);
	local best = null, bd = 1e9;
	foreach (a in areas)
	{
		if (a.GetSizeX() < 150 || a.GetSizeY() < 150 || a.HasSpawnAttributes(fs.NAV_CHECKPOINT)) continue;
		local d = fabs(GetFlowPercentForPosition(a.GetCenter(), false) - pct);
		if (d < bd) { bd = d; best = a; }
	}
	if (best == null) { printl("FSM ERROR no hay zona en el " + pct + " % del mapa"); return; }
	if (FSMBots().len() == 0) { printl("FSM ERROR no hay bots: el jugador debe estar de espectador con sb_all_bot_game 1"); return; }
	::FSM.center = best.GetCenter();
	local guns = ["smg", "pumpshotgun", "smg_silenced", "shotgun_chrome"];
	foreach (i, b in FSMBots())
	{
		b.GiveItem(guns[i % 4]);
		b.SetHealth(100);
	}
	FSMGather();
	Convars.SetValue("sv_infinite_ammo", 1);
	local e = Entities.FindByName(null, "fs_medir");
	if (e == null)
	{
		e = SpawnEntityFromTable("info_target", { targetname = "fs_medir" });
		e.ValidateScriptScope();
		e.GetScriptScope().Think <- function() { ::FSMTick(); return 0.25; };
		AddThinkToEnt(e, "Think");
	}
	printl("FSM ZONA " + ::FSM.center.ToKVString() + " con " + FSMBots().len() + " bots");
}

// Sin devolver (::FSM.follow, bateria --sin-devolver): la zona va a donde esten los bots, en vez
// de llevarlos a ella, y la emboscada se prepara alli.
function FSMFollow()
{
	local bots = FSMBots(), sum = Vector(0, 0, 0);
	if (bots.len() == 0) return;
	foreach (b in bots) sum = sum + b.GetOrigin();
	local mid = sum * (1.0 / bots.len());
	local a = NavMesh.GetNearestNavArea(mid, 400, false, true);
	::FSM.center = a != null ? a.GetCenter() : bots[0].GetOrigin();
	printl("FSM ZONA " + ::FSM.center.ToKVString() + " (sigue a los bots)");
}

function FSMGather()
{
	local offs = [Vector(0, 0, 0), Vector(70, 0, 0), Vector(35, 60, 0), Vector(-35, 60, 0)];
	foreach (i, b in FSMBots())
	{
		b.SetOrigin(::FSM.center + offs[i % 4] + Vector(0, 0, 8));
		b.SetVelocity(Vector(0, 0, 0));
	}
}

// list: [{ mode = "fijo" | "duelo" | "escuadra", soldiers = [[rol, arma], ...], len = segundos }, ...]
// Con stagger = s en una prueba, sus soldados aparecen uno cada s segundos en vez de todos a la vez.
function FSMRun(list)
{
	local fs = ::FallenSquad;
	if (::FSM.center == null) { printl("FSM ERROR la zona no esta preparada (FSMSetup)"); printl("FSM FIN"); return; }
	foreach (t in list)
		foreach (g in t.soldiers)
			if (!(g[0] in fs.Roles) || !(g[1] in fs.Weapons))
			{
				printl("FSM ERROR rol o arma desconocida: " + g[0] + "/" + g[1]);
				printl("FSM FIN");
				return;
			}
	::FSM.queue = list;
	::FSM.n = 0;
	::FSM.done = false;
	printl("FSM COLA " + list.len() + " pruebas");
}

// Sitios a 520-850 u del centro: a la vista de los bots o, si hidden, tapados.
function FSMSpots(n, hidden)
{
	local fs = ::FallenSquad, c = ::FSM.center, list = [], cands = [];
	foreach (a in fs.AreasAround(c, 900, 400))
	{
		local pos = a.GetCenter(), d = (pos - c).Length2D();
		if (d < 520 || d > 850) continue;
		local t = { start = pos + Vector(0, 0, 60), end = c + Vector(0, 0, 44), mask = fs.MASK_OPAQUE };
		TraceLine(t);
		if (t.hit == hidden) cands.append(pos);
	}
	for (local k = 0; k < 60 && list.len() < n && cands.len() > 0; k++)
	{
		local p = cands[RandomInt(0, cands.len() - 1)], ok = true;
		foreach (q in list) if ((q - p).Length() < 200) ok = false;
		if (ok) list.append(p);
	}
	return list;
}

function FSMStart(t)
{
	local fs = ::FallenSquad;
	Convars.SetValue("sb_stop", t.mode == "fijo" ? 1 : 0);
	if (("follow" in ::FSM) && ::FSM.follow) FSMFollow();
	else FSMGather();
	local spots = FSMSpots(t.soldiers.len(), t.mode == "escuadra");
	if (spots.len() < t.soldiers.len())
		return false;
	// Armas sueltas de pruebas anteriores: que nadie las recoja.
	local w = null, loose = [];
	while (w = Entities.FindInSphere(w, ::FSM.center, 2000))
		if (fs.IsFreeWeapon(w) && w.GetClassname().find("_spawn") == null) loose.append(w);
	foreach (x in loose) x.Kill();
	::FSM.recs = [];
	::FSM.pending = [];
	foreach (i, g in t.soldiers)
		::FSM.pending.append({ pos = spots[i], g = g });
	// Escalonados, el primero sale en el repaso siguiente: este ya carga con buscar los sitios.
	::FSM.nextSpawn = "stagger" in t ? Time() + t.stagger : 0.0;
	FSMSpawnDue(t);
	fs.Heat.clear();
	fs.StrikeAt = t.mode == "escuadra" ? Time() + 20.0 : 0.0;
	::FSM.n++;
	::FSM.test = t;
	::FSM.start = Time();
	::FSM.on = true;
	printl("FSM PRUEBA " + ::FSM.n + " " + t.mode + " (" + (::FSM.recs.len() + ::FSM.pending.len()) + " soldados, " + t.len + " s)");
	return true;
}

// Crea los soldados que tocan: todos a la vez o, con t.stagger, uno cada t.stagger s (como las
// emboscadas del mod, que crean uno por repaso).
function FSMSpawnDue(t)
{
	local fs = ::FallenSquad, now = Time();
	while (::FSM.pending.len() > 0 && now >= ::FSM.nextSpawn)
	{
		local p = ::FSM.pending.remove(0), g = p.g, before = fs.Units.len();
		fs.Spawn(p.pos + Vector(0, 0, 4), fs.NewMember(-1, { role = g[0], primary = g[1], secondary = "magnum" }, fs.Loadouts[0]));
		if (fs.Units.len() > before)
		{
			local u = fs.Units[fs.Units.len() - 1];
			u.heal = null;
			::FSM.recs.append({ ent = u.ent, idx = u.ent.GetEntityIndex(), label = g[0] + "/" + g[1], born = now, death = null,
				raw = 0.0, real = 0.0, lastHp = u.ent.GetHealth(), life = u.life, dealt = 0, hits = 0, shots = 0, first = -1.0,
				out = array(fs.SHOT_OUTCOMES.len(), 0), dist = 0.0, aimed = 0, suppress = 0, aim = 0.0, moving = 0 });
		}
		if ("stagger" in t)
		{
			::FSM.nextSpawn = now + t.stagger;
			break;
		}
	}
}

function FSMEnd()
{
	::FSM.pending = [];
	local fs = ::FallenSquad, t = ::FSM.test, now = Time();
	local strike = t.mode == "escuadra" ? format("%.1f", fs.StrikeAt - ::FSM.start) : "0";
	foreach (r in ::FSM.recs)
	{
		local alive = (r.death != null ? r.death : now) - r.born;
		// prueba;modo;duracion;ataque;soldado;1er disparo;vivo;muere;dano hecho;impactos;disparos;dano recibido;vida;bruto
		printl("FSM DATO;" + ::FSM.n + ";" + t.mode + ";" + format("%.1f", now - ::FSM.start) + ";" + strike + ";" + r.label + ";"
			+ format("%.1f", r.first) + ";" + format("%.1f", alive) + ";" + (r.death != null ? 1 : 0) + ";" + r.dealt + ";"
			+ r.hits + ";" + r.shots + ";" + format("%.0f", r.real) + ";" + r.life + ";" + format("%.0f", r.raw));
		// Como acabaron sus disparos: prueba;soldado;distancia media al objetivo;aire=..;pared=..;...
		local outs = "";
		foreach (i, name in fs.SHOT_OUTCOMES) outs += ";" + name + "=" + r.out[i];
		printl("FSM TIROS;" + ::FSM.n + ";" + r.label + ";" + format("%.0f", r.aimed > 0 ? r.dist / r.aimed : 0.0) + outs + ";supresion=" + r.suppress
			+ format(";punteria=%.0f;moviendose=%.0f", r.shots > 0 ? 100.0 * r.aim / r.shots : 0.0, r.shots > 0 ? 100.0 * r.moving / r.shots : 0.0));
	}
	while (fs.Units.len() > 0)
	{
		local u = fs.Units.remove(0);
		fs.Cleanup(u);
		fs.Remove(u.ent);
	}
	::FSM.on = false;
	::FSM.test = null;
}

function FSMTick()
{
	foreach (b in FSMBots())
		if (b.GetHealth() < 100 || b.IsIncapacitated())
		{
			if (b.IsIncapacitated()) b.ReviveFromIncap();
			b.SetHealth(100);
		}
	// Fuera los infectados que no son de la prueba.
	local fs = ::FallenSquad, z = null;
	while (z = Entities.FindByClassname(z, "infected"))
	{
		local mine = false;
		foreach (u in fs.Units) if (u.ent == z) mine = true;
		foreach (r in ::FSM.recs) if (r.ent == z) mine = true;
		if (!mine) z.Kill();
	}
	if (::FSM.on)
	{
		FSMSpawnDue(::FSM.test);
		local now = Time(), alive = ::FSM.pending.len();
		foreach (r in ::FSM.recs)
		{
			if (r.death != null) continue;
			local u = null;
			foreach (x in fs.Units) if (x.ent == r.ent) u = x;
			if (u == null || !fs.IsAlive(r.ent))
			{
				r.real += r.lastHp;
				r.death = now;
				continue;
			}
			local hp = r.ent.GetHealth();
			if (hp < r.lastHp) r.real += r.lastHp - hp;
			r.lastHp = hp;
			alive++;
		}
		if (alive == 0 || now - ::FSM.start >= ::FSM.test.len)
			FSMEnd();
	}
	if (!::FSM.on && ::FSM.queue.len() > 0)
	{
		if (FSMStart(::FSM.queue[0]))
		{
			::FSM.queue.remove(0);
			::FSM.tries = 0;
		}
		else if (++::FSM.tries >= 20)
		{
			printl("FSM ERROR no hay sitio para los soldados en esta zona: prueba otro -Flujo");
			::FSM.queue.clear();
		}
	}
	if (!::FSM.on && ::FSM.queue.len() == 0 && !::FSM.done)
	{
		::FSM.done = true;
		printl("FSM FIN");
	}
}

// Deja la partida como estaba: quita el repaso de la prueba y devuelve los supervivientes reales.
function FSMStop()
{
	local fs = ::FallenSquad;
	FSL4BPause(false);
	if (::FSM.on) FSMEnd();
	::FSM.queue.clear();
	local e = Entities.FindByName(null, "fs_medir");
	if (e != null) e.Kill();
	if ("fsmSurvivors" in fs) fs.Survivors <- fs.fsmSurvivors;
	printl("FSM PARADO");
}

printl("FSM CARGADO");
