// Fallen Squad - estados de cada soldado (flank, fire, cover, charge, retreat) y distancias de cada papel.

local FS = ::FallenSquad;

// Mas cerca que KeepMin se aparta a cubierto; hasta FlankMax dispara mientras se coloca.
// Dependen del papel (ver Roles); tras la primera baja todos se alejan un poco mas.
FS.KeepMin <- function(u)
{
	local r = Roles[u.role];
	// El francotirador sin sitio lejano se acerca y dispara arrodillado (ver ThinkFlank).
	// En su nido de aparicion, lejos del camino y escondido, tambien: no lo deja en cuanto se acercan.
	if ("sniper" in r && u.kneel)
		return SNIPER_KNEEL_KEEP;
	local keep = "sniper" in r && (Time() < u.closeIn || u.planted) ? SNIPER_CLOSE : r.keep;
	// En alto (un tejado) no lo alcanzan: dispara aunque esten cerca, en vez de esconderse.
	if ("sniper" in r && u.target != null && u.target.IsValid() && u.ent.GetOrigin().z - u.target.GetOrigin().z > SNIPER_HEIGHT)
		return SNIPER_HIGH;
	return keep + (Wary ? ("armor" in r ? 100 : 200) : 0);
};
FS.SNIPER_CLOSE <- 450;
// Sin nido pronto, se arrodilla donde esta y dispara (SniperKneel): prefiere hacer dano a
// protegerse. Tras SNIPER_KNEEL_AFTER s de ataque sin estar en un nido ni disparando, en cuanto
// tiene a alguien a tiro; asi solo se cubre con alguien a menos de SNIPER_KNEEL_KEEP, no se
// aparta porque le hieran ni se va a curar, y apunta mejor (SNIPER_KNEEL_AIM, SNIPER_KNEEL_SETTLE).
FS.SNIPER_KNEEL_AFTER <- 6.0;
FS.SNIPER_KNEEL_KEEP <- 200;
FS.HUNT_AFTER <- 7.0;		// segundos sin ver a nadie antes de ir a buscarlos
FS.BLOCK_TIME <- 10.0;		// un sitio donde se atasco no lo vuelve a elegir en este tiempo (Block)
// Cambiar de sitio cuesta: corriendo o trepando no disparan y les siguen dando. Como mucho una
// recolocacion por castigo cada tantos segundos; si no, siguen disparando desde donde estan.
FS.RELOCATE_GAP <- 10.0;
FS.RELOCATE_HURT <- 0.25;	// parte de la vida perdida en el sitio que les hace moverse
// Se mueven de uno en uno: mientras uno cambia de sitio, los demas le cubren disparando.
FS.SQUAD_RELOCATE_GAP <- 2.5;
FS.SquadRelocAt <- -99.0;
FS.SNIPER_HIGH <- 250;
FS.SNIPER_HEIGHT <- 150;
FS.FlankMax <- function(u)
{
	local r = Roles[u.role];
	return r.flank + (Wary ? ("armor" in r ? 150 : 250) : 0);
};
// El de asalto es la distraccion: abre el ataque ASSAULT_LEAD s antes que los demas, de frente
// y a la vista, para que el grupo se vuelva hacia el mientras los otros llegan por los lados.
// Se acerca hasta ASSAULT_STOP (a tiro de escopeta, sin meterse entre ellos) y no se cubre
// hasta perder ASSAULT_HURT de su vida en un sitio.
FS.ASSAULT_STOP <- 350;
FS.ASSAULT_HURT <- 0.45;

// Puede cambiar de sitio por castigo (ver RELOCATE_GAP). Si puede, apunta la hora. Si otro
// acaba de moverse, espera: asi nunca se quedan todos a la vez sin disparar.
FS.MayRelocate <- function(u)
{
	local now = Time();
	if (now - u.relocAt < RELOCATE_GAP || now - SquadRelocAt < SQUAD_RELOCATE_GAP)
		return false;
	u.relocAt = now;
	SquadRelocAt = now;
	return true;
};

