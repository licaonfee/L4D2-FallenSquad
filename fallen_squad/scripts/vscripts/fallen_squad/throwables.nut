// Fallen Squad - arrojadizos: molotov, bomba, bilis y granadas del lanzagranadas.

local FS = ::FallenSquad;

FS.TryThrow <- function(u, dist)
{
	if (u.throwable == null)
		return false;
	// La molotov de cobertura se oye encender 2 s antes; si pasa mucho sin poder lanzarla, se vuelve a oir.
	if (u.forceThrow)
	{
		if (Time() < u.throwAt)
			return false;
		if (Time() > u.throwAt + 3.0)
		{
			// Tras tres avisos sin ocasion, la guarda: queda en el botin.
			if (u.lights >= 3)
			{
				u.forceThrow = false;
				u.throwable = null;
				u.loot.append(Item("weapon_molotov"));
				return ThrowFail(u, "sin ocasion, la guarda");
			}
			LightMolotov(u);
			return false;
		}
	}
	if (Time() < u.nextThrow || dist < ThrowMin[u.throwable] || dist > (u.forceThrow ? 1300 : 1000))
		return ThrowFail(u, "distancia " + dist.tointeger());
	u.nextThrow = Time() + (u.forceThrow ? 0.3 : 2.0);
	// Ni fuego ni bombas sobre los suyos.
	if (u.throwable != "bile")
		foreach (o in Units)
			if (o != u && o.ent.IsValid() && (o.ent.GetOrigin() - u.target.GetOrigin()).Length() < 300)
				return ThrowFail(u, "companero cerca del blanco");
	// La Witch la despiertan los supervivientes, no el fuego propio.
	if (NearWitch(u.target.GetOrigin(), 300) != null)
		return false;
	// En retirada lo lanza siempre, para cubrir la huida.
	if (u.state != "retreat" && !u.forceThrow && RandomInt(1, 100) > 40)
		return false;
	// El francotirador guarda su molotov para lo suyo (ver SniperMolotov).
	if ("sniper" in Roles[u.role] && !u.forceThrow)
		return false;
	return Lob(u, u.target.GetOrigin());
};

// Lanza en arco el arrojadizo que lleva hacia pos. false si algo corta el arco.
FS.Lob <- function(u, pos)
{
	// Tiro parabolico: fija el tiempo de vuelo y despeja la velocidad.
	local gravity = 600.0;
	local start = Eye(u.ent) + Vector(0, 0, 12);
	local d = pos - start;
	local time = 0.5 + d.Length2D() / 1000.0;
	local vel = Vector(d.x / time, d.y / time, d.z / time + 0.5 * gravity * time);

	// Si algo corta el arco (techo, marco, companero) caeria cerca: mejor no lanzar.
	local from = start;
	for (local i = 1; i <= 6; i++)
	{
		local k = time * i * 0.15;
		local to = start + vel * k - Vector(0, 0, 0.5 * gravity * k * k);
		local t = { start = from, end = to, mask = MASK_SOLID, ignore = u.ent };
		TraceLine(t);
		if (t.hit && (t.pos - pos).Length() > 120)
			return ThrowFail(u, "arco cortado en el tramo " + i);
		from = to;
	}

	local prop = SpawnEntityFromTable("prop_dynamic_override",
		{ model = Throwables[u.throwable], solid = "0", origin = start });
	if (!prop)
		return false;
	Projectiles.append({ kind = u.throwable, ent = prop, owner = u.ent, unit = u, pos = start, vel = vel,
		gravity = gravity, last = Time(), born = Time(), landed = false, explodeAt = 0.0, nextBeep = 0.0, light = null });
	Debug("#" + u.id + " lanza " + u.throwable);
	// Con otro de reserva espera un rato antes de lanzarlo; si no, se queda sin nada.
	if (u.extra > 0)
	{
		u.extra--;
		u.nextThrow = Time() + THROW_GAP;
	}
	else
		u.throwable = null;
	u.forceThrow = false;
	u.nextShot = Time() + 1.0;
	return true;
};

