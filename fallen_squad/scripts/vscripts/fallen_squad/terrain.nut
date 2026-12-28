// Fallen Squad - terreno: sitios donde aparecer, esconderse y disparar, y el nido del francotirador.

local FS = ::FallenSquad;

// Al reaparecer tras recolocarse, distancia a pie que ya le habria dado tiempo a recorrer a partir
// de la cual no se comprueba el recorrido por la malla (ver CanArrive).
FS.ARRIVE_SEARCH_MAX <- 3000.0;
// Busquedas caras por repaso de la IA (0,1 s) para toda la escuadra: sitio de flanqueo, de
// cobertura o de aparicion (1,3-5 ms cada una en c1m3). Quien no tiene turno espera, como mucho
// unas decimas: asi el inicio del ataque no hace las cuatro a la vez.
FS.SEARCH_BUDGET <- 1;
FS.Searches <- 0;
FS.MaySearch <- function()
{
	if (Searches >= SEARCH_BUDGET)
		return false;
	Searches++;
	return true;
};
FS.CLIMB_COST <- 4.0;		// por unidad de altura que hay que subir para llegar a un sitio

// Nadie veria a alguien de pie en este punto.
FS.Hidden <- function(pos, survivors)
{
	foreach (s in survivors)
		foreach (z in [64, 20])
		{
			local t = { start = s.EyePosition(), end = pos + Vector(0, 0, z), mask = MASK_OPAQUE, ignore = s };
			TraceLine(t);
			if (!t.hit)
				return false;
		}
	return true;
};

// Otro soldado esta ahi o va hacia ahi, o es donde este se atasco hace poco (ver Stuck y Pinned).
FS.Crowded <- function(pos, me, radius)
{
	if (me != null && me.blockedPos != null && Time() < me.blockedUntil && (me.blockedPos - pos).Length() < 150)
		return true;
	foreach (u in Units)
		if (u != me && u.ent.IsValid()
			&& ((u.ent.GetOrigin() - pos).Length() < radius || (u.spot != null && (u.spot - pos).Length() < radius)))
			return true;
	return false;
};

FS.HasRoom <- function(pos)
{
	local t = { start = pos + Vector(0, 0, 18), end = pos + Vector(0, 0, 74), mask = MASK_SOLID };
	TraceLine(t);
	return !t.hit;
};

// Muestra al azar de zonas transitables, fuera de los refugios.
FS.AreasAround <- function(center, radius, count)
{
	local all = {}, list = [];
	NavMesh.GetNavAreasInRadius(center, radius, all);
	foreach (a in all)
		if (a.GetSizeX() >= 30 && a.GetSizeY() >= 30 && !a.HasSpawnAttributes(NAV_CHECKPOINT))
			list.append(a);
	// Elige count al azar intercambiando hacia el principio, sin cientos de remove (c1m3 tiene
	// ~950 zonas en 1500 u).
	local n = list.len();
	if (n > count)
	{
		for (local i = 0; i < count; i++)
		{
			local j = RandomInt(i, n - 1);
			local t = list[i]; list[i] = list[j]; list[j] = t;
		}
		list.resize(count);
	}
	return list;
};

// either: vale tambien si solo se puede ir en sentido contrario (el grupo esta en alto).
FS.PathOk <- function(area, pos, limit, either = false)
{
	local to = NavMesh.GetNearestNavArea(pos, 300, false, true);
	if (to == null)
		return false;
	local d = NavMesh.NavAreaTravelDistance(area, to, limit);
	if (either && d < 0)
		d = NavMesh.NavAreaTravelDistance(to, area, limit);
	return d >= 0 && d <= limit;
};

// Quien se recoloca en pleno combate solo puede reaparecer donde le habria dado tiempo a
// llegar a pie. Los que se retiran al refugio no pasan por aqui (ver Ambush).
FS.CanArrive <- function(m, area, pos)
{
	if (!("from" in m))
		return true;
	local reach = (Time() - m.since) * MaxSpeed(m.health, m.life);
	if ((pos - m.from).Length() > reach)
		return false;
	// La busqueda por la malla cuesta mas cuanto mayor es reach, que crece mientras espera: en
	// c1m3 llego a 39 ms por intento. Con tanto tiempo ya habria llegado: basta la linea recta.
	if (reach > ARRIVE_SEARCH_MAX)
		return true;
	local start = NavMesh.GetNearestNavArea(m.from, 500, false, false);
	if (start == null)
		return false;
	local d = NavMesh.NavAreaTravelDistance(start, area, reach);
	return d >= 0 && d <= reach;
};

FS.ByScore <- function(a, b) { return a.score <=> b.score; };