// Otro soldado esta cambiando de sitio a la vista: este le cubre (rafagas mas seguidas y
// peor apuntadas, ver Shoot y SpreadScale).
FS.CoveringFire <- function(u)
{
	if (u.state != "fire")
		return false;
	foreach (o in Units)
		if (o != u && o.moving && o.visible && (o.state == "cover" || o.state == "flank"))
			return true;
	return false;
};

FS.Enter <- function(u, state, seconds)
{
	if (u.state != state)
		Debug("#" + u.id + " " + u.state + " -> " + state);
	u.state = state;
	if (state != "fire")
	{
		u.planted = false;		// deja su nido de aparicion (disparar desde alli no)
		u.kneel = false;		// y deja de disparar arrodillado donde estaba (ver SniperKneel)
	}
	u.stateUntil = Time() + seconds;
	u.stateHealth = u.ent.IsValid() ? u.ent.GetHealth() : 0;
	u.spot = null;
	u.busy = false;
	u.robSince = 0.0;
	u.nextMove = 0.0;
	u.checkAt = Time() + 1.5;
	u.checkPos = u.lastPos;
	u.checkDist = 99999.0;
};

FS.GoTo <- function(u, pos, every = 0.6)
{
	local now = Time();
	if (now < u.nextMove)
		return;
	u.nextMove = now + every;
	// Cede el paso: en una puerta entran de uno en uno.
	local here = u.ent.GetOrigin();
	if (u.state != "retreat" && now > u.yieldUntil + 2.0)
		foreach (o in Units)
			if (o.id < u.id && o.ent.IsValid() && (o.ent.GetOrigin() - here).Length() < 60)
			{
				u.yieldUntil = now + 0.8;
				break;
			}
	u.moveTo = now < u.yieldUntil ? here : pos;
	CommandABot({ cmd = 1, pos = u.moveTo, bot = u.ent });
};

FS.Arrived <- function(u)
{
	local d = u.spot - u.ent.GetOrigin();
	return d.Length2D() < 70 && fabs(d.z) < 90;
};

// true si lleva un rato sin avanzar. El sitio al que iba queda descartado un rato: si no, la
// busqueda siguiente devolvia el mismo y seguia corriendo contra lo que le corta el paso.
FS.Stuck <- function(u)
{
	if (Time() < u.checkAt)
		return false;
	local moved = (u.ent.GetOrigin() - u.checkPos).Length();
	u.checkAt = Time() + 1.5;
	u.checkPos = u.ent.GetOrigin();
	if (moved >= 25)
		return false;
	if (u.spot != null)
		Block(u, u.spot);
	return true;
};

FS.Block <- function(u, pos)
{
	u.blockedPos = pos;
	u.blockedUntil = Time() + BLOCK_TIME;
};

// Le dan y no ve a quien: desde ahi no puede responder. No espera quieto a que se acabe el plazo
// de su estado: deja este sitio (descartado un rato) y busca uno desde donde disparar.
FS.Pinned <- function(u)
{
	local now = Time();
	if (now < u.pinnedAt || u.moving || u.state == "charge" || u.state == "rob" || !UnderFire(u))
		return false;
	u.pinnedAt = now + 3.0;
	Block(u, u.ent.GetOrigin());
	Debug("#" + u.id + " le dan sin ver a quien: cambia de sitio");
	Enter(u, "flank", 6.0);
	return true;
};

