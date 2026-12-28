// Fallen Squad - puertas: abrir o romper las que cortan el paso.

local FS = ::FallenSquad;

// Puertas (ver BashDoor): una de 1000 de vida cae en 4 golpes, unos 3 s.
FS.DOOR_SEEK <- 130;		// atascado con el centro de una puerta a esta distancia: va a por ella
FS.DOOR_NEAR <- 60;			// a esta la tiene pegada y la golpea
FS.DOOR_HIT <- 250;
FS.DOOR_GAP <- 0.8;
FS.DOOR_ANIM <- "Melee_Shove_Standing_Rifle";

// Una puerta cerrada le corta el paso (el infectado oculto no las abre): la revienta a
// culatazos, como hace un infectado. Solo si quiere ir a algun sitio, lleva un segundo sin
// acercarse y tiene la puerta cerca y hacia donde va. Ver DoorAction para cuales toca.
FS.BashDoor <- function(u)
{
	local now = Time(), here = u.ent.GetOrigin();
	if (u.door != null)
	{
		local far = u.door.IsValid() ? (u.door.GetCenter() - here).Length2D() : 0.0;
		if (!u.door.IsValid() || NetProps.GetPropInt(u.door, "m_eDoorState") != 0 || u.visible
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
	if (u.visible || now < u.doorProbe)
		return false;
	u.doorProbe = now + 0.5;
	// Sin acercarse a donde va: delante de una puerta el bot se queda quieto o da vueltas.
	local way = u.moveTo - here, gained = (u.moveTo - u.doorFrom).Length() - way.Length();
	u.doorFrom = here;
	if (gained > 15 || way.Length() < 100)
	{
		u.doorMiss = 0;
		return false;
	}
	if (++u.doorMiss < 2)
		return false;
	// La mas cercana: en un pasillo de habitaciones hay varias a mano y la que corta el paso es
	// la que tiene delante.
	local d = null, best = null, bestDist = DOOR_SEEK;
	while (d = Entities.FindByClassnameWithin(d, "prop_door_rotating", here, DOOR_SEEK + 60))
	{
		local to = d.GetCenter() - here, dist = to.Length2D();
		if (dist < bestDist && fabs(to.z) < 90 && way.Dot(to) > 0 && DoorAction(d) != null)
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
// llave, se queda cerrada. Las que el juego deja romper (m_takedamage 2 y con vida) las rompe;
// las demas solo las abre de un empujon y solo si no tienen nombre: una puerta con nombre suele
// ser parte de un evento del mapa. Las del refugio son de otra clase y no las toca.
FS.DoorAction <- function(d)
{
	if (NetProps.GetPropInt(d, "m_eDoorState") != 0 || NetProps.GetPropInt(d, "m_bLocked") != 0 || d.GetHealth() <= 0)
		return null;
	if (NetProps.GetPropInt(d, "m_takedamage") == 2)
		return "break";
	return d.GetName() == "" ? "open" : null;
};
