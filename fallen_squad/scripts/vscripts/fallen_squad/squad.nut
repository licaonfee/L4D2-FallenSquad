// Fallen Squad - tacticas de la escuadra.
//   1. Emboscada: los soldados aparecen ocultos cerca del grupo y lo rodean. El de asalto
//      abre el ataque de frente, a la vista, y poco despues los demas abren fuego a la vez
//      desde los costados o la espalda.
//   2. Retirada: al morir uno, el resto huye fuera de la vista y desaparece.
//   3. Emboscada final junto al refugio de salida, ya sin retirada.
//   4. Si el grupo pasa de largo junto a la primera, la del refugio se adelanta y ataca en cuanto
//      llegan, y piden refuerzos (ver Rushed).
// Los que esperan turno no existen como entidad: asi el juego no puede retirarlos.


local FS = ::FallenSquad;

// "retirada", "resistir" o "molotov" segun los pesos de la configuracion.
FS.RollReaction <- function()
{
	local names = ["retirada", "resistir", "molotov"], w = [Cfg.loss_retreat, Cfg.loss_stand, Cfg.loss_molotov], total = 0.0;
	foreach (x in w) total += x > 0 ? x : 0;
	if (total <= 0)
		return "retirada";
	local roll = RandomFloat(0.0, total);
	foreach (i, x in w)
	{
		if (x <= 0)
			continue;
		if (roll < x)
			return names[i];
		roll -= x;
	}
	return names[names.len() - 1];
};
FS.Wary <- false;			// ya cayo uno: pelean desde mas lejos
FS.Deaths <- 0;				// bajas de la escuadra en este capitulo
FS.SquadHitAt <- -99.0;		// ultimo impacto de un superviviente a un soldado (LimitDamage)
// Los tiempos de retirada siguen el ritmo de los especiales: lo que tarda el director en reponer
// uno (director_special_respawn_interval, 45 s por defecto). Mientras la escuadra sigue en la
// emboscada no hay especiales (ver InAmbush), asi que sin combate no los bloquea mas de medio ciclo.
FS.SpecialGap <- function()
{
	local v = Convars.GetFloat("director_special_respawn_interval");
	return v == null || v <= 0.0 ? 45.0 : v;
};
// Sin ver a nadie ni recibir un tiro: deja la emboscada (LostContact). Medio ciclo, de 15 a 35 s.
FS.NoContact <- function()
{
	local t = SpecialGap() * 0.5;
	return t < 15.0 ? 15.0 : t > 35.0 ? 35.0 : t;
};
// Un superviviente que no se mueve de un sitio en tanto tiempo esta atrincherado (ver TryFlush).
FS.CAMP_TIME <- 6.0;
FS.CAMP_RADIUS <- 150;
FS.Still <- {};				// superviviente -> { pos, since }
FS.ASSAULT_LEAD <- 3.0;
// Cuando empieza a atacar este soldado: el de asalto, ASSAULT_LEAD s antes que el resto.
FS.StrikeTime <- function(u)
{
	return "armor" in Roles[u.role] ? StrikeAt - ASSAULT_LEAD : StrikeAt;
};
// El asalto avisa al lanzarse: carga la escopeta (se oye) y habla por radio. Como mucho cada
// 10 s: es para que se note que viene, no ruido continuo.
FS.ChargeCall <- function(u)
{
	local now = Time();
	if (now - u.chargeCall < 10.0)
		return;
	u.chargeCall = now;
	PlaySound("weapons/shotgun/gunother/shotgun_pump_1.wav", u.ent);
	Transmit(u, "combate");
};
// Adelanto del ataque preparado: solo si hay un asalto que pueda abrirlo.
FS.AssaultLead <- function()
{
	foreach (u in Units)
		if ("armor" in Roles[u.role] && u.ent.IsValid() && u.state != "retreat")
			return ASSAULT_LEAD;
	return 0.0;
};
FS.STRIKE_DIST <- 80;		// pegado al jugador se veria el infectado oculto
FS.LAST_STAND_FLOW <- 80.0;	// pasado este punto del mapa ya no se retiran