FS.Think <- function(u, dist, survivors)
{
	if (u.state == "retreat")
		return ThinkRetreat(u, survivors);
	if (LeftBehind(u, dist) || LostContact(u))
		return;
	// Se quedo en su nido cuando el grupo paso de largo (ver RushNow): al dejarlo, se retira.
	if (u.rushStay && !u.planted && !u.kneel)
	{
		u.rushStay = false;
		u.goal = null;
		Log("#" + u.id + " deja su nido: se retira al refugio");
		return Enter(u, "retreat", 15.0);
	}
	Pinned(u);
	if (u.goal != null)
		return GoTo(u, u.goal.GetOrigin());
	if (SniperKneel(u, dist))
		return;
	// Malherido: primero se cubre, luego se cura (arrodillado, el francotirador sigue disparando).
	if (u.state != "cover" && !u.kneel && u.visible && NeedsHeal(u) && u.lowSince == 0.0)
	{
		u.lowSince = Time();
		Enter(u, "cover", 3.0);
	}
	if (u.state == "rob")
		return ThinkRob(u);
	if (TryRob(u))
		return;
	if (u.state == "flank") ThinkFlank(u, dist, survivors);
	else if (u.state == "fire") ThinkFire(u, dist);
	else if (u.state == "charge") ThinkCharge(u, dist);
	else ThinkCover(u, dist, survivors);
};

// Francotirador sin nido a tiempo: tras SNIPER_KNEEL_AFTER s de ataque buscando sitio o a cubierto
// (sin estar en un nido ni disparando), en cuanto tiene a alguien a tiro se arrodilla donde esta y
// dispara. Sale al perderlos de vista (ThinkFire) como cualquier otro disparo.
FS.SniperKneel <- function(u, dist)
{
	if (!("sniper" in Roles[u.role]))
		return false;
	local now = Time(), strike = StrikeTime(u);
	if (u.state == "fire" || u.planted || now < strike)
	{
		u.nestOkAt = now;
		return false;
	}
	if ((u.state != "flank" && u.state != "cover") || u.healEnd > 0.0 || !u.visible || dist > Range(u))
		return false;
	if (now - (u.nestOkAt > strike ? u.nestOkAt : strike) < SNIPER_KNEEL_AFTER)
		return false;
	Enter(u, "fire", RandomFloat(6.0, 9.0));
	u.kneel = true;
	Log("#" + u.id + " no encuentra nido a tiempo: se arrodilla y dispara desde donde esta");
	return true;
};