// Dispara una granada hacia pos con el desvio dado (tangente, como el de las balas): cae en un
// punto al azar alrededor. lob: en arco alto, por encima de lo que tape al blanco (TryFlush).
// false si el arco choca con algo lejos del blanco (estallaria a medio camino).
FS.LaunchGrenade <- function(u, pos, spread, lob)
{
	local start = Eye(u.ent) + Vector(0, 0, 4);
	local dist = (pos - start).Length2D();
	if (dist < GRENADE_MIN * 0.5)
		return false;
	local off = dist * spread;
	local goal = pos + Vector(RandomFloat(-off, off), RandomFloat(-off, off), 0);
	local g = GRENADE_GRAVITY;
	local time = lob ? 0.9 + dist / 900.0 : 0.15 + dist / GRENADE_SPEED;
	local d = goal - start;
	local vel = Vector(d.x / time, d.y / time, d.z / time + 0.5 * g * time);
	local from = start;
	for (local i = 1; i <= 8; i++)
	{
		local k = time * i * 0.125;
		local to = start + vel * k - Vector(0, 0, 0.5 * g * k * k);
		local t = { start = from, end = to, mask = MASK_SOLID, ignore = u.ent };
		TraceLine(t);
		if (t.hit && (t.pos - goal).Length() > GRENADE_RADIUS * 0.6)
			return false;
		if (t.hit)
			break;
		from = to;
	}
	local prop = SpawnEntityFromTable("prop_dynamic_override", { model = GRENADE_MODEL, solid = "0", origin = start });
	if (!prop)
		return false;
	Projectiles.append({ kind = "grenade", ent = prop, owner = u.ent, unit = u, pos = start, vel = vel, damage = u.active.w.damage,
		gravity = g, last = Time(), born = Time(), landed = false, explodeAt = 0.0, nextBeep = 0.0, light = null });
	Debug("#" + u.id + " dispara una granada" + (lob ? " en arco" : "") + " a " + dist.tointeger());
	return true;
};

FS.ThrowFail <- function(u, why)
{
	if (u.forceThrow)
		Debug("#" + u.id + " no puede lanzar: " + why);
	return false;
};

// Grita que va a lanzar: hay 2 s para ponerse a cubierto.
FS.LightMolotov <- function(u)
{
	u.throwAt = Time() + 2.0;
	u.lights++;
	local ent = u.skel != null && u.skel.IsValid() ? u.skel : u.ent;
	EmitAmbientSoundOn(MolotovCalls[RandomInt(0, MolotovCalls.len() - 1)], 1.0, 95, 85, ent);
	Debug("#" + u.id + " enciende la molotov");
};

FS.UpdateProjectiles <- function()
{
	UpdateHands();
	for (local i = Projectiles.len() - 1; i >= 0; i--)
	{
		local p = Projectiles[i];
		if (!p.ent.IsValid() || StepProjectile(p))
		{
			Remove(p.ent);
			Remove(p.light);
			Projectiles.remove(i);
		}
	}
};