// Penalizacion por subir: para llegar a un sitio alto casi siempre hay que trepar, y
// trepando ni disparan ni se cubren. Un escalon o una rampa suave no cuentan.
FS.ClimbCost <- function(up, cost)
{
	return up > 48 ? up * cost : 0.0;
};

// Aparicion: oculto, a media distancia y, si se puede, por delante del grupo. Tras un rush, la del
// refugio aparece ya junto a la puerta: el grupo aun esta lejos (ver RUSH_REFUGE).
FS.FindAmbushPos <- function(survivors, final, m)
{
	local lead = survivors[0], progress = -1.0;
	foreach (s in survivors)
	{
		local f = GetFlowPercentForPosition(s.GetOrigin(), false);
		if (f > progress) { progress = f; lead = s; }
	}
	// El francotirador aparece ya en un nido si lo hay (ver FindSniperNest).
	m.nestSpawn <- null;
	if (!final && "sniper" in Roles[m.role])
	{
		local n = FindSniperNest(survivors, lead, progress, m);
		if (n != null)
		{
			m.nestSpawn = n;
			return n.pos + Vector(0, 0, 4);
		}
	}
	local list = [];
	local door = final && Rushed && DoorOut != null;
	foreach (a in AreasAround(door ? DoorOut : lead.GetOrigin(), door ? 1000 : 1500, 120))
	{
		local pos = a.GetCenter();
		local near = NearestDist(pos, survivors);
		if (near < 450)
			continue;
		local score = fabs(near - 700);
		if (final && FinalPos != null && FinalPos != false)
		{
			score = (pos - FinalPos).Length();
			// Tras un rush, mejor con la puerta del refugio a tiro: fuego cruzado sobre la entrada.
			if (Rushed && score < 1000 && WallAt(pos, DoorOut))
				score += 600;
		}
		else
		{
			local flow = GetFlowPercentForPosition(pos, false);
			if (flow < progress - 3) score += 800;
		}
		list.append({ area = a, pos = pos, score = score });
	}
	list.sort(ByScore);
	// Mejor desde donde pueda llegar a pie; si no, desde donde al menos dispare.
	local tries = 0, spare = null;
	foreach (c in list)
	{
		if (Crowded(c.pos, null, 250))
			continue;
		if (++tries > 40)
			break;
		if (!Hidden(c.pos, survivors) || !HasRoom(c.pos) || !CanArrive(m, c.area, c.pos))
			continue;
		if (PathOk(c.area, lead.GetOrigin(), 2000.0))
			return c.pos + Vector(0, 0, 4);
		if (spare == null && PathOk(c.area, lead.GetOrigin(), 3000.0, true))
			spare = c.pos + Vector(0, 0, 4);
	}
	return spare;
};

// Nido donde aparece el francotirador: escondido de donde estan ahora los supervivientes, pero con
// linea de tiro al camino que van a seguir (zonas entre SNIPER_ROUTE_FROM y SNIPER_ROUTE_TO % mas
// adelante que el primero; ve al menos SNIPER_ROUTE_SEEN de las SNIPER_ROUTE_POINTS elegidas). A su
// distancia de tiro, lejos de las escopetas, y lo mas alto posible. Asi no tiene que ir a ningun
// sitio en pleno combate: espera quieto a que el grupo entre en su linea de tiro (ver ThinkFlank).
FS.SNIPER_NEST_NEAR <- 900;
FS.SNIPER_NEST_FAR <- 2000;
FS.SNIPER_ROUTE_FROM <- 4.0;
FS.SNIPER_ROUTE_TO <- 14.0;
FS.SNIPER_ROUTE_POINTS <- 4;
FS.SNIPER_ROUTE_SEEN <- 2;
FS.SNIPER_NEST_TRIES <- 24;
FS.SNIPER_NEST_WAIT <- 14.0;	// en su nido de aparicion, sin haber visto a nadie, espera esto tras el ataque (menos que NoContact)
FS.FindSniperNest <- function(survivors, lead, progress, m)
{
	local leadPos = lead.GetOrigin(), route = [], list = [];
	foreach (a in AreasAround(leadPos, SNIPER_NEST_FAR + 200, 160))
	{
		local pos = a.GetCenter(), flow = GetFlowPercentForPosition(pos, false);
		if (flow >= progress + SNIPER_ROUTE_FROM && flow <= progress + SNIPER_ROUTE_TO)
			route.append({ pos = pos, score = flow });
		local near = NearestDist(pos, survivors), height = pos.z - leadPos.z;
		if (near < SNIPER_NEST_NEAR || near > SNIPER_NEST_FAR || height < -SNIPER_NEST_LOW || flow < progress)
			continue;
		local score = (fabs(near - (SNIPER_NEST_NEAR + SNIPER_NEST_FAR) * 0.5) * 0.5
			- (height > SNIPER_PERCH_UP ? SNIPER_PERCH_UP : height > 0 ? height : 0) * SNIPER_UP_WEIGHT);
		list.append({ area = a, pos = pos, score = score, height = height, near = near });
	}
	if (route.len() < SNIPER_ROUTE_SEEN)
		return null;
	// Puntos del camino repartidos a lo largo del tramo.
	route.sort(ByScore);
	local points = [], step = route.len() / SNIPER_ROUTE_POINTS.tofloat();
	for (local i = 0; i < SNIPER_ROUTE_POINTS && i < route.len(); i++)
		points.append(route[(i * step).tointeger()].pos + Vector(0, 0, 40));
	list.sort(ByScore);
	local tries = 0;
	foreach (c in list)
	{
		if (Crowded(c.pos, null, 250))
			continue;
		if (++tries > SNIPER_NEST_TRIES)
			break;
		if (!Hidden(c.pos, survivors) || !HasRoom(c.pos) || !CanArrive(m, c.area, c.pos))
			continue;
		local eye = c.pos + Vector(0, 0, 60), seen = 0;
		foreach (p in points)
		{
			local t = { start = eye, end = p, mask = MASK_OPAQUE };
			TraceLine(t);
			if (!t.hit) seen++;
		}
		if (seen < SNIPER_ROUTE_SEEN || !PathOk(c.area, leadPos, 3000.0, true))
			continue;
		c.seen <- seen;
		c.of <- points.len();
		return c;
	}
	return null;
};

