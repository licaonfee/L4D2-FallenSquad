// Fallen Squad - objetivo de cada papel y punteria.

local FS = ::FallenSquad;

// Desafiantes pero justos. La punteria se asienta mientras mantienen al objetivo a la vista:
// la primera rafaga avisa mas que hiere. Disparar moviendose, a quien no les mira o recibiendo
// balas la empeora. Y entre todos no pueden quitarle a un superviviente mas de DPS_CAP por
// segundo (con CAP_BURST segundos de margen): lo que pase de ahi falla.
FS.AIM_SETTLE <- 1.6;		// segundos hasta la punteria plena, en Normal (menos en Experto)
FS.AIM_START <- 3.0;			// desviacion al empezar, multiplicada
// Ya asentada, mejor que la de la tabla de armas: quien se queda expuesto lo paga. Con el
// tope de dano y los avisos no llega a ser injusto (sin esto harian la mitad de dano).
FS.AIM_BEST <- 0.75;
FS.AIM_KEEP <- 0.6;			// parte de la punteria asentada que conservan al recibir un impacto
FS.SPREAD_MOVING <- 1.5;		// disparando mientras se mueven
FS.SPREAD_UNSEEN <- 1.4;		// el objetivo no los esta mirando
FS.SPREAD_COVERING <- 1.25;	// fuego de cobertura: mas rapido pero peor apuntado
FS.SNIPER_KNEEL_AIM <- 0.5;		// francotirador arrodillado sin nido (SniperKneel): desviacion multiplicada...
FS.SNIPER_KNEEL_SETTLE <- 0.6;	// ...y tiempo hasta asentar la punteria, multiplicado
FS.RIFLE_AIM <- 0.6;		// el fusilero apunta mejor que los demas (desviacion multiplicada) y moverse no le afecta
FS.SNIPER_PREY_KEEP <- 15;	// vida de ventaja que necesita otro superviviente para ser su nueva presa
FS.SNIPER_PREY_WAIT <- 2.0;	// segundos que espera a que su presa vuelva a asomar antes de apuntar a otro
FS.REACQUIRE <- 1.0;		// perder de vista al objetivo menos que esto no reinicia la reaccion ni la punteria
FS.HIT_BY_KEEP <- 1.5;	// segundos que responde a quien le acaba de disparar si no ve a su objetivo
FS.SUPPRESS_KEEP <- 3.0;	// fusilero: un superviviente que hirio a un companero hace menos de esto...
FS.SUPPRESS_PULL <- 1500;	// ...le atrae asi (puntuacion de TargetScore, si lo ve)...
FS.SUPPRESS_BURST <- 3;	// ...y le dispara rafagas con estas balas de mas...
FS.SUPPRESS_PAUSE <- 0.7;	// ...y pausas asi de cortas (multiplicadas)
// El fusilero reparte el dano, pero no a cualquier distancia: mas alla de RIFLE_REACH su arma
// falla casi todo, y cada unidad de mas cuenta RIFLE_FAR veces (ver TargetScore).
FS.RIFLE_REACH <- 600;
FS.RIFLE_FAR <- 3.0;