FS.ThinkFlank <- function(u, dist, survivors)
{
	local now = Time();
	local seen = u.visible && LooksAt(u.target, Eye(u.ent));
	local hurt = now - u.hurtAt < 1.0;
	local strike = StrikeTime(u), assault = "armor" in Roles[u.role];
	// Empieza su ataque (el asalto, antes que el resto): busca ya sitio desde donde disparar.
	// Un ataque nuevo (la emboscada del refugio tras retirarse) vuelve a empezar.
	if (now < strike)
		u.struck = false;
	else if (!u.struck)
	{
		u.struck = true;
		if (!u.planted)
			u.spot = null;
		if (assault)
			ChargeCall(u);
	}
	if (now < strike)
	{
		// Descubiertos, o mas de la mitad en posicion: salen todos a la vez.
		local ready = 0;
		foreach (o in Units) if (o.ready) ready++;
		// Montan guardia hasta que el grupo se acerque.
		if (dist > 1400 && !hurt)
		{
			u.ready = false;
			u.stateUntil = now + 8.0;
			return GoTo(u, u.ent.GetOrigin());
		}
		// Descubiertos, salen todos ya. Si es el ataque preparado, lo abre el asalto y los demas
		// salen ASSAULT_LEAD s despues (StrikeAt solo se adelanta, nunca se retrasa).
		local found = hurt || (seen && dist < 500) || (u.visible && dist < 250) || (Rushed && u.atRefuge && dist < RUSH_STRIKE);
		if (found || (Queue.len() == 0 && now >= WarnEnd && ready * 2 > Units.len()))
		{
			local at = found ? now : now + AssaultLead();
			if (at < StrikeAt)
			{
				StrikeAt = at;
				Log("atacan (" + ready + " de " + Units.len() + " en posicion)" + (at > now ? "; el asalto abre el ataque" : ""));
				foreach (o in Units)
					if (o.state == "flank" && !o.planted) o.spot = null;
			}
		}
	}
	if (now >= strike)
	{
		// El asalto, en cuanto tiene a alguien a la vista, se lanza a por el desde donde este:
		// abre el ataque mientras los demas aun se colocan.
		if (assault && u.visible && dist > ASSAULT_STOP + 80 && dist < 1200 && CanCharge(u))
		{
			ChargeCall(u);
			return Enter(u, "charge", 6.0);
		}
		// Lo vieron venir: se esconde y prueba por otro lado. El asalto no: esta para que lo vean.
		// En su nido de aparicion aguanta: desde alli responde (ver SNIPER_HURT_FIRE).
		if (!assault && !u.planted && seen && hurt && dist > 300 && MayRelocate(u))
			return Enter(u, "cover", RandomFloat(1.0, 2.5));
		if (u.visible && dist < KeepMin(u) && now >= u.noCover)
			return Enter(u, "cover", RandomFloat(1.0, 2.0));
		// A tiro, dispara aunque lo esten mirando. El francotirador camino de su nido sigue hasta
		// llegar (ver PerchBonus): parandose a disparar por el camino no llegaba nunca. Pero como
		// mucho SNIPER_NEST_RUSH s: en una emboscada corta se pasaba el combate andando.
		local toNest = u.nest != null && u.spot == u.nest && !Arrived(u) && now - u.nestAt < SNIPER_NEST_RUSH;
		if (u.visible && dist < FlankMax(u) && dist > KeepMin(u) && !toNest)
			return Enter(u, "fire", RandomFloat(5.0, 8.0));
	}

	// En su nido de aparicion se queda quieto: antes del ataque, ya en posicion; despues, mientras
	// tenga a alguien a tiro (desde aqui dispara tambien en este estado, ver MayFire) o no haya visto
	// aun a nadie (el grupo no ha llegado), como mucho SNIPER_NEST_WAIT s desde el ataque.
	if (u.planted)
	{
		local since = u.lostSince > strike ? u.lostSince : strike;
		if (now < strike || (u.visible && dist <= Range(u)) || (u.sawSince < u.nestAt && now - since < SNIPER_NEST_WAIT))
		{
			if (now < strike)
				u.ready = true;
			u.stateUntil = now + 8.0;
			return GoTo(u, u.ent.GetOrigin());
		}
	}
	// Caza: si tras empezar el ataque lleva un rato sin ver a nadie, va a por su objetivo hasta
	// tenerlo a la vista, para no pasarse la emboscada escondido. La primera vez va a donde
	// lo vio por ultima vez, no a donde esta: quien se recoloca puede pillarlo por sorpresa. Si
	// alli no hay nadie, ya va a por el (lo oye).
	if (now >= strike && !u.planted && !u.visible && now - u.lostSince > HUNT_AFTER && now >= u.huntUntil && u.target != null && u.target.IsValid())
	{
		u.huntUntil = now + 6.0;
		u.spot = u.huntStep == 0 && u.seenPos != null ? u.seenPos : u.target.GetOrigin();
		u.huntStep++;
		u.stateUntil = now + 6.0;
		u.nextMove = 0.0;
	}
	// Stuck solo se mira una vez: apunta la hora y la segunda llamada daria false.
	local replan = u.spot == null || (Stuck(u) && !Arrived(u)) || now > u.stateUntil;
	if (replan && !MaySearch())
	{
		// Otro ya busco sitio en este repaso: espera su turno (el siguiente, 0,1 s) siguiendo
		// hacia donde iba. stateUntil vencido hace que lo busque entonces aunque ya no este atascado.
		u.stateUntil = now - 0.01;
		if (u.spot != null && !Arrived(u))
			GoTo(u, u.spot);
		return;
	}
	if (replan)
	{
		u.stateUntil = now + ("sniper" in Roles[u.role] ? 15.0 : 8.0);		// su sitio queda lejos
		u.ready = false;
		u.planted = false;
		u.spot = FindFlank(u, survivors, now < strike);
		u.nest = "sniper" in Roles[u.role] && now >= strike ? u.spot : null;
		u.nestAt = now;
		u.nextMove = 0.0;
		if (u.spot == null)
		{
			// Sin sitio: se acerca, o espera quieto si no hay camino (grupo en un tejado).
			local here = NavMesh.GetNearestNavArea(u.ent.GetOrigin(), 300, false, true);
			// El francotirador se acerca hasta tener a alguien a la vista (lo para ThinkFlank)
			// y durante un rato acepta disparar desde mas cerca.
			if ("sniper" in Roles[u.role] && now >= strike)
				u.closeIn = now + 20.0;
			u.stateUntil = now + 3.0;
			u.spot = now >= strike && dist > ("sniper" in Roles[u.role] ? KeepMin(u) + 150 : FlankMax(u)) && here != null && PathOk(here, u.target.GetOrigin(), 3000.0) ? u.target.GetOrigin() : u.ent.GetOrigin();
		}
	}
	if (!Arrived(u))
		return GoTo(u, u.spot);
	if (now < strike)
	{
		u.ready = !u.visible;
		u.stateUntil = now + 8.0;
		if (u.visible) u.spot = null;		// aqui lo ven: busca otro escondite
		else GoTo(u, u.ent.GetOrigin());
	}
	else if (u.visible)
		Enter(u, "fire", RandomFloat(5.0, 8.0));
	// El francotirador no espera mucho a ciegas: si los perdio de vista, busca otro sitio.
	else if ("sniper" in Roles[u.role] && now - u.lostSince > 5.0 && now - u.sawSince > 5.0)
		u.spot = null;
	else
		GoTo(u, u.ent.GetOrigin());		// espera a verlo; al agotar el plazo cambia de sitio
};

