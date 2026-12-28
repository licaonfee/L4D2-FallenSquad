// Fallen Squad - rush: el grupo pasa de largo, refuerzos en el refugio y horda.

local FS = ::FallenSquad;

// Rush: el grupo pasa de largo junto a la primera emboscada ya empezado el ataque, sin pelear con
// ella (Engaged): los que siguen peleando, menos uno, se quedan RUSH_PASS % del recorrido mas atras
// del penultimo superviviente de lo que estaban al empezar, y este ha avanzado otro tanto (CheckRush),
// o el grupo deja atras a un soldado (LeftBehind) sin haber abatido a ninguno, o a dos o mas
// (RanPast). Los que quedan se retiran a esperar en el refugio; esa emboscada empieza antes
// (RUSH_REFUGE de la puerta en vez de 1300) y ataca en cuanto el grupo esta a RUSH_STRIKE. Con
// backup_if_rushed, ademas, piden refuerzos: esos comunes aparecen ocultos por delante del grupo y
// van a por el (RushNow, SpawnHorde).
FS.Rushed <- false;
FS.LeftCount <- 0;			// soldados de la primera emboscada que el grupo dejo atras
FS.RUSH_PASS <- 4.0;
// Pasar de largo es avanzar sin enfrentarlos: un grupo rapido que va disparando avanza mucho y no
// es un rush. Solo cuenta si ningun superviviente ha herido a un soldado en RUSH_CALM s.
FS.RUSH_CALM <- 8.0;
FS.RushStrike <- 0.0;		// el ataque desde el que se mide el avance del grupo (CheckRush)
FS.RushFrom <- 0.0;			// recorrido del penultimo superviviente al empezar ese ataque
FS.RUSH_REFUGE <- 3000;		// a ~220 u/s, unos 10 s para que aparezcan y se coloquen
FS.RUSH_STRIKE <- 900;
FS.HORDE_BATCH <- 2;		// comunes por repaso (0,5 s): crear cada uno cuesta 2-3 ms
FS.HordeLeft <- 0;
FS.HordeSpot <- null;
FS.HordeUntil <- 0.0;

// El grupo siguio adelante y lo dejo atras: no lo persigue por el mapa, se retira.
FS.LeftBehind <- function(u, dist)
{
	// El francotirador en su nido de aparicion espera lejos a que lleguen (ver ThinkFlank).
	if (u.index < 0 || u.visible || u.planted || dist < (u.last && Time() < StrikeAt ? 3000 : 1600) || Time() - u.lostSince < 4.0)
		return false;
	u.leave = WithdrawTo(u);
	RanPast(u);
	return true;
};

// El grupo ha dejado atras a este soldado (ver Rushed).
FS.RanPast <- function(u)
{
	if (u.atRefuge || u.index < 0)
		return;
	LeftCount++;
	if (!Rushed && (Deaths == 0 || LeftCount >= 2) && !Engaged())
	{
		Log("rush: el grupo deja atras a #" + u.id + (LeftCount >= 2 ? " (y a otros " + (LeftCount - 1) + ")" : ", sin bajas"));
		RushNow(u);
	}
};

// El grupo va ya por delante de los soldados de la primera emboscada que siguen peleando: todos
// menos uno (el que les persigue de cerca) y al menos dos, o el unico si aun no ha caido ninguno.
// Cuenta el penultimo superviviente: uno rezagado no tapa el rush de los demas.
// Se mide desde donde estaba cada uno al empezar el ataque (o al aparecer, si llega despues): la
// emboscada coloca soldados a la espalda del grupo, y esos ya estan por detras sin que nadie haya
// pasado de largo. Cuenta que el grupo se le aleje RUSH_PASS mas de lo que ya lo estaba, y que el
// grupo haya avanzado otro tanto (un soldado que se aparta hacia atras para flanquear no es un rush).
FS.CheckRush <- function(survivors)
{
	if (Rushed || StrikeAt <= 0.0 || Time() < StrikeAt)
		return;
	local flows = [], alive = 0, behind = 0, gaps = [];
	foreach (s in survivors)
		flows.append(GetFlowPercentForPosition(s.GetOrigin(), false));
	if (flows.len() == 0)
		return;
	flows.sort();
	local last = flows[flows.len() >= 3 ? 1 : 0];
	// Un ataque nuevo (otra tanda que aparece) vuelve a tomar desde donde parte el grupo.
	if (RushStrike != StrikeAt)
	{
		RushStrike = StrikeAt;
		RushFrom = last;
	}
	foreach (u in Units)
		if (u.index >= 0 && !u.atRefuge && u.state != "retreat" && u.ent.IsValid())
		{
			alive++;
			local gap = GetFlowPercentForPosition(u.ent.GetOrigin(), false) - last;
			if (!("rushRef" in u) || u.rushRef != RushStrike)
			{
				u.rushRef <- RushStrike;
				u.rushGap <- gap < 0.0 ? gap : 0.0;		// por delante o al lado del grupo cuenta como 0
			}
			if (gap < u.rushGap - RUSH_PASS)
				behind++;
			gaps.append([u, gap]);
		}
	if (last - RushFrom < RUSH_PASS || Engaged())
		return;
	if (alive > 0 && behind >= alive - 1 && behind >= (alive == 1 && Deaths == 0 ? 1 : 2))
	{
		local list = "";
		foreach (i, g in gaps)
			list += (i > 0 ? ", " : "") + format("#%d %.1f (%.1f)", g[0].id, g[1], g[0].rushGap);
		Log(format("rush: el grupo avanza %.1f %% desde el ataque sin herir a ningun soldado en %.0f s; soldados respecto al grupo, en %% del recorrido (al empezar): %s",
			last - RushFrom, Time() - SquadHitAt, list));
		RushNow(null);
	}
};

