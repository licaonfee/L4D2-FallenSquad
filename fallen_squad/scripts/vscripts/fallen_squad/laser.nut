// Fallen Squad - mira laser del francotirador.

local FS = ::FallenSquad;

FS.Laser <- function(u)
{
	local on = "sniper" in Roles[u.role] && u.aiming && u.gunOn && u.gun != null && u.gun.IsValid()
		&& u.active != null && IsRifle(u.active.w) && u.target != null && u.target.IsValid();
	local L = u.laser;
	if (!on)
	{
		if (L != null && L.on)
		{
			DoEntFire("!self", "TurnOff", "", 0.0, null, L.beam);
			DoEntFire("!self", "HideSprite", "", 0.0, null, L.dot);
			L.on = false;
		}
		return;
	}
	if (L == null || L.gun != u.gun || !L.beam.IsValid())
	{
		RemoveLaser(u);
		L = MakeLaser(u);
		if (L == null)
			return;
	}
	// De la boca del arma (o, si el modelo no la tiene, un poco por delante de la mano)...
	local from = L.muzzle > 0 ? u.gun.GetAttachmentOrigin(L.muzzle) : u.gun.GetOrigin() + u.gun.GetForwardVector() * 30;
	// ...al pecho del objetivo, con el temblor de la punteria. Se corta en la primera pared.
	local to = Chest(u.target), d = to - from, length = d.Norm(), t = Time();
	local side = d.Cross(Vector(0, 0, 1));
	side.Norm();
	local up = side.Cross(d);
	local sway = length * u.active.w.spread * SpreadScale(u) * 0.5;
	to = to + (side * sin(t * 3.1) + up * cos(t * 2.3)) * sway;
	local tr = { start = from, end = from + (to - from) * 1.02, mask = MASK_OPAQUE, ignore = u.ent };
	TraceLine(tr);
	if (tr.hit)
		to = tr.pos;
	L.from.SetOrigin(from);
	L.to.SetOrigin(to);
	L.dot.SetOrigin(to - d * 2);
	if (!L.on)
	{
		DoEntFire("!self", "TurnOn", "", 0.0, null, L.beam);
		DoEntFire("!self", "ShowSprite", "", 0.0, null, L.dot);
		L.on = true;
	}
};

FS.MakeLaser <- function(u)
{
	local pos = u.gun.GetOrigin(), a = UniqueString("fs_laser_a"), b = UniqueString("fs_laser_b");
	local from = SpawnEntityFromTable("info_particle_target", { targetname = a, origin = pos });
	local to = SpawnEntityFromTable("info_particle_target", { targetname = b, origin = pos });
	local beam = SpawnEntityFromTable("env_beam", { LightningStart = a, LightningEnd = b, texture = LASER_BEAM,
		BoltWidth = "0.6", NoiseAmplitude = "0", life = "0", renderamt = "110", rendercolor = "255 20 10",
		TextureScroll = "0", spawnflags = "0", origin = pos });
	local dot = SpawnEntityFromTable("env_sprite", { model = LIGHT, rendermode = "9", rendercolor = "255 20 10",
		renderamt = "255", scale = "0.08", GlowProxySize = "2", spawnflags = "0", origin = pos });
	if (!from || !to || !beam || !dot)
	{
		foreach (e in [from, to, beam, dot]) if (e) e.Kill();
		return null;
	}
	u.laser = { gun = u.gun, muzzle = u.gun.LookupAttachment("muzzle"), from = from, to = to, beam = beam, dot = dot, on = false };
	return u.laser;
};

FS.RemoveLaser <- function(u)
{
	if (u.laser == null)
		return;
	foreach (e in [u.laser.beam, u.laser.dot, u.laser.from, u.laser.to]) Remove(e);
	u.laser = null;
};