FS.PickTarget <- function(u, survivors)
{
	local best = null, bestScore = 1e9, bestSeen = false;
	if ("sniper" in Roles[u.role])
	{
		local p = SniperTarget(u, survivors);
		best = p.target;
		bestSeen = p.seen;
	}
	else foreach (s in survivors)
	{
		local seen = CanSee(Eye(u.ent), u.ent, s);
		local score = TargetScore(u, s, survivors, seen);
		if (score < bestScore) { best = s; bestScore = score; bestSeen = seen; }
	}
	local now = Time();
	// Le dispara alguien y a su objetivo no lo ve: responde a quien le dispara, si lo ve y lo
	// tiene a tiro. Si no, se quedaba quieto recibiendo esperando a que su objetivo asomara.
	local by = u.hitBy;
	if (!bestSeen && now - u.hitByAt < HIT_BY_KEEP && by != null && by.IsValid() && survivors.find(by) != null
		&& (by.GetOrigin() - u.ent.GetOrigin()).Length() <= Range(u) && CanSee(Eye(u.ent), u.ent, by))
	{
		best = by;
		bestSeen = true;
	}
	// Un parpadeo: el mismo objetivo vuelve a la vista antes de REACQUIRE s (lo tapan un momento
	// un coche, un poste, un companero). No vuelve a reaccionar ni a apuntar desde cero: si no,
	// con el objetivo asomando y escondiendose no llegaba a disparar nunca.
	local blink = bestSeen && !u.visible && best == u.aimTarget && now - u.lostSince < REACQUIRE;
	if (bestSeen && !u.visible && !blink)
	{
		// Le sorprenden por la espalda: tarda mas en reaccionar (rodearlos tiene premio).
		u.sawSince = now + (Behind(u, best) ? 0.5 : 0.0);
		u.huntStep = 0;
	}
	if (!bestSeen && u.visible)
		u.lostSince = now;
	// Objetivo nuevo, o lo recupera de vista: vuelve a apuntar desde el principio.
	if (bestSeen && ((!u.visible && !blink) || best != u.aimTarget))
	{
		u.aimTarget = best;
		u.aimSince = now > u.sawSince ? now : u.sawSince;
	}
	if (bestSeen)
		u.seenPos = best.GetOrigin();
	u.target = best;
	u.visible = bestSeen;
};

// Puntuacion de un superviviente como objetivo (menos es mejor), segun el papel. La base es la
// distancia, y preferir a quien ve: 4000 de castigo si no lo ve.
//   asalto: va a por el de pie con menos vida, para tumbarlo; lo caza aunque no lo vea.
//   fusilero: reparte el dano: evita al que ya apunta otro y prefiere a quien aun tiene margen
//     en el tope (ver HeatRoom), pero sin irse mas alla del alcance util de su arma (RIFLE_REACH).
//   granadero: donde haya mas supervivientes juntos (los que caben en la explosion). Si hay un
//     caido, a por el: la granada alcanza a quien intente levantarlo.
// El francotirador elige aparte (ver SniperTarget).
FS.TargetScore <- function(u, s, survivors, seen)
{
	local score = (s.GetOrigin() - u.ent.GetOrigin()).Length();
	local down = s.IsIncapacitated(), hp = down ? 0 : s.GetHealth() + s.GetHealthBuffer();
	local hurt = hp < 100 ? 100 - hp : 0;
	if (u.role == "asalto")
	{
		if (!seen) score += 1500;
		if (down) score += 3000;		// ya esta en el suelo: a por otro
		else score -= hurt * 25.0;		// hasta 2500 de ventaja con la vida a cero
	}
	else if (u.role == "fusilero")
	{
		if (!seen) score += 4000;
		if (down) score += 1500;
		foreach (o in Units)
			if (o != u && o.target == s && o.ent.IsValid())
				score += 500;
		score -= HeatRoom(s) * 30.0;	// con el tope vacio, unos 360 de ventaja en Normal
		// Fuego de supresion: va a por quien esta hiriendo a otro soldado (ver Suppressing).
		if (seen && HitsMate(u, s)) score -= SUPPRESS_PULL;
		local far = (s.GetOrigin() - u.ent.GetOrigin()).Length() - RIFLE_REACH;
		if (far > 0) score += far * RIFLE_FAR;
	}
	else if (u.role == "granadero")
	{
		if (!seen) score += 4000;
		if (down) score -= 2500;
		else
			foreach (o in survivors)
				if (o != s && (o.GetOrigin() - s.GetOrigin()).Length() < GRENADE_RADIUS)
					score -= 700;
	}
	else
	{
		// Sin papel conocido: se ceban con el mas herido (hasta 900 de ventaja).
		if (!seen) score += 4000;
		if (down) score += 1500;
		else score -= hurt * 9.0;
	}
	// Ya recibe todo lo que puede (ver Heated): mejor otro, si lo hay a la vista. Al granadero
	// no le importa: busca la explosion que alcance a mas.
	if (u.role != "granadero" && Heated(s)) score += 1200;
	// No cambia de objetivo por poco: cada cambio le obliga a apuntar de nuevo.
	if (s == u.target) score -= 250;
	return score;
};

