// Fallen Squad - puertas: abrir o romper las que cortan el paso.

local FS = ::FallenSquad;

// Puertas (ver BashDoor): una de 1000 de vida cae en 4 golpes, unos 3 s.
FS.DOOR_SEEK <- 130;		// atascado con el centro de una puerta a esta distancia: va a por ella
FS.DOOR_NEAR <- 60;			// a esta la tiene pegada y la golpea
FS.DOOR_STILL <- 10;		// en medio segundo se ha movido menos que esto: esta parado
FS.DOOR_HIT <- 250;
FS.DOOR_GAP <- 0.8;
FS.DOOR_ANIM <- "Melee_Shove_Standing_Rifle";

// Una puerta cerrada le corta el paso (el infectado oculto no las abre): la revienta a
// culatazos, como hace un infectado. Solo si quiere ir a algun sitio, lleva un segundo sin
// acercarse y tiene la puerta cerca y hacia donde va. Ver DoorAction para cuales toca.
// Abierta o a medio abrir tambien le corta el paso (al retirarse a cubierto, por ejemplo): a
// esa, y a cualquiera viendo a un superviviente, solo va si esta parado, pegado a ella y la
// tiene entre el y donde va.
FS.BashDoor <- function(u)
{
	local now = Time(), here = u.ent.GetOrigin();
	if (u.door != null)
	{
		local far = u.door.IsValid() ? (u.door.GetCenter() - here).Length2D() : 0.0;
		if (!u.door.IsValid() || DoorAction(u.door) == null || (u.visible && far > DOOR_NEAR)
			|| far > DOOR_SEEK + 40 || (far > DOOR_NEAR && now > u.doorGive))
		{
			if (u.door.IsValid() && far > DOOR_NEAR)
				u.doorProbe = now + 4.0;		// no pudo llegar a ella
			// Cuenta de nuevo desde aqui: mientras golpeaba no avanzaba, y sin esto iria a por
			// la puerta de al lado nada mas romper esta.
			u.door = null;
			u.doorMiss = 0;
			u.doorFrom = here;
			u.nextMove = 0.0;
			return false;
		}
		// Primero se pega a la hoja; el bot no siempre llega solo, su camino puede no cruzarla.
		if (far > DOOR_NEAR)
		{
			if (now >= u.doorAt)
			{
				u.doorAt = now + 0.5;
				CommandABot({ cmd = 1, pos = DoorFront(u.door, here), bot = u.ent });
			}
			return true;
		}
		if (now >= u.doorAt)
		{
			u.doorAt = now + DOOR_GAP;
			u.anim = "";
			PlayAnim(u, DOOR_ANIM);
			u.attackUntil = now + 0.6;
			if (DoorAction(u.door) == "break")
				u.door.TakeDamage(DOOR_HIT, DMG_CLUB, u.ent);
			else
				DoEntFire("!self", "OpenAwayFrom", "!activator", 0.3, u.ent, u.door);
		}
		return true;
	}
	if (now < u.doorProbe)
		return false;
	u.doorProbe = now + 0.5;
	// Sin acercarse a donde va: delante de una puerta el bot se queda quieto o da vueltas.
	// Cerca de donde va se da por llegado, salvo que la puerta este en medio.
	local way = u.moveTo - here, gained = (u.moveTo - u.doorFrom).Length() - way.Length();
	u.doorStill = (here - u.doorFrom).Length() < DOOR_STILL ? u.doorStill + 1 : 0;
	u.doorFrom = here;
	if (gained > 15 || (way.Length() < 100 && DoorBetween(u, here, u.moveTo) == null))
	{
		u.doorMiss = 0;
		return false;
	}
	if (++u.doorMiss < 2)
		return false;
	// La mas cercana: en un pasillo de habitaciones hay varias a mano y la que corta el paso es
	// la que tiene delante.
	// Una cerrada la busca de lejos. Abierta o viendo a alguien, solo la que tiene pegada y en
	// medio del camino, y si lleva un segundo parado: rodeando una hoja abierta tampoco se acerca
	// a donde va, y la golpearia de paso.
	local stuck = u.doorStill >= 2 ? DoorBetween(u, here, u.moveTo) : null;
	local d = null, best = null, bestDist = DOOR_SEEK;
	while (d = Entities.FindByClassnameWithin(d, "prop_door_rotating", here, DOOR_SEEK + 60))
	{
		local to = d.GetCenter() - here, dist = to.Length2D();
		local closed = NetProps.GetPropInt(d, "m_eDoorState") == 0;
		local near = (closed && !u.visible) || (stuck != null && d.GetEntityIndex() == stuck.GetEntityIndex() && dist < DOOR_NEAR);
		if (near && dist < bestDist && fabs(to.z) < 90 && way.Dot(to) > 0 && DoorAction(d) != null)
		{
			best = d;
			bestDist = dist;
		}
	}
	if (best == null)
		return false;
	u.door = best;
	u.doorAt = now + 0.2;
	u.doorGive = now + 3.0;
	Debug("#" + u.id + " " + (DoorAction(best) == "break" ? "revienta" : "abre") + " una puerta");
	return true;
};

// Delante de la hoja, del lado en que esta el soldado.
FS.DoorFront <- function(d, here)
{
	local c = d.GetCenter(), f = d.GetForwardVector();
	f.z = 0;
	f.Norm();
	if (f.Dot(here - c) < 0)
		f = f * -1;
	return Vector(c.x, c.y, here.z) + f * 28;
};

// "break" si la puede reventar, "open" si solo la puede abrir, null si no la toca. Cerrada con
// llave, se queda cerrada. Las que el juego deja romper (m_takedamage 2 y con vida) las rompe,
// cerradas, abiertas o a medio abrir; las demas solo las abre de un empujon, si estan cerradas y
// no tienen nombre: una puerta con nombre suele ser parte de un evento del mapa. Las del refugio
// son de otra clase y no las toca.
FS.DoorAction <- function(d)
{
	if (NetProps.GetPropInt(d, "m_bLocked") != 0 || d.GetHealth() <= 0)
		return null;
	if (NetProps.GetPropInt(d, "m_takedamage") == 2)
		return "break";
	if (NetProps.GetPropInt(d, "m_eDoorState") != 0)
		return null;
	return d.GetName() == "" ? "open" : null;
};

// La puerta que hay en linea recta entre a y b (a la altura del pecho), o null.
FS.DoorBetween <- function(u, a, b)
{
	if ((b - a).Length() < 1)
		return null;
	local t = { start = a + Vector(0, 0, 40), end = b + Vector(0, 0, 40), mask = MASK_SOLID, ignore = u.ent };
	TraceLine(t);
	if (!t.hit || !("enthit" in t) || t.enthit == null || !t.enthit.IsValid())
		return null;
	return t.enthit.GetClassname() == "prop_door_rotating" ? t.enthit : null;
};