// Sitio alrededor del objetivo, lejos de su mirada y en un lado que no cubra ya
// otro soldado. wait: para acechar escondido; si no, con linea de tiro.
FS.FindFlank <- function(u, survivors, wait)
{
	local target = u.target;
	local center = target.GetOrigin(), from = u.ent.GetOrigin();
	local look = target.EyeAngles().Forward();
	look.z = 0;
	look.Norm();
	local witch = Cfg.attack_with_witch ? NearWitch(center, 700) : null;
	local list = [];
	local sniper = "sniper" in Roles[u.role];
	local assault = !wait && "armor" in Roles[u.role];
	foreach (a in AreasAround(center, FlankMax(u) + 50, sniper ? 140 : 80))
	{
		local pos = a.GetCenter();
		local d = pos - center;
		local dist = d.Length();
		if (dist < KeepMin(u) + 30 || dist > FlankMax(u) || NearFire(pos, 150))
			continue;
		local height = d.z;
		// El nido no queda por debajo de su objetivo.
		if (sniper && !wait && height < -SNIPER_NEST_LOW)
			continue;
		d.z = 0;
		d.Norm();
		local score = (pos - from).Length() + ClimbCost(pos.z - from.z, sniper ? CLIMB_COST * 0.5 : CLIMB_COST);
		// El francotirador busca quedar lejos y en alto, fuera del alcance de las escopetas. La altura
		// pesa mucho (hasta SNIPER_PERCH_UP): si no, los sitios altos no entraban entre los que compara.
		if (sniper)
			score -= (dist - KeepMin(u)) * 0.6 + (height > SNIPER_PERCH_UP ? SNIPER_PERCH_UP : height > 0 ? height : 0) * SNIPER_UP_WEIGHT;
		local front = look.Dot(d);
		// El asalto atacando busca justo eso, ponerse de frente y a la vista (es la distraccion);
		// los demas, de frente solo si no hay otra cosa.
		if (assault)
			score -= 600 * front;
		else if (front > 0.3)
			score += 900 * front;
		if (witch != null)
		{
			if ((witch.GetOrigin() - pos).Length() < 150) score += 1500;	// ni ellos se le acercan
			else if (BehindWitch(pos, center, witch)) score -= 1000;
		}
		foreach (o in Units)
			if (o != u && o.spot != null && o.target == target)
			{
				local b = o.spot - center;
				b.z = 0;
				b.Norm();
				if (b.Dot(d) > 0.7) score += 350;
			}
		// Evita cruzar por delante del objetivo para llegar (el asalto no lo evita).
		if (!assault && (from + (pos - from) * 0.5 - center).Length2D() < 200) score += 500;
		list.append({ area = a, pos = pos, score = score });
	}
	list.sort(ByScore);
	// Para disparar prefiere una esquina: un sitio con cobertura a un paso.
	local tries = 0, spare = null, perches = [];
	foreach (c in list)
	{
		if (Crowded(c.pos, u, 260))
			continue;
		if (++tries > (sniper ? 45 : 20))
			break;
		if (NearestDist(c.pos, survivors) < KeepMin(u))
			continue;
		if (!(wait ? Hidden(c.pos, survivors) : sniper ? SeesAny(c.pos + Vector(0, 0, 60), u.ent, survivors) : CanSee(c.pos + Vector(0, 0, 60), u.ent, target))
			|| !PathOk(c.area, from, sniper ? (wait ? 3200.0 : SNIPER_NEST_REACH) : 2000.0))
			continue;
		// El francotirador no necesita esquina: le basta la distancia. Entre los primeros sitios
		// validos elige el mas alto e inaccesible (ver PerchBonus).
		if (sniper && !wait)
		{
			perches.append(c);
			if (perches.len() >= SNIPER_PERCH_TRIES)
				break;
			continue;
		}
		if (wait || HasCorner(c.pos, target))
			return c.pos;
		if (spare == null)
			spare = c.pos;
	}
	local best = null, bestScore = 1e9;
	foreach (c in perches)
	{
		local score = c.score - PerchBonus(c, center);
		if (score < bestScore) { best = c; bestScore = score; }
	}
	if (best == null)
		return spare;
	Log(format("#%d elige nido: %.0f u por encima, rodeo a pie %.0f u (de %d sitios)", u.id, best.pos.z - center.z, best.detour, perches.len()));
	return best.pos;
};