// El francotirador va a por el superviviente con mas vida (los demas se ceban con el mas herido):
// asi no comparte objetivo con ellos, su presa no tiene ya el tope de dano lleno (ver Heated) y
// obliga a todos a curarse. Va a por ella aunque no la vea; si no la ve pero tiene a otro a tiro,
// dispara a ese mientras tanto (al mas cercano; si ya le apuntaba, sigue con el). Los caidos no
// son su presa mientras quede alguien de pie.
FS.SniperTarget <- function(u, survivors)
{
	local prey = null, preyHp = -1e9;
	foreach (s in survivors)
	{
		local hp = s.IsIncapacitated() ? -1000.0 : s.GetHealth() + s.GetHealthBuffer();
		if (s == u.prey) hp += SNIPER_PREY_KEEP;		// no cambia de presa por poco
		if (hp > preyHp) { prey = s; preyHp = hp; }
	}
	u.prey = prey;
	if (prey == null)
		return { target = null, seen = false };
	local eye = Eye(u.ent), here = u.ent.GetOrigin(), range = Range(u).tofloat();
	local preySeen = CanSee(eye, u.ent, prey), now = Time();
	if (preySeen && (prey.GetOrigin() - here).Length() <= range)
	{
		u.preySeenAt = now;
		return { target = prey, seen = true };
	}
	// La presa se ha tapado un momento: la espera antes de buscar otro (cambiar de objetivo le
	// obliga a apuntar de nuevo, y volver a ella, otra vez).
	if (u.target == prey && now - u.preySeenAt < SNIPER_PREY_WAIT)
		return { target = prey, seen = false };
	// La presa no esta a tiro (tapada o demasiado lejos): otro que si lo este, mientras tanto.
	local other = null, best = range;
	foreach (s in survivors)
	{
		if (s == prey || s.IsIncapacitated())
			continue;
		local d = (s.GetOrigin() - here).Length() - (s == u.target ? 300 : 0);
		if (d < best && CanSee(eye, u.ent, s)) { other = s; best = d; }
	}
	return other != null ? { target = other, seen = true } : { target = prey, seen = preySeen };
};

// El superviviente esta a la espalda del soldado (segun hacia donde mira el cuerpo visible).
FS.Behind <- function(u, player)
{
	if (u.yaw == null)
		return false;
	local d = player.GetOrigin() - u.ent.GetOrigin();
	d.z = 0;
	d.Norm();
	local a = u.yaw * 0.0174533;
	return d.x * cos(a) + d.y * sin(a) < -0.2;
};

// Un impacto le descoloca: conserva solo parte de lo que llevaba apuntado. Como mucho cada
// 0,5 s, para que el fuego continuo de cuatro supervivientes no lo deje sin punteria.
FS.Flinch <- function(u)
{
	local now = Time();
	if (now - u.aimHurtAt < 0.5)
		return;
	u.aimHurtAt = now;
	local done = now - u.aimSince, full = AimSettle();
	if (done > full) done = full;
	if (done > 0)
		u.aimSince = now - done * AIM_KEEP;
};

FS.AimSettle <- function() { return AIM_SETTLE / sqrt(Difficulty()); };

// Cuanto ha asentado la punteria sobre su objetivo: 0 al empezar, 1 o mas ya asentada.
// Escondidos esperando ya ven al objetivo, pero la punteria empieza a asentarse al lanzar el
// ataque: si no, la primera rafaga de la emboscada salia con punteria plena.
FS.AimProgress <- function(u)
{
	local strike = StrikeTime(u);
	local since = u.aimSince > strike ? u.aimSince : strike;
	return (Time() - since) / (AimSettle() * (u.kneel ? SNIPER_KNEEL_SETTLE : 1.0));
};

// Multiplicador de la desviacion del disparo (1 = la de la tabla de armas).
FS.SpreadScale <- function(u)
{
	local k = AimProgress(u);
	local mul = k >= 1.0 ? AIM_BEST : AIM_START - (AIM_START - AIM_BEST) * (k > 0 ? k : 0.0);
	local rifleman = u.role == "fusilero";
	if (rifleman) mul *= RIFLE_AIM;
	else if (u.moving) mul *= SPREAD_MOVING;
	if (u.kneel) mul *= SNIPER_KNEEL_AIM;
	if (!LooksAt(u.target, Eye(u.ent))) mul *= SPREAD_UNSEEN;
	if (CoveringFire(u)) mul *= SPREAD_COVERING;
	return mul;
};