FS.ThinkFire <- function(u, dist)
{
	local now = Time();
	if (!u.visible)
	{
		// El francotirador no deja su nido por perderlos de vista un momento: espera SNIPER_LOST.
		// Si le hieren sin ver a nadie, se va ya: alguien que no ve le tiene a tiro.
		local sniper = "sniper" in Roles[u.role];
		if (now - u.lostSince > (sniper ? SNIPER_LOST : 1.0) || (sniper && now - u.hurtAt < 1.0))
			Enter(u, "flank", 8.0);
		return;
	}
	if (CanCharge(u))
	{
		// El de asalto se acerca a distancia de escopeta aunque le esten dando, confiando en el
		// chaleco: es la distraccion.
		local armor = "armor" in Roles[u.role];
		if (armor ? dist > ASSAULT_STOP + 80 : (dist < 200 || (dist < 450 && !LooksAt(u.target, Eye(u.ent)))))
		{
			if (armor)
				ChargeCall(u);
			return Enter(u, "charge", 5.0);
		}
	}
	// No se queda cara a cara: dispara desde lejos o se cubre.
	if (dist < KeepMin(u) && now >= u.noCover)
		return Enter(u, "cover", RandomFloat(1.5, 2.5));
	if (now < u.primary.reloadUntil && u.secondary.w.melee)
		return Enter(u, "cover", RandomFloat(1.2, 2.0));		// recarga a cubierto
	// Solo se mueve si en este sitio le estan castigando (y no acaba de moverse). Si no, sigue
	// disparando desde aqui, en vez de cambiar de sitio cada pocos segundos sin responder.
	// El de asalto aguanta mas en su sitio: esta para atraer el fuego.
	local hurt = u.stateHealth - u.ent.GetHealth() > u.life * ("armor" in Roles[u.role] ? ASSAULT_HURT : RELOCATE_HURT);
	if (hurt && !u.planted && !u.kneel && MayRelocate(u))
		return Enter(u, "cover", RandomFloat(1.2, 2.0));
	if (now > u.stateUntil)
	{
		u.stateUntil = now + RandomFloat(5.0, 8.0);
		u.stateHealth = u.ent.GetHealth();
	}
	if (now < u.nextMove)
		return;
	local from = u.ent.GetOrigin();
	local d = u.target.GetOrigin() - from;
	d.z = 0;
	d.Norm();
	local dest = from;
	local mate = null;
	foreach (o in Units)
		if (o != u && o.ent.IsValid() && (o.ent.GetOrigin() - from).Length() < 150) { mate = o.ent; break; }
	if (dist < KeepMin(u)) dest = from - d * 200;
	else if (mate != null)
	{
		local away = from - mate.GetOrigin();
		away.z = 0;
		away.Norm();
		dest = from + away * 160;
	}
	// El francotirador no da pasos laterales: dispara quieto y arrodillado.
	else if (!("sniper" in Roles[u.role]) && RandomInt(0, 2) == 0) dest = from + Vector(-d.y, d.x, 0) * (RandomInt(0, 1) ? 90 : -90);
	if (dest != from && (Crowded(dest, u, 70) || !StepOk(u, from, dest))) dest = from;
	GoTo(u, dest);
};