// Devuelve true cuando el proyectil termino.
FS.StepProjectile <- function(p)
{
	local now = Time();
	local dt = now - p.last;
	p.last = now;
	if (!p.landed)
	{
		p.vel = p.vel - Vector(0, 0, p.gravity * dt);
		local next = p.pos + p.vel * dt;
		local t = { start = p.pos, end = next, mask = MASK_SOLID, ignore = p.owner.IsValid() ? p.owner : p.ent };
		TraceLine(t);
		if (t.hit)
		{
			local dir = p.vel * 1.0;
			dir.Norm();
			p.pos = t.pos - dir * 4;
			p.landed = true;
		}
		else
		{
			p.pos = next;
			// La granada vuela de punta; lo lanzado a mano, dando vueltas.
			if (p.kind == "grenade")
				p.ent.SetAngles(QAngle(-atan2(p.vel.z, p.vel.Length2D()) * 57.2958, atan2(p.vel.y, p.vel.x) * 57.2958, 0));
			else
				p.ent.SetAngles(QAngle((now - p.born) * 500 % 360, 0, 0));
		}
		p.ent.SetOrigin(p.pos);
		if (now - p.born > 6)
			return true;
		if (!p.landed)
			return false;

		if (p.kind == "grenade") { Explode(p, p.damage, GRENADE_RADIUS, GRENADE_STAGGER, true); return true; }
		if (p.kind == "molotov") { Ignite(p); return true; }
		if (p.kind == "bile") { Splash(p); return true; }

		// La bomba cae al suelo y avisa con pitidos antes de estallar.
		local g = { start = p.pos, end = p.pos - Vector(0, 0, 300), mask = MASK_SOLID, ignore = p.ent };
		TraceLine(g);
		if (g.hit)
			p.pos = g.pos + Vector(0, 0, 2);
		p.ent.SetOrigin(p.pos);
		p.explodeAt = now + PIPE_FUSE;
		p.light = SpawnEntityFromTable("env_sprite", { model = LIGHT, rendermode = "9", rendercolor = "255 30 20", renderamt = "255",
			scale = "0.25", GlowProxySize = "4", spawnflags = "0", origin = p.pos + Vector(0, 0, 6) });
	}
	if (now >= p.explodeAt) { Explode(p, PIPE_DAMAGE, PIPE_RADIUS, PIPE_RADIUS, false); return true; }
	// Pitidos cada vez mas seguidos, con un destello rojo en cada uno: hay tiempo de apartarse.
	if (now >= p.nextBeep)
	{
		local left = p.explodeAt - now;
		p.nextBeep = now + (left > 2.0 ? 0.6 : left > 1.0 ? 0.3 : 0.15);
		// El sonido dura 1 s: repetido sobre la misma entidad se pisaba y solo se oian dos.
		SoundAt("weapons/hegrenade/beep.wav", p.pos);
		if (p.light != null && p.light.IsValid())
		{
			DoEntFire("!self", "ShowSprite", "", 0.0, null, p.light);
			DoEntFire("!self", "HideSprite", "", 0.08, null, p.light);
		}
	}
	return false;
};

FS.SoundAt <- function(name, pos)
{
	local e = SpawnEntityFromTable("info_target", { origin = pos });
	if (!e) return;
	PlaySound(name, e);
	DoEntFire("!self", "Kill", "", 3.0, null, e);
};

FS.Ignite <- function(p)
{
	DropFire(p.pos + Vector(0, 0, 8));
	SoundAt("weapons/molotov/molotov_detonate_3.wav", p.pos);
};

FS.Splash <- function(p)
{
	SoundAt("weapons/ceda_jar/ceda_jar_explode.wav", p.pos);
	foreach (s in Survivors())
		if ((s.GetOrigin() - p.pos).Length() < 200 && !WallBetween(p.pos + Vector(0, 0, 20), s))
			s.HitWithVomit();
};