// El grupo esta peleando con la escuadra: algun superviviente ha herido a un soldado hace poco.
FS.Engaged <- function()
{
	return Time() - SquadHitAt < RUSH_CALM;
};

// who: el soldado que lo provoca, si se va del mapa (la radio la da otro).
FS.RushNow <- function(who)
{
	Rushed = true;
	Log("el grupo pasa de largo: se retiran al refugio y atacaran en cuanto lleguen");
	if (Cfg.backup_if_rushed > 0)
	{
		foreach (o in Units)
			if (o != who && o.index >= 0 && o.ent.IsValid())
			{
				Transmit(o, "alerta");
				break;
			}
		HordeLeft = Cfg.backup_if_rushed.tointeger();
		HordeSpot = null;
		HordeUntil = Time() + 15.0;
		SayAll("Os han visto pasar de largo: el escuadrón pide refuerzos.", "They saw you run past: the squad calls for backup.");
		Log("piden refuerzos: " + HordeLeft + " infectados");
	}
	// Los que siguen en la primera emboscada se van a esperar al refugio. El francotirador en su
	// nido de aparicion se queda disparando a la espalda del grupo mientras lo tenga a tiro; al
	// dejar el nido se retira (ver Think).
	foreach (u in Units)
		if (u.index >= 0 && !u.atRefuge && u.state != "retreat" && u.ent.IsValid())
		{
			u.exit = "final";
			u.goal = null;
			if (u.planted || u.kneel)
			{
				u.rushStay = true;
				Log("#" + u.id + " se queda en su nido disparando");
			}
			else
				Enter(u, "retreat", 15.0);
		}
};

// Los refuerzos: comunes ocultos por delante del grupo, HORDE_BATCH por repaso, que van a por el
// superviviente mas cercano. Si en HordeUntil no hay sitio, no vienen.
FS.SpawnHorde <- function(survivors)
{
	if (HordeSpot == null)
	{
		if (Time() > HordeUntil)
		{
			Log("los refuerzos no encuentran sitio: no vienen");
			HordeLeft = 0;
			return;
		}
		HordeSpot = FindHordeSpot(survivors);
		if (HordeSpot == null)
			return;
	}
	for (local i = 0; i < HORDE_BATCH && HordeLeft > 0; i++)
	{
		HordeLeft--;
		local off = Vector(RandomFloat(-60, 60), RandomFloat(-60, 60), 8);
		local z = SpawnEntityFromTable("infected", { origin = HordeSpot + off, angles = Vector(0, RandomInt(0, 359), 0) });
		if (!z)
			continue;
		local target = null, best = 1e9;
		foreach (s in survivors)
		{
			local d = (s.GetOrigin() - HordeSpot).Length();
			if (d < best) { best = d; target = s; }
		}
		if (target != null)
			CommandABot({ cmd = 0, bot = z, target = target });
	}
	if (HordeLeft == 0)
		Log("llegan los refuerzos");
};

// Oculto, a unos 900 u del grupo y por delante en el recorrido.
FS.FindHordeSpot <- function(survivors)
{
	local lead = survivors[0], progress = -1.0;
	foreach (s in survivors)
	{
		local f = GetFlowPercentForPosition(s.GetOrigin(), false);
		if (f > progress) { progress = f; lead = s; }
	}
	local list = [];
	foreach (a in AreasAround(lead.GetOrigin(), 1400, 40))
	{
		local pos = a.GetCenter(), near = NearestDist(pos, survivors);
		if (near < 600 || GetFlowPercentForPosition(pos, false) < progress + 1.0)
			continue;
		list.append({ pos = pos, score = fabs(near - 900) });
	}
	list.sort(ByScore);
	local tries = 0;
	foreach (c in list)
	{
		if (++tries > 12)
			break;
		if (Hidden(c.pos, survivors) && HasRoom(c.pos))
			return c.pos;
	}
	return null;
};
