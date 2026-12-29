// Fallen Squad - muerte, caida y cadaveres.

local FS = ::FallenSquad;

FS.Corpses <- [];			// { skel, body, until, z, vz, at }: soldados caidos (ver Fall)
FS.DIE_ANIM <- "Die_Standing";	// del esqueleto: cae de espaldas en menos de 1 s
FS.DROP_GRAVITY <- 800.0;		// la del juego (sv_gravity): caida del que muere en alto
FS.CORPSE_TIME <- 90.0;
FS.CORPSE_MAX <- 8;

// Al morir, el cuerpo oculto hace su animacion de muerte (invisible, por el desvanecido) y
// solo al acabarla cae como cadaver: el soldado desaparecia un segundo. Se deja ver en su
// lugar, que es el mismo modelo, y cae en vez de esfumarse. El arma de la mano queda en
// u.hand para soltarla desde alli.
FS.Reveal <- function(u)
{
	if (u.revealed || u.fallen)
		return;
	u.revealed = true;
	if (u.gun != null && u.gun.IsValid() && u.gunOn && u.active != null)
		u.hand = { cls = u.active.w.cls, pos = u.gun.GetOrigin(), ang = u.gun.GetAngles() };
	if (u.ent.IsValid())
	{
		// Ya es el modelo del soldado: basta con la skin que se dibuja (ver SKIN_HIDDEN).
		NetProps.SetPropFloat(u.ent, "m_fadeMinDist", -1.0);
		NetProps.SetPropFloat(u.ent, "m_fadeMaxDist", 0.0);
		MatchLook(u.ent, 0);
		DoEntFire("!self", "EnableShadow", "", 0.0, null, u.ent);
	}
	Remove(u.body);
	HideGun(u);
};

// Muerte por bala, golpe o explosion: el soldado visible cae de espaldas y se queda como
// cadaver. El cuerpo oculto haria su animacion de muerte (hasta 2 s de pie, tambaleandose)
// antes de dar el cadaver. Se borra mientras la hace, y asi el juego no crea su cadaver.
// El fuego sigue con Reveal (ver SurviveFire).
FS.Fall <- function(u)
{
	if (u.revealed || u.fallen)
		return;
	u.died = true;
	u.shotDead = true;
	u.fallen = true;
	if (u.gun != null && u.gun.IsValid() && u.gunOn && u.active != null)
		u.hand = { cls = u.active.w.cls, pos = u.gun.GetOrigin(), ang = u.gun.GetAngles() };
	HideGun(u);
	if (u.skel != null && u.skel.IsValid())
	{
		// Trepando, en una escalera o en el aire cae hasta el suelo mientras se desploma (ver
		// UpdateCorpses). El cadaver del juego no sirve ahi: el de un infectado que muere
		// trepando puede quedarse colgado en la pose de trepar.
		if (u.mode != null || u.climb != 0 || (u.ent.IsValid() && Climbing(u.ent) != null))
			u.dropZ = DropSpot(u);
		foreach (i in [0, 1, 2, 3, 4, 5])
			NetProps.SetPropFloatArray(u.skel, "m_flPoseParameter", 0.5, i);
		PlayAnim(u, DIE_ANIM);
		// Se congela en el ultimo fotograma: si acaba, vuelve a empezar.
		local seq = u.skel.LookupSequence(DIE_ANIM);
		if (seq >= 0)
			DoEntFire("!self", "SetPlaybackRate", "0", u.skel.GetSequenceDuration(seq) * 0.97, null, u.skel);
	}
	if (u.ent.IsValid())
		DoEntFire("!self", "Kill", "", 0.1, null, u.ent);
};

// Suelo bajo un soldado que muere trepando o en el aire. Pegado al muro, la linea hacia abajo
// puede empezar dentro de la pared: se prueba tambien un poco hacia atras, y el cuerpo se
// separa del muro hasta ahi.
FS.DropSpot <- function(u)
{
	local pos = u.skel.GetOrigin(), back = u.skel.GetForwardVector() * -1.0;
	back.z = 0;
	back.Norm();
	foreach (d in [0, 16, 32])
	{
		local p = pos + back * d;
		local t = { start = p + Vector(0, 0, 16), end = p - Vector(0, 0, 3000), mask = MASK_SOLID, ignore = u.ent };
		TraceLine(t);
		if (t.hit && !("startsolid" in t && t.startsolid))
		{
			u.skel.SetOrigin(Vector(p.x, p.y, pos.z));
			return t.pos.z;
		}
	}
	return pos.z;
};

// Los cadaveres de soldado se quitan pasado un rato, o si hay demasiados. El que murio en
// alto cae hasta el suelo (z) con la gravedad del juego.
FS.UpdateCorpses <- function()
{
	local now = Time();
	for (local i = Corpses.len() - 1; i >= 0; i--)
	{
		local c = Corpses[i];
		if (now > c.until || Corpses.len() > CORPSE_MAX || !c.skel.IsValid())
		{
			Remove(c.body);
			Remove(c.skel);
			Corpses.remove(i);
			continue;
		}
		if (c.z == null)
			continue;
		local o = c.skel.GetOrigin(), dt = now - c.at;
		c.at = now;
		c.vz += DROP_GRAVITY * dt;
		local z = o.z - c.vz * dt;
		if (z <= c.z)
		{
			z = c.z;
			c.z = null;
		}
		c.skel.SetOrigin(Vector(o.x, o.y, z));
	}
};

FS.Cleanup <- function(u)
{
	if (u.died)
		Reveal(u);		// si no se vio venir el golpe (fuego, redondeo de la vida)
	HideGun(u);
	Remove(u.healProp);
	if (u.died)
		DropEverything(u, u.hand);
	// Caido (Fall): el soldado visible es el cadaver.
	if (u.fallen && u.skel != null && u.skel.IsValid())
	{
		Remove(u.ent);
		Corpses.insert(0, { skel = u.skel, body = u.body, until = Time() + CORPSE_TIME, z = u.dropZ, vz = 0.0, at = Time() });
		u.skel = null;
		u.body = null;
		return;
	}
	// Al morir el juego crea el cadaver del cuerpo oculto, que es el mismo militar:
	// el soldado visible se retira para que no haya dos.
	Remove(u.body);
	Remove(u.skel);
};
