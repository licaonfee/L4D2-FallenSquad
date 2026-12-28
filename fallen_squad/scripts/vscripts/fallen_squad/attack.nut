// Fallen Squad - disparos y golpes.

local FS = ::FallenSquad;

// Como acaba cada disparo (u.shotOut, lo cuentan las pruebas): al aire o pasando de largo,
// contra la pared antes de llegar, contra otro soldado, contra un comun, a un superviviente
// que ya tenia el tope lleno, a un superviviente, y granada.
FS.SHOT_OUTCOMES <- ["aire", "pared", "companero", "comun", "tope", "impacto", "granada"];

// La bala paso rozando: silbido en el punto de su trayectoria mas cercano a la cabeza del
// jugador, asi se oye por que lado pasa.
FS.Whiz <- function(player, start, dir)
{
	if (!(player in Heat))
		Heat[player] <- { v = 0.0, t = Time(), miss = 0.0 };
	local now = Time();
	if (now - Heat[player].miss < 0.35)
		return;
	local head = player.EyePosition(), along = (head - start).Dot(dir);
	if (along < 100)
		return;
	local pass = start + dir * along;
	if ((pass - head).Length() > 120)
		return;		// demasiado lejos para oirla
	Heat[player].miss = now;
	local e = SpawnEntityFromTable("info_target", { origin = pass });
	if (!e) return;
	EmitAmbientSoundOn(NearMiss[RandomInt(0, NearMiss.len() - 1)], 0.8, 75, RandomInt(92, 108), e);
	DoEntFire("!self", "Kill", "", 1.0, null, e);
};

FS.Swing <- function(u, dist)
{
	local w = u.active.w;
	if (dist > MELEE_RANGE)
		return;
	u.nextShot = Time() + w.interval;
	local set = AnimSet(w);
	u.anim = "";
	PlayAnim(u, set.attack);
	u.attackUntil = Time() + set.time;
	if (w.sound != null)
		PlaySound(w.sound, u.ent);
	if (WallBetween(Eye(u.ent), u.target))
		return;
	local dmg = HitDamage(w.damage, u);
	u.target.TakeDamage(dmg, DMG_SLASH, u.ent);
	if (w.hit != null)
		PlaySound(w.hit, u.target);
	Debug("#" + u.id + " golpea con " + w.name + " a " + u.target + " por " + dmg);
};
FS.Shoot <- function(u)
{
	local s = u.active;
	local w = s.w;
	local start = Eye(u.ent);
	local aim = Chest(u.target) - start;
	aim.Norm();
	local right = aim.Cross(Vector(0, 0, 1));
	right.Norm();
	local up = right.Cross(aim);
	// Correr es una defensa: a plena carrera (220) la desviacion se duplica.
	local run = u.target.GetVelocity().Length2D() / 220.0;
	local spread = w.spread * (1.0 + (run < 1.0 ? run : 1.0)) * SpreadScale(u) / (Cfg.accuracy > 0.05 ? Cfg.accuracy : 0.05);

	if (w.launcher)
	{
		if (!LaunchGrenade(u, u.target.GetOrigin() + Vector(0, 0, 4), spread, false))
		{
			u.nextShot = Time() + 0.5;		// el arco no pasa: lo intenta en un momento
			u.shotOut <- -1;			// no ha disparado
			return;
		}
		u.shotOut <- 6;
		return AfterShot(u, aim);
	}

	// Como acaba el disparo, para las pruebas (el mejor de sus perdigones): ver SHOT_OUTCOMES.
	local hits = {}, miss = null, struck = false, out = 0;
	for (local i = 0; i < w.pellets; i++)
	{
		local dir = aim + right * RandomFloat(-spread, spread) + up * RandomFloat(-spread, spread);
		local t = { start = start, end = start + dir * 3000, mask = MASK_SHOT, ignore = u.ent };
		TraceLine(t);
		if (!t.hit || !("enthit" in t) || t.enthit == null)
		{
			miss = dir;
			continue;
		}
		local cls = t.enthit.GetClassname();
		if (cls != "player" && cls != "infected")
		{
			// Solo silba si llega a la altura del objetivo (no si se queda en una pared antes).
			if ((t.pos - start).Length() > (Chest(u.target) - start).Length() - 60)
				miss = dir;
			else if (out < 1)
				out = 1;
			continue;
		}
		if (!IsUnit(t.enthit))
			hits[t.enthit] <- (t.enthit in hits ? hits[t.enthit] : 0) + 1;
		else if (out < 2)
			out = 2;
	}
	foreach (victim, n in hits)
	{
		local survivor = victim.GetClassname() == "player" && victim.IsSurvivor();
		local dmg = HitDamage(w.damage * n, u);
		// Entre todos ya le han quitado lo que pueden por ahora: la bala pasa rozando.
		if (survivor)
		{
			// El tope cuenta el dano que llega de verdad (ver RealScale). El ultimo impacto que
			// cabe solo quita lo que queda: un cartucho a quemarropa no se sale del tope.
			local room = HeatRoom(victim), real = RealScale(u, victim);
			if (room < 1.0)
			{
				if (miss == null) miss = aim;
				if (out < 4) out = 4;
				Debug("#" + u.id + " tope de dano en " + victim);
				continue;
			}
			if (dmg * real > room)
				dmg = room / real;
			AddHeat(victim, dmg * real);
		}
		victim.TakeDamage(dmg, DMG_BULLET, u.ent);
		if (victim == u.target) struck = true;
		out = survivor ? 5 : out < 3 ? 3 : out;
		Debug("#" + u.id + " acierta a " + victim + " por " + dmg);
	}
	u.shotOut <- out;
	// Si no le dio, el objetivo oye la bala pasar (sabe que le disparan y desde donde).
	if (miss != null && !struck)
	{
		miss.Norm();
		Whiz(u.target, start, miss);
	}
	AfterShot(u, aim);
};