// damage: en el centro, baja hasta 0 en radius. Se tambalea quien este a menos de stagger.
// capped: cuenta para el tope de dano (la granada; la bomba no, porque avisa 4 s).
FS.Explode <- function(p, damage, radius, stagger, capped)
{
	// Efecto visual sin dano; el dano se aplica abajo para poder ajustarlo.
	local e = SpawnEntityFromTable("env_explosion", { origin = p.pos + Vector(0, 0, 8), iMagnitude = "100", spawnflags = "1" });
	if (e)
	{
		DoEntFire("!self", "Explode", "", 0.0, null, e);
		DoEntFire("!self", "Kill", "", 1.0, null, e);
	}
	SoundAt(p.kind == "grenade" ? "weapons/grenade_launcher/grenadefire/grenade_launcher_explode_" + RandomInt(1, 2) + ".wav"
		: "weapons/hegrenade/explode5.wav", p.pos);
	local unit = "unit" in p ? p.unit : null;
	foreach (s in Survivors())
	{
		local d = (s.GetOrigin() - p.pos).Length();
		if (d >= radius || WallBetween(p.pos + Vector(0, 0, 20), s))
			continue;
		local dmg = HitDamage(damage * (1.0 - d / radius), unit);
		if (capped)
		{
			local room = HeatRoom(s, BLAST_BURST), real = RealScale(unit, s);
			if (room < 1.0)
				continue;
			if (dmg * real > room)
				dmg = room / real;
			AddHeat(s, dmg * real);
		}
		s.TakeDamage(dmg, DMG_BLAST, p.owner.IsValid() ? p.owner : null);
		if (d < stagger)
			s.Stagger(p.pos);
		Debug("explosion de " + p.kind + " a " + d.tointeger() + " de " + s + ": " + dmg);
	}
};

// Uno lanza una molotov para frenar al grupo; los demas retroceden sin dejar de pelear. El
// francotirador en su nido de aparicion no: sigue cubriendo con el rifle desde alli.
FS.CoverMolotov <- function()
{
	local survivors = Survivors(), best = null, bestScore = 1e9;
	foreach (u in Units)
	{
		if (u.index < 0 || u.state == "retreat" || u.planted || u.kneel || !u.ent.IsValid())
			continue;
		local d = NearestDist(u.ent.GetOrigin(), survivors);
		local score = (d < ThrowMin.molotov ? ThrowMin.molotov - d : d > 1000 ? d - 1000 : 0) + (u.visible ? 0 : 300);
		if (score < bestScore) { best = u; bestScore = score; }
	}
	foreach (u in Units)
		if (u.index >= 0 && u.state != "retreat" && !u.planted && !u.kneel && u != best)
			Enter(u, "cover", RandomFloat(2.0, 3.0));
	if (best == null)
		return Log("cae uno: retroceden y siguen atacando");
	if (best.throwable != null)
		for (local i = 0; i <= best.extra; i++)
			best.loot.append(Item(best.throwable == "pipe" ? "weapon_pipe_bomb" : "weapon_molotov"));
	best.throwable = "molotov";
	best.extra = 0;
	best.forceThrow = true;
	best.nextThrow = 0.0;
	Enter(best, "fire", 5.0);		// se queda a tiro mientras la enciende
	LightMolotov(best);
	Log("cae uno: #" + best.id + " cubre con una molotov y retroceden sin dejar de atacar");
};

// El objetivo se esconde quieto tras algo que lo tapa: el granadero le dispara una granada en
// arco por encima, como mucho cada LOB_GAP; quien lleve una bomba de tubo (robada) se la lanza
// (TryThrow comprueba el arco; la bomba avisa 4 s). Lo acaba de ver: no adivina donde esta. No
// lo hacen contra quien se mueve.
FS.TryFlush <- function(u, dist)
{
	local now = Time();
	local launcher = u.primary.w.launcher;
	if ((u.throwable != "pipe" && !launcher) || now < StrikeAt || u.state == "retreat" || u.state == "rob"
		|| now - u.lostSince < 2.0 || now - u.lostSince > 10.0 || !Camping(u.target))
		return false;
	if (u.throwable == "pipe")
	{
		if (!TryThrow(u, dist))
			return false;
		Face(u);
		Log("#" + u.id + " lanza la bomba a un superviviente atrincherado");
		return true;
	}
	if (now < u.nextLob || now < u.nextShot || now < u.primary.reloadUntil || dist < GRENADE_MIN || dist > Range(u)
		|| MateNear(u, u.target.GetOrigin(), GRENADE_RADIUS) || NearWitch(u.target.GetOrigin(), 300) != null)
		return false;
	u.nextLob = now + 1.0;		// si el arco no pasa, lo vuelve a probar en un momento
	if (u.active != u.primary)
		Equip(u, u.primary);
	Face(u);
	local aim = u.target.GetOrigin() - Eye(u.ent);
	aim.Norm();
	if (!LaunchGrenade(u, u.target.GetOrigin() + Vector(0, 0, 4), u.primary.w.spread * 1.5 / (Cfg.accuracy > 0.05 ? Cfg.accuracy : 0.05), true))
		return false;
	u.nextLob = now + LOB_GAP;
	AfterShot(u, aim);
	Log("#" + u.id + " dispara una granada en arco a un superviviente atrincherado");
	return true;
};