// El francotirador quiere un nido: alto y dificil de alcanzar a pie. La altura ya cuenta en FindFlank
// (SNIPER_UP_WEIGHT por unidad, hasta SNIPER_PERCH_UP); aqui, entre los mejores, el rodeo que tendrian
// que dar los supervivientes para llegar andando (sin camino en el limite, el rodeo maximo). Solo para
// unos pocos: la busqueda por la malla es cara.
FS.SNIPER_PERCH_TRIES <- 8;
FS.SNIPER_PERCH_UP <- 700;
FS.SNIPER_UP_WEIGHT <- 2.5;
FS.SNIPER_DETOUR_MAX <- 1500;
FS.SNIPER_LOST <- 5.0;		// en su nido, sin ver a nadie, espera esto antes de buscar otro
FS.SNIPER_NEST_RUSH <- 5.0;	// camino de su nido, segundos como mucho sin pararse a disparar
FS.SNIPER_NEST_REACH <- 1000.0;	// camino a pie como mucho hasta un nido nuevo (llega en ~5 s)
FS.SNIPER_NEST_LOW <- 60;		// un nido no queda mas bajo que esto respecto a su objetivo
FS.PerchBonus <- function(c, center)
{
	local bonus = 0.0;
	local start = NavMesh.GetNearestNavArea(center, 300, false, true);
	if (start != null)
	{
		local direct = (c.pos - center).Length(), limit = direct * 3.0 + 1000.0;
		local walk = NavMesh.NavAreaTravelDistance(start, c.area, limit);
		local detour = walk < 0 ? limit - direct : walk - direct;
		if (detour < 0) detour = 0.0;
		c.detour <- detour;
		bonus += (detour > SNIPER_DETOUR_MAX ? SNIPER_DETOUR_MAX : detour) * 0.5;
	}
	else
		c.detour <- 0.0;
	return bonus;
};

// Desde aqui tiene a tiro a algun superviviente.
FS.SeesAny <- function(pos, ignore, survivors)
{
	foreach (s in survivors)
		if (CanSee(pos, ignore, s))
			return true;
	return false;
};

// Apartandose un paso a un lado, algo del mapa lo tapa del objetivo.
FS.HasCorner <- function(pos, target)
{
	local d = target.GetOrigin() - pos;
	d.z = 0;
	d.Norm();
	foreach (k in [90, -90, 150, -150])
	{
		local side = pos + Vector(-d.y, d.x, 0) * k;
		if (!WallAt(pos, side) && WallBetween(side + Vector(0, 0, 60), target))
			return true;
	}
	return false;
};

// Sitio oculto mas cercano que quede al menos a minDist de los supervivientes.
FS.FindCover <- function(u, survivors, radius, minDist)
{
	local from = u.ent.GetOrigin(), here = NearestDist(from, survivors);
	local list = [];
	foreach (a in AreasAround(from, radius, 100))
	{
		local pos = a.GetCenter();
		local near = NearestDist(pos, survivors);
		if (near < minDist || NearFire(pos, 150))
			continue;
		local score = (pos - from).Length() + ClimbCost(pos.z - from.z, CLIMB_COST);
		if (near < here) score += (here - near) * 2;	// no huye hacia ellos
		list.append({ area = a, pos = pos, score = score });
	}
	list.sort(ByScore);
	local tries = 0;
	foreach (c in list)
	{
		if (Crowded(c.pos, u, 180))
			continue;
		if (++tries > 30)
			break;
		if (Hidden(c.pos, survivors) && PathOk(c.area, from, radius * 2.0))
			return c.pos;
	}
	return null;
};