FS.First <- [];				// esperan la primera emboscada
FS.Final <- [];				// esperan la del refugio
FS.Queue <- [];				// { m, at, final, wait }: aparecen en cuanto haya un sitio oculto
FS.FirstFlow <- 30.0;
FS.FinalPos <- null;
FS.DoorOut <- null;			// suelo justo fuera de esa puerta: la entrada que cubren tras un rush
FS.FinalNotBefore <- 0.0;
FS.WITCH_RADIUS <- 1500;
FS.TANK_WAIT <- 60.0;		// segundos de tregua despues de un Tank
FS.WITCH_WAIT <- 15.0;
FS.BossUntil <- 0.0;			// con Tank o Witch no aparecen; incluye un respiro
FS.NoCull <- null;
FS.NextSweep <- 0.0;
FS.StrikeAt <- 0.0;			// hasta entonces se colocan sin disparar
FS.Warn <- false;			// falta avisar por radio de esta emboscada
FS.WarnEnd <- 0.0;			// no atacan antes de que termine el aviso
FS.NextChatter <- 0.0;
FS.Reply <- false;			// alguien debe contestar al aviso

FS.SetupSquad <- function(n)
{
	First.clear();
	Final.clear();
	Queue.clear();
	FirstFlow = ::FallenSquadFlow;
	FinalPos = null;
	DoorOut = null;
	FinalNotBefore = 0.0;
	StrikeAt = 0.0;
	Wary = false;
	Deaths = 0;
	Rushed = false;
	LeftCount = 0;
	RushStrike = 0.0;
	SquadHitAt = -99.0;
	HordeLeft = 0;
	Warn = false;
	WarnEnd = 0.0;
	NextChatter = 0.0;
	BossUntil = 0.0;
	SquadRelocAt = -99.0;
	Still.clear();
	for (local i = 0; i < n; i++)
		First.append(NewMember(i, ::FallenSquadRolls[i], Loadouts[i % Loadouts.len()]));
};

FS.NewMember <- function(index, guns, load)
{
	// Vida de su papel (vida_<papel>): el de asalto aguanta mas porque va de frente.
	local life = RoleLife(guns.role);
	local r = Roles[guns.role];
	// Sin explosivos (explosives = 0) el granadero lleva subfusil.
	local throwable = Cfg.explosives ? r.throwable : null;
	local primary = !Cfg.explosives && Weapons[guns.primary].launcher ? "smg" : guns.primary;
	return {
		index = index, last = false, life = life, health = life, loot = [], role = guns.role
		primary = MakeSlot(Weapons[primary]), secondary = MakeSlot(Weapons[guns.secondary])
		throwable = throwable, extra = throwable != null && "count" in r ? r.count - 1 : 0
		heal = Cfg.healing ? load.heal : null
	};
};

FS.Progress <- function(survivors)
{
	local best = 0.0;
	foreach (s in survivors)
	{
		local f = GetFlowPercentForPosition(s.GetOrigin(), false);
		if (f > best) best = f;
	}
	return best;
};

// Tregua que impone un Tank vivo o una Witch cerca del grupo (lejos puede quedarse
// todo el mapa); 0 si no hay ninguno.
FS.BossWait <- function(survivors)
{
	local p = null;
	while (p = Entities.FindByClassname(p, "player"))
		if (!p.IsSurvivor() && p.GetZombieType() == 8 && !p.IsDead() && !p.IsDying() && !p.IsGhost())
			return TANK_WAIT;
	if (!Cfg.attack_with_witch)
		foreach (s in survivors)
			if (NearWitch(s.GetOrigin(), WITCH_RADIUS) != null)
				return WITCH_WAIT;
	return 0.0;
};

FS.NearWitch <- function(pos, radius)
{
	local w = null;
	while (w = Entities.FindByClassnameWithin(w, "witch", pos, radius))
		if (w.GetHealth() > 0)
			return w;
	return null;
};

// attack_with_witch: si el grupo pasa junto a una, no esperan a su punto del recorrido.
FS.WitchBait <- function(survivors, progress)
{
	if (!Cfg.attack_with_witch || progress < 5.0 || progress < FirstFlow - 15.0)
		return false;
	foreach (s in survivors)
		if (NearWitch(s.GetOrigin(), 700) != null)
			return true;
	return false;
};