// Un paso corto en linea recta: sin pared por medio y con suelo transitable al llegar. Si no,
// el bot se queda corriendo contra la pared sin disparar.
FS.StepOk <- function(u, from, dest)
{
	local t = { start = from + Vector(0, 0, 24), end = dest + Vector(0, 0, 24), mask = MASK_SOLID, ignore = u.ent };
	TraceLine(t);
	return !t.hit && NavMesh.GetNavArea(dest + Vector(0, 0, 24), 64) != null;
};

// Solo uno a la vez se lanza encima (el de asalto, o quien lleve arma cuerpo a cuerpo);
// los demas lo cubren.
FS.CanCharge <- function(u)
{
	if (!(u.secondary.w.melee || "armor" in Roles[u.role]) || Time() < u.meleeBan)
		return false;
	foreach (o in Units)
		if (o.state == "charge") return false;
	return true;
};

FS.ThinkCharge <- function(u, dist)
{
	local now = Time();
	if (!u.visible)
	{
		if (now - u.lostSince > 1.5) Enter(u, "flank", 8.0);
		return;
	}
	if (now > u.stateUntil)
		return Enter(u, "cover", RandomFloat(1.5, 3.0));
	// El de asalto se para a tiro de escopeta; con arma cuerpo a cuerpo, pegado.
	local melee = u.secondary.w.melee;
	local stop = melee ? STRIKE_DIST : ASSAULT_STOP;
	if (!melee && dist < ASSAULT_STOP + 40)
		return Enter(u, "fire", RandomFloat(3.0, 4.5));
	if (now >= u.checkAt)
	{
		// Algo le corta el paso: deja de acercarse y dispara desde ahi.
		if (dist > (melee ? MELEE_RANGE : ASSAULT_STOP + 40) && dist > u.checkDist - 30)
		{
			u.meleeBan = now + 6.0;
			return Enter(u, "fire", 4.0);
		}
		u.checkAt = now + 1.2;
		u.checkDist = dist;
	}
	local away = u.ent.GetOrigin() - u.target.GetOrigin();
	away.z = 0;
	away.Norm();
	GoTo(u, u.target.GetOrigin() + away * stop, 0.2);
};

FS.ThinkCover <- function(u, dist, survivors)
{
	local now = Time();
	if (u.spot == null || (Stuck(u) && !Arrived(u)))
	{
		if (!MaySearch())
		{
			u.spot = null;		// otro ya busco en este repaso: lo busca en el siguiente (0,1 s)
			return;
		}
		u.spot = FindCover(u, survivors, 900, KeepMin(u));
		u.nextMove = 0.0;
		if (u.spot == null)
		{
			u.noCover = now + 3.0;
			return Enter(u, u.visible ? "fire" : "flank", 4.0);
		}
	}
	local there = Arrived(u);
	if (now > u.stateUntil + (there ? 0.0 : 5.0) && now >= u.primary.reloadUntil)
		return Enter(u, "flank", 8.0);
	// Lo encontraron: responde desde ahi en vez de buscar otro sitio.
	if (there && u.visible && dist >= KeepMin(u))
		return Enter(u, "fire", RandomFloat(5.0, 8.0));
	if (there && u.visible)
		u.spot = null;		// demasiado cerca: busca otro sitio
	else
		GoTo(u, there ? u.ent.GetOrigin() : u.spot);
};

