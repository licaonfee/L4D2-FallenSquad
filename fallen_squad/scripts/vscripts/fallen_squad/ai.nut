// Fallen Squad - repaso de cada soldado (UpdateUnit) y arma en la mano.

local FS = ::FallenSquad;

FS.SNIPER_HURT_FIRE <- 2.0;	// herido hace menos de esto, dispara sin esperar a asentar la punteria
FS.SNIPER_PISTOL <- 700;		// moviendose, con alguien a la vista mas cerca que esto, dispara la magnum

FS.UpdateUnit <- function(u, survivors)
{
	local now = Time();
	local ent = u.ent;
	u.aiming = false;

	if (now >= u.nextLook)
	{
		u.nextLook = now + 0.3;
		PickTarget(u, survivors);
	}
	if (u.target == null || !u.target.IsValid())
		return;

	// Con las manos en la pared no puede disparar, lanzar ni curarse (salvo enganchado, ver
	// ClimbStalled).
	if ((u.climb != 0 || Climbing(ent) != null) && !u.stalled)
	{
		local d = (u.target.GetOrigin() - ent.GetOrigin()).Length();
		Think(u, d, survivors);
		// Ya arriba del muro el cuerpo oculto acaba su trepada en el sitio (1-2 s): de pie,
		// dispara si tiene a quien.
		if (u.mode == "wall" && u.climbTop && !u.active.w.melee && u.visible && d <= Range(u) && MayFire(u, d)
			&& now - u.sawSince >= 0.7 && now >= u.nextShot && now >= u.active.reloadUntil)
			Shoot(u);
		return;
	}
	if (u.healEnd > 0.0)
	{
		// Se queda quieto curandose (es el momento de rematarlo), pero si le acribillan lo
		// deja para luego y se mueve.
		if (now >= u.healEnd)
			FinishHeal(u);
		else if (Pain(u) > u.life * PAIN_LIMIT)
			CancelHeal(u);
		else
			return;
	}
	if (TryStartHeal(u))
		return;
	if (BashDoor(u))
		return;

	local dist = (u.target.GetOrigin() - ent.GetOrigin()).Length();
	if (u.state != "retreat" && u.state != "rob")
		SeekWeapon(u, dist);
	Think(u, dist, survivors);
	if (u.leave != null)
		return;
	ChooseSlot(u, dist);
	// La molotov del francotirador: caido, atrincherado o cortar el paso.
	if (SniperMolotov(u, survivors))
		return;
	// Atrincherados fuera de su vista: el granadero los saca con la bomba (ver TryFlush).
	if (!u.visible && TryFlush(u, dist))
		return;
	if (!u.visible || dist > Range(u) || !MayFire(u, dist))
		return;

	u.aiming = true;
	Face(u);
	// Tiempo de reaccion al ver a alguien, para que no ataque al instante.
	if (now - u.sawSince < 0.7)
		return;
	if (TryThrow(u, dist))
		return;
	if (now < u.nextShot)
		return;
	// El francotirador con el rifle no dispara hasta tener la punteria asentada: menos disparos,
	// pero certeros (a su distancia, con la desviacion del principio fallaba casi todos). El
	// punto de su mira laser se va quedando quieto mientras tanto (ver Laser). Si le estan dando
	// no espera: cada impacto le quita punteria (ver Flinch) y se quedaria parado sin responder.
	if ("sniper" in Roles[u.role] && IsRifle(u.active.w) && AimProgress(u) < 1.0 && now - u.hurtAt > SNIPER_HURT_FIRE)
		return;
	// Con el rifle nunca dispara en marcha, ni herido: se planta y luego dispara (moviendose, la
	// desviacion x1,5 le hacia fallar casi todo). Herido en marcha sigue hacia su nido o su
	// cobertura, y moviendose no se queda parado recibiendo.
	if ("sniper" in Roles[u.role] && IsRifle(u.active.w) && u.moving)
		return;
	if (u.active.w.melee)
		Swing(u, dist);
	else if (now >= u.active.reloadUntil)
		Shoot(u);
};

// Cuerpo a cuerpo al cargar; magnum mientras recarga la principal; si no, la principal.
// Con el lanzagranadas, tambien magnum si el blanco esta cerca o junto a un companero.
FS.ChooseSlot <- function(u, dist)
{
	local now = Time();
	local slot = u.primary;
	if (u.secondary.w.melee)
	{
		if (u.state == "charge" && dist < 280)
			slot = u.secondary;
	}
	else if (now >= u.secondary.reloadUntil && (now < u.primary.reloadUntil
		|| (u.primary.w.launcher && (dist < GRENADE_MIN || MateNear(u, u.target.GetOrigin(), GRENADE_RADIUS)))))
		slot = u.secondary;
	// El francotirador no dispara el rifle en marcha (ver UpdateUnit): con alguien cerca, la magnum.
	else if ("sniper" in Roles[u.role] && u.moving && u.visible && dist < SNIPER_PISTOL && now >= u.secondary.reloadUntil)
		slot = u.secondary;
	if (slot != u.active)
	{
		Equip(u, slot);
		u.nextShot = now + 0.4;
	}
};