// La Witch queda entre el objetivo y este punto, algo apartada de la linea para no
// tapar el tiro propio: las balas que fallen contra el soldado pueden darle a ella.
FS.BehindWitch <- function(pos, center, witch)
{
	local line = pos - center, to = witch.GetOrigin() - center;
	line.z = 0;
	to.z = 0;
	local length = line.Norm(), along = to.Dot(line);
	return along > 60 && along < length - 120 && (to - line * along).Length() < 130;
};

// Los que estan en el mapa se apartan y repiten despues la misma emboscada.
FS.UpdateBoss <- function(survivors)
{
	local now = Time();
	local wait = survivors.len() > 0 ? BossWait(survivors) : 0.0;
	if (wait == 0.0)
		return;
	if (now >= BossUntil)
		Log((wait == TANK_WAIT ? "Tank vivo" : "Witch cerca") + ": los soldados se apartan");
	// Una Witch no acorta la tregua de un Tank recien muerto.
	if (now + wait > BossUntil)
		BossUntil = now + wait;
	foreach (u in Units)
		if (u.index >= 0 && u.state != "retreat")
		{
			u.exit = u.last ? "final" : "first";
			u.goal = null;
			Enter(u, "retreat", 15.0);
		}
};

FS.UpdateSquad <- function(survivors)
{
	local now = Time();
	if (!Active || survivors.len() == 0 || now < NextSpawnTry || !Director.HasAnySurvivorLeftSafeArea())
		return;
	NextSpawnTry = now + 0.5;
	UpdateBoss(survivors);
	if (now < BossUntil)
		return;

	if (First.len() > 0)
	{
		local progress = Progress(survivors);
		if (progress >= FirstFlow || WitchBait(survivors, progress))
			Ambush(First, false);
	}
	if (HordeLeft > 0)
		SpawnHorde(survivors);		// en el repaso siguiente al aviso: no todo a la vez que las retiradas
	CheckRush(survivors);
	if (Final.len() > 0 && now >= FinalNotBefore && NearRefuge(survivors))
		Ambush(Final, true);

	// Quien ya tiene sitio aparece ahora: buscarlo (~5 ms) y crear el soldado (~5 ms) van en
	// repasos distintos para no dar tirones de 10-16 ms.
	foreach (i, q in Queue)
		if ("pos" in q)
		{
			Queue.remove(i);
			return SpawnQueued(q, now);
		}
	for (local i = Queue.len() - 1; i >= 0; i--)
	{
		local q = Queue[i];
		if (now < q.at)
			continue;
		if (!MaySearch())
			break;
		local pos = FindAmbushPos(survivors, q.final, q.m);
		if (pos == null)
		{
			// Uno por intento, por turnos: buscar sitio para todos cada medio segundo daba
			// tirones en mapas grandes. Se reintenta en el siguiente.
			Queue.remove(i);
			Queue.insert(0, q);
			break;
		}
		q.pos <- pos;
		NextSpawnTry = now + 0.1;
		break;
	}
};

FS.SpawnQueued <- function(q, now)
{
	// Si los suyos ya estan atacando, se une al ataque: retrasar StrikeAt los dejaria a todos
	// sin disparar en pleno combate.
	local engaged = now >= StrikeAt && StrikeAt > 0.0 && Fighting();
	local ent = Spawn(q.pos, q.m);
	if (ent && "nestSpawn" in q.m && q.m.nestSpawn != null)
	{
		local u = Units[Units.len() - 1], n = q.m.nestSpawn;
		u.planted = true;
		u.nest = u.ent.GetOrigin();
		u.spot = u.nest;
		u.nestAt = now;
		Log(format("#%d aparece en nido: %.0f u por encima del primero, a %.0f u; ve %d de %d puntos del camino", u.id, n.height, n.near, n.seen, n.of));
		q.m.nestSpawn = null;
	}
	if (q.wait && !engaged)
		StrikeAt = now + (q.final ? 30.0 : 6.0);		// en el refugio esperan a que lleguen
	if (q.wait && Warn && Units.len() > 0)
	{
		Warn = false;
		WarnEnd = now + 4.0;
		NextChatter = now + 2.2;		// otro le contesta
		Reply = true;
		Transmit(Units[Units.len() - 1], "alerta");
	}
};