// Sonido, retroceso y fogonazo del disparo; cargador, rafagas y recarga.
FS.AfterShot <- function(u, aim)
{
	local s = u.active, w = s.w, start = Eye(u.ent);
	PlaySound(w.sound, u.ent);
	u.kickAt = Time();		// retroceso del arma (ver AimGun)
	if (u.flash != null && u.flash.IsValid())
	{
		local id = u.skel.LookupAttachment("muzzle_flash");
		u.flash.SetOrigin(id > 0 ? u.skel.GetAttachmentOrigin(id) : start + aim * 22);
		u.flash.SetForwardVector(aim);
		DoEntFire("!self", "Start", "", 0.0, null, u.flash);
		DoEntFire("!self", "Stop", "", 0.05, null, u.flash);
	}

	local now = Time();
	s.clip--;
	s.burst--;
	if (s.clip <= 0)
	{
		s.clip = w.clip;
		s.burst = NextBurst(w);
		s.reloadUntil = now + w.reload;
		PlaySound(w.launcher ? "weapons/grenade_launcher/grenadeother/grenade_launcher_shellin.wav" : "weapons/smg/gunother/smg_clip_in_1.wav", u.ent);
	}
	else if (s.burst <= 0)
	{
		s.burst = NextBurst(w) + (Suppressing(u) ? SUPPRESS_BURST : 0);
		// Mientras un companero cambia de sitio, los demas lo cubren con rafagas mas seguidas.
		u.nextShot = now + w.pause * RandomFloat(0.85, 1.35) * (CoveringFire(u) ? 0.6 : Suppressing(u) ? SUPPRESS_PAUSE : 1.0);
	}
	else
		u.nextShot = now + w.interval;
};
// Otro soldado a menos de radius de pos.
FS.MateNear <- function(u, pos, radius)
{
	foreach (o in Units)
		if (o != u && o.ent.IsValid() && (o.ent.GetOrigin() - pos).Length() < radius)
			return true;
	return false;
};

// Algun otro soldado ha recibido disparos de s hace menos de SUPPRESS_KEEP s.
FS.HitsMate <- function(u, s)
{
	local now = Time();
	foreach (o in Units)
		if (o != u && o.ent.IsValid() && o.hitBy == s && now - o.hitByAt < SUPPRESS_KEEP)
			return true;
	return false;
};

// El fusilero hace fuego de supresion sobre quien hiere a un companero: rafagas mas largas y
// seguidas para que ese superviviente se cubra o se lleve el castigo, y no el companero.
FS.Suppressing <- function(u)
{
	return u.role == "fusilero" && u.visible && u.target != null && u.target.IsValid() && HitsMate(u, u.target);
};