FS.ThinkRetreat <- function(u, survivors)
{
	local now = Time(), here = u.ent.GetOrigin(), near = NearestDist(here, survivors);
	if (u.visible || now - u.hurtAt < 1.0)
		u.contactAt = now;
	if (!u.visible && now - u.lostSince > 1.0 && near > 400 && Hidden(here, survivors))
	{
		u.leave = u.exit;
		return;
	}
	// En un mapa abierto puede no haber donde esconderse: lejos de todos y un ciclo de especiales
	// entero sin contacto (y al menos 10 s desde que se retiro), se va igualmente.
	local wait = SpecialGap(), least = NoContact() + 10.0;
	if (now - u.contactAt > (wait > least ? wait : least) && near > 1200)
	{
		u.leave = u.exit;
		return;
	}
	// Con un jefe cerca no se revuelve, y si nadie le ha visto ni disparado en 3 s, tampoco:
	// sigue huyendo.
	if (now > u.stateUntil && (now < BossUntil || now - u.contactAt > 3.0))
		u.stateUntil = now + 15.0;
	if (now > u.stateUntil)
	{
		u.last = true;			// acorralado: pelea hasta el final
		u.contactAt = now;		// LostContact cuenta desde aqui
		return Enter(u, "fire", 4.0);
	}
	if (u.spot == null || Arrived(u) || Stuck(u))
	{
		if (!MaySearch())
		{
			u.spot = null;		// otro ya busco en este repaso: lo busca en el siguiente (0,1 s)
			return;
		}
		u.spot = FindCover(u, survivors, 1500, 600);
		if (u.spot == null)
			u.spot = FindCover(u, survivors, 1500, 300);
		u.nextMove = 0.0;
		if (u.spot == null)
			return;
	}
	GoTo(u, u.spot);
};

// Una emboscada acaba con la escuadra muerta o retirada, nunca con soldados rondando: mientras
// alguno sigue en ella el director no crea especiales (ver InAmbush). A donde va el que la deja:
// a la emboscada del refugio o, si ya estaba en ella, fuera del mapa.
FS.WithdrawTo <- function(u)
{
	return u.atRefuge ? "gone" : "final";
};

// Ya atacando, lleva NoContact() segundos sin ver a nadie ni recibir un tiro (la caza no da con
// ellos): se retira en vez de seguir buscando.
FS.LostContact <- function(u)
{
	local now = Time(), limit = NoContact();
	if (u.visible || now - u.hurtAt < 1.0 || now < StrikeTime(u))
		u.contactAt = now;
	if (u.index < 0 || now - u.contactAt < limit)
		return false;
	u.exit = WithdrawTo(u);
	u.goal = null;
	Enter(u, "retreat", 15.0);
	Log(format("#%d lleva %.0f s sin contacto: se retira", u.id, limit));
	return true;
};

// Mientras se acercan no delatan su posicion.
FS.MayFire <- function(u, dist)
{
	local now = Time();
	local strike = StrikeTime(u);
	if (now < strike && now - u.hurtAt > 1.0)
		return false;
	if (u.state == "fire" || u.state == "charge")
		return true;
	if (u.state == "rob")
		return !u.busy && now - u.hurtAt < 1.0;
	if (u.state == "retreat" && now < BossUntil)
		return dist < 250 && now - u.hurtAt < 1.5;		// solo se defiende
	if (u.state == "retreat")
		return dist < 250 || u.throwable != null;
	// Cambiando de sitio tambien dispara a quien tenga a la vista.
	if (u.forceThrow)
		return true;		// la molotov de cobertura
	// Retirandose a cubierto siguen disparando (fuego de supresion).
	if (u.state == "cover")
		return true;
	// Tras empezar el ataque, colocandose dispara a todo lo que tenga a tiro, para no parecer
	// pasivos en mapas abiertos. De lejos y moviendose apenas aciertan (ver SpreadScale): es
	// fuego de presion.
	if (u.state == "flank")
		return now >= strike ? dist <= Range(u) : dist < FlankMax(u) - 100;
	return dist < 300 || now - u.hurtAt < 1.5;
};