// El francotirador lleva una molotov y la guarda para tres casos, por este orden: quemar a un caido
// que ve (y a quien vaya a levantarlo), sacar de su escondite al objetivo atrincherado (como
// TryFlush) y cortar el paso al grupo que avanza corriendo, delante del primero. Solo ya atacando,
// entre ThrowMin y SNIPER_THROW_MAX del sitio y sin companeros ni Witch cerca de donde cae.
FS.SNIPER_THROW_MAX <- 1300;
FS.SNIPER_CUT_SPEED <- 170;		// corriendo (a plena carrera, 220)
FS.SNIPER_CUT_AHEAD <- 250;		// a cuanto por delante del primero cae

FS.SniperMolotov <- function(u, survivors)
{
	local now = Time();
	if (u.throwable != "molotov" || u.forceThrow || !("sniper" in Roles[u.role]) || now < StrikeTime(u)
		|| now < u.nextThrow || u.state == "retreat" || u.state == "rob")
		return false;
	local eye = Eye(u.ent), here = u.ent.GetOrigin(), pos = null, why = null;
	foreach (s in survivors)
		if (s.IsIncapacitated() && CanSee(eye, u.ent, s))
		{
			pos = s.GetOrigin();
			why = "a un caido";
			break;
		}
	if (pos == null && u.target != null && u.target.IsValid() && !u.visible && now - u.lostSince > 2.0
		&& now - u.lostSince < 10.0 && Camping(u.target))
	{
		pos = u.target.GetOrigin();
		why = "a un superviviente atrincherado";
	}
	if (pos == null)
	{
		// El que va delante y corre hacia delante en el recorrido, a la vista.
		local lead = null, flow = -1.0;
		foreach (s in survivors)
		{
			local v = s.GetVelocity();
			v.z = 0;
			if (s.IsIncapacitated() || v.Length() < SNIPER_CUT_SPEED)
				continue;
			v.Norm();
			local ahead = s.GetOrigin() + v * SNIPER_CUT_AHEAD;
			local f = GetFlowPercentForPosition(s.GetOrigin(), false);
			if (f > flow && GetFlowPercentForPosition(ahead, false) > f && CanSee(eye, u.ent, s))
			{
				lead = ahead;
				flow = f;
			}
		}
		if (lead != null)
		{
			// Al suelo: la molotov tiene que caer donde van a pisar.
			local t = { start = lead + Vector(0, 0, 40), end = lead - Vector(0, 0, 200), mask = MASK_SOLID, ignore = u.ent };
			TraceLine(t);
			if (t.hit)
			{
				pos = t.pos;
				why = "para cortar el paso";
			}
		}
	}
	if (pos == null)
	{
		u.nextThrow = now + 0.5;		// buscar cuesta (recorrido, vista): como mucho cada 0,5 s
		return false;
	}
	local d = (pos - here).Length();
	if (d < ThrowMin.molotov || d > SNIPER_THROW_MAX || MateNear(u, pos, 300) || NearWitch(pos, 300) != null)
		return false;
	u.nextThrow = now + 1.0;		// si el arco no pasa, lo vuelve a probar en un momento
	if (!Lob(u, pos))
		return false;
	Log("#" + u.id + " lanza la molotov " + why);
	return true;
};