// Voz de radio, mas grave de lo normal. Suena desde el soldado: indica por donde vienen.
FS.Transmit <- function(u, kind)
{
	local pool = Radio[kind];
	if (u.skel != null && u.skel.IsValid())
		EmitAmbientSoundOn(pool[RandomInt(0, pool.len() - 1)], 1.0, 95, 85, u.skel);
	Debug("#" + u.id + " radio: " + kind);
};

// Tras una baja, alguien comunica que hacen.
FS.Announce <- function(kind)
{
	foreach (u in Units)
		if (u.index >= 0 && u.ent.IsValid())
		{
			NextChatter = Time() + 5.0;
			return Transmit(u, kind);
		}
};

// Cada tanto habla uno de los que quedan, como los demas infectados especiales.
FS.Chatter <- function()
{
	local now = Time();
	if (Units.len() == 0 || now < NextChatter)
		return;
	NextChatter = now + RandomFloat(9.0, 15.0);
	local u = Units[RandomInt(0, Units.len() - 1)];
	if (u.state != "retreat")
		Transmit(u, Reply ? "respuesta" : "combate");
	Reply = false;
};

// Al llegar una horda el juego borra primero a los comunes quietos u ocultos, o sea
// a los soldados. Mientras los haya se le impide, y el mod retira por su cuenta a
// los infectados normales que quedaron lejos para que no ocupen el cupo.
FS.ProtectUnits <- function(survivors)
{
	local on = Units.len() > 0;
	if (on != NoCull)
	{
		NoCull = on;
		Convars.SetValue("z_no_cull", on ? 1 : 0);
	}
	if (!on || survivors.len() == 0 || Time() < NextSweep)
		return;
	NextSweep = Time() + 2.0;
	local ent = null, far = [];
	while (ent = Entities.FindByClassname(ent, "infected"))
		if (!IsUnit(ent) && NearestDist(ent.GetOrigin(), survivors) > 2500 && Hidden(ent.GetOrigin(), survivors))
			far.append(ent);
	foreach (e in far)
		e.Kill();
};

// Algun soldado de la escuadra esta en el mapa peleando (no huyendo).
FS.Fighting <- function()
{
	foreach (u in Units)
		if (u.index >= 0 && u.state != "retreat" && u.ent.IsValid())
			return true;
	return false;
};

// Desde que se lanza la emboscada hasta que todos mueren, se retiran o se van.
FS.InAmbush <- function()
{
	foreach (u in Units)
		if (u.index >= 0 && u.state != "retreat")
			return true;
	foreach (q in Queue)
		if (Time() - q.at < 30.0)		// si no encuentran sitio no se bloquea para siempre
			return true;
	return false;
};

// specials_in_ambush = 0: el director no crea especiales nuevos; los que ya estan siguen.
// Se marca con un 2 para no tocar el valor que haya puesto el anfitrion.
FS.HoldSpecials <- function(on)
{
	if (Cfg.specials_in_ambush || Director.GetGameModeBase() == "versus")
		on = false;
	local now = Convars.GetFloat("director_no_specials").tointeger();
	if (on == (now == 2) || (on && now != 0))
		return;
	Convars.SetValue("director_no_specials", on ? 2 : 0);
	Log(on ? "sin especiales nuevos" : "vuelven los especiales");
};

FS.Ambush <- function(list, final)
{
	Log("emboscada " + (final ? "junto al refugio" : "en ruta") + ": " + list.len() + " soldados");
	foreach (m in list)
	{
		// Al refugio pasan directamente, sin contar el viaje: asegura la segunda emboscada.
		if (final && "from" in m)
			delete m.from;
		m.atRefuge <- final;		// si se quedan atras en esta, ya no vuelven (ver WithdrawTo)
		Queue.append({ m = m, at = Time(), final = final, wait = true });
	}
	list.clear();
	Warn = true;
};

// Puerta del refugio de salida; en los finales no hay y se usa el recorrido.
FS.NearRefuge <- function(survivors)
{
	if (FinalPos == null)
	{
		local door = null, best = 50.0;
		while (door = Entities.FindByClassname(door, "prop_door_rotating_checkpoint"))
		{
			local f = GetFlowPercentForPosition(door.GetOrigin(), false);
			if (f > best) { best = f; FinalPos = door.GetOrigin(); }
		}
		if (FinalPos == null)
			FinalPos = false;
		else
			DoorOut = OutsideDoor(FinalPos);
	}
	if (Progress(survivors) >= 88.0)
		return true;
	return FinalPos != false && NearestDist(FinalPos, survivors) < (Rushed ? RUSH_REFUGE : 1300);
};

// El punto mas cercano a la puerta en el suelo de fuera (zonas sin la marca de refugio): el origen
// de la puerta esta en la bisagra, dentro de la propia puerta, y no sirve para mirar si se ve.
FS.OutsideDoor <- function(door)
{
	local all = {}, best = door, bd = 1e9;
	NavMesh.GetNavAreasInRadius(door, 250, all);
	foreach (a in all)
	{
		if (a.HasSpawnAttributes(NAV_CHECKPOINT))
			continue;
		local c = a.GetCenter(), hx = a.GetSizeX() * 0.5, hy = a.GetSizeY() * 0.5;
		local x = door.x < c.x - hx ? c.x - hx : (door.x > c.x + hx ? c.x + hx : door.x);
		local y = door.y < c.y - hy ? c.y - hy : (door.y > c.y + hy ? c.y + hy : door.y);
		local p = Vector(x, y, c.z), d = (p - door).Length();
		if (d < bd) { bd = d; best = p; }
	}
	return best;
};

// Un soldado que sale del mapa vivo se guarda con sus armas y su vida.
// where: "final" (refugio), "first" (repetir la primera), "queue" (recolocarse ya) o "gone"
// (se va del todo).
FS.Store <- function(u, where)
{
	local final = where == "final";
	if (u.index < 0 || where == "gone")
		return;
	local half = (u.life * 0.5).tointeger();
	local m =
	{
		index = u.index, role = u.role, life = u.life, last = final || u.last, health = u.lastHealth > half ? u.lastHealth : half, loot = u.loot
		primary = u.primary, secondary = u.secondary, throwable = u.throwable, extra = u.extra, heal = u.heal
		from = u.lastPos, since = Time()		// desde donde sigue su camino
	};
	u.loot = [];
	if (final)
		Final.append(m);
	else if (where == "first")
		First.append(m);
	else
		Queue.append({ m = m, at = Time() + 2.0, final = false, wait = false });
};

FS.OnDeath <- function(dead)
{
	if (dead.index < 0 || dead.last)
		return;
	Wary = true;
	if (Progress(Survivors()) >= LAST_STAND_FLOW)
	{
		foreach (u in Units) u.last = true;
		return;
	}
	// La reaccion viene sorteada desde el inicio del capitulo: en versus es la misma en ambas rondas.
	local list = "FallenSquadReactions" in getroottable() ? ::FallenSquadReactions : [];
	local reaction = Deaths < list.len() ? list[Deaths] : RollReaction();
	Deaths++;
	if (reaction == "resistir")
	{
		foreach (u in Units) u.last = true;
		Announce("resistir");
		return Log("cae uno: el resto resiste hasta el final");
	}
	if (reaction == "molotov")
		return CoverMolotov();
	local n = 0;
	foreach (u in Units)
		u.exit = "final";
	// Los apartados por un Tank o una Witch ya no repiten la primera.
	foreach (m in First)
	{
		m.last = true;
		Final.append(m);
	}
	First.clear();
	foreach (u in Units)
		if (u.index >= 0 && !u.last && u.state != "retreat")
		{
			Enter(u, "retreat", 15.0);
			u.goal = null;
			n++;
		}
	// Los que aun no habian aparecido esperan tambien en el refugio.
	for (local i = Queue.len() - 1; i >= 0; i--)
		if (!Queue[i].m.last)
		{
			Queue[i].m.last = true;
			Final.append(Queue[i].m);
			Queue.remove(i);
		}
	FinalNotBefore = Time() + 12.0;
	Announce("retirada");
	Log("cae uno: " + n + " se retiran hacia el refugio");
};

// Apunta desde cuando cada superviviente sigue en el mismo sitio.
FS.UpdateStill <- function(survivors)
{
	local now = Time();
	foreach (s in survivors)
		if (!(s in Still) || (s.GetOrigin() - Still[s].pos).Length() > CAMP_RADIUS)
			Still[s] <- { pos = s.GetOrigin(), since = now };
};

FS.Camping <- function(player)
{
	return player in Still && Time() - Still[player].since > CAMP_TIME;
};
