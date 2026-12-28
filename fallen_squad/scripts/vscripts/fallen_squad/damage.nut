// Fallen Squad - dano: el que reciben (topes, chaleco, fuego) y el que hacen (escala y tope por superviviente).

local FS = ::FallenSquad;

// Castigo reciente (ver Pain): se olvida a PAIN_FADE de la vida por segundo; pasado
// PAIN_LIMIT sin ver a quien le dispara, se mueve (ver UnderFire).
FS.PAIN_FADE <- 0.04;
FS.PAIN_LIMIT <- 0.08;
FS.DPS_CAP <- 12.0;			// en Normal; crece menos que el dano: Facil 8,5, Avanzado 14,7, Experto 19
FS.CAP_BURST <- 1.0;			// segundos de margen del tope (lo que puede entrar de golpe)
FS.Heat <- {};				// superviviente -> { v, t, miss }: dano reciente (ver Heated)

// u: el soldado que hace el dano (su papel lo ajusta con damage_<papel>); null = sin ajuste.
FS.HitDamage <- function(amount, u = null)
{
	local dmg = amount * Cfg.damage * Difficulty();
	local key = u != null && u.role in RoleEn ? "damage_" + RoleEn[u.role] : null;
	if (key != null && key in Cfg)
		dmg *= Cfg[key] / 100.0;
	return dmg < 1 ? 1.0 : dmg;
};

// Vida base de su papel (health_<papel>, en % de la de cada dificultad).
FS.RoleLife <- function(role)
{
	local key = role in RoleEn ? "health_" + RoleEn[role] : null;
	local pct = key != null && key in Cfg ? Cfg[key] : 100.0;
	local life = (MaxLife() * pct / 100.0).tointeger();
	return life < 10 ? 10 : life;
};

// Parte del dano que llega de verdad. En Avanzado y Experto el juego reduce a la mitad el dano
// de un infectado al que el superviviente no esta mirando; de frente llega entero, haya o no
// linea de vision. En Facil y Normal llega siempre entero.
FS.RealScale <- function(u, player)
{
	if (u == null || !u.ent.IsValid())
		return 1.0;
	local d = Convars.GetStr("z_difficulty").tolower();
	return (d == "hard" || d == "impossible") && !LooksAt(player, Eye(u.ent)) ? 0.5 : 1.0;
};

// Para el motor, un comun que toca fuego ya esta muerto. Se le cambia el cuerpo por
// otro con menos vida: arde por contacto y puede escapar de las llamas.
FS.SurviveFire <- function(u)
{
	// Se descuenta por tiempo (8 % por segundo), no por contacto: son varios por segundo.
	local now = Time(), burning = now - u.burnTick;
	if (burning > 0.5) burning = 0.25;
	local hp = (u.lastHealth - u.life * 0.08 * burning).tointeger();
	if (u.shotDead || Time() - u.burnAt > 0.5 || hp <= 0 || !u.ent.IsValid())
		return false;
	// El cuerpo nuevo arranca parado: se le adelanta el paso para que salga del fuego.
	local body = MakeBody(FleeStep(u, u.ent.GetOrigin(), burning) + Vector(0, 0, 2), hp, u.life);
	if (body == null)
		return false;
	u.burnTick = now;
	// Fuera de las llamas deja de arder, como un superviviente.
	if (!NearFire(body.GetOrigin(), 90))
		DoEntFire("!self", "Extinguish", "", 0.05, null, body);
	u.ent.Kill();
	u.ent = body;
	u.died = false;
	// Si ya se habia mostrado su muerte (Reveal), vuelve el soldado visible.
	if (u.revealed)
	{
		u.revealed = false;
		u.hand = null;
		MakeSoldierBody(u);
		local slot = u.active;
		u.active = null;
		Equip(u, slot);
	}
	u.lastHealth = hp;
	u.hurtAt = Time();
	u.nextMove = 0.0;
	Debug("#" + u.id + " arde: " + hp);
	if (u.state != "retreat" && u.state != "cover")
		Enter(u, "cover", 2.0);
	return true;
};

// Las llamas que hay ahora mismo en el mapa.
FS.FlameList <- [];
FS.FlamesAt <- -1.0;

// La llama pegada al cuerpo sigue quemando aunque haya salido del fuego.
FS.PutOutFlames <- function(u)
{
	if (Time() - u.burnAt > 3.0 || Time() - u.burnAt < 0.5 || NearFire(u.ent.GetOrigin(), 90))
		return;
	local f = null, list = [];
	while (f = Entities.FindByClassname(f, "entityflame"))
		if (f.GetMoveParent() == u.ent || (f.GetOrigin() - u.ent.GetOrigin()).Length() < 50)
			list.append(f);
	foreach (x in list)
		x.Kill();
};

FS.Flames <- function()
{
	if (Time() - FlamesAt < 0.5 && Time() >= FlamesAt)
		return FlameList;
	FlamesAt = Time();
	FlameList = [];
	local fire = null;
	while (fire = Entities.FindByClassname(fire, "inferno"))
		for (local i = NetProps.GetPropInt(fire, "m_fireCount") - 1; i >= 0; i--)
			FlameList.append(fire.GetOrigin() + Vector(NetProps.GetPropIntArray(fire, "m_fireXDelta", i),
				NetProps.GetPropIntArray(fire, "m_fireYDelta", i), NetProps.GetPropIntArray(fire, "m_fireZDelta", i)));
	return FlameList;
};

FS.NearFire <- function(pos, radius)
{
	foreach (f in Flames())
		if ((f - pos).Length() < radius)
			return true;
	return false;
};

// Un paso a la carrera hacia la salida mas corta de las llamas.
FS.FleeStep <- function(u, from, seconds)
{
	local best = null, bestDist = 1e9;
	foreach (a in AreasAround(from, 500, 40))
	{
		local c = a.GetCenter(), d = (c - from).Length();
		if (d < bestDist && d > 40 && !NearFire(c, 110) && !WallAt(from, c)) { best = c; bestDist = d; }
	}
	if (best == null)
		return from;
	local step = best - from, length = step.Norm(), reach = MaxSpeed(u.lastHealth, u.life) * seconds;
	local to = from + step * (reach < length ? reach : length);
	local g = { start = to + Vector(0, 0, 40), end = to - Vector(0, 0, 60), mask = MASK_WALLS };
	TraceLine(g);
	return g.hit && !("startsolid" in g && g.startsolid) ? g.pos : from;
};

// El motor avisa antes de restar la vida. Contra un comun, un golpe cuerpo a cuerpo
// quita toda la vida, la Magnum y la AWP la mitad y la escopeta pegada unos 460: se
// limita lo que quita cada disparo, devolviendo por adelantado el exceso.
FS.LimitDamage <- function(u, amount, type, attacker)
{
	local now = Time();
	if (type & 8) u.burnAt = now;			// ver SurviveFire
	// Le da un superviviente: el grupo esta peleando con la escuadra (ver Engaged).
	local by = GetPlayerFromUserID(attacker);
	if (by != null && by.IsValid() && by.IsSurvivor())
	{
		SquadHitAt = now;
		u.hitBy = by;		// ver PickTarget: si no ve a su objetivo, responde a este
		u.hitByAt = now;
	}
	local part = 0.15, melee = false;		// una bala
	if (type & 536870912) part = 0.35;		// todos los perdigones de un cartucho
	else if (type & 64) part = 0.45;		// explosion
	// Cuerpo a cuerpo: el juego manda la vida entera del comun (vida + 1) para matarlo de un
	// golpe. Las afiladas llegan con DMG_SLASH (4), las contundentes con DMG_CLUB (128) y la
	// motosierra con 67108864, un corte cada 0,1 s (por eso el tope por segundo, MELEE_RATE).
	else if (type & (4 | 128 | 67108864)) { part = MELEE_HIT; melee = true; }
	// Por atacante: dos que disparan a la vez no comparten el tope.
	if (!(attacker in u.hits) || now - u.hits[attacker].time > 0.08)
		u.hits[attacker] <- { time = now, total = 0.0 };
	local hit = u.hits[attacker];
	// Tope sobre la vida base: asi la vida extra del de asalto cuenta tambien contra armas fuertes.
	local baseLife = MaxLife();
	local room = baseLife * part - hit.total;
	// Y el cuerpo a cuerpo, ademas, por tiempo y entre todos: como mucho MELEE_RATE por segundo.
	// Con 4 golpes (25 % cada uno) un espadazo tras otro acababa con un mini jefe en 3 s.
	if (melee)
	{
		u.meleeV -= (now - u.meleeT) * baseLife * MELEE_RATE;
		if (u.meleeV < 0) u.meleeV = 0.0;
		u.meleeT = now;
		local spare = baseLife * MELEE_HIT - u.meleeV;
		if (spare < room) room = spare;
	}
	if (room < 0) room = 0.0;
	// El chaleco va despues del tope: si no, a quemarropa un cartucho de escopeta T2
	// superaba el tope aun reducido a la mitad y el chaleco no servia de nada.
	local capped = amount < room ? amount : room;
	hit.total += capped;
	if (melee)
		u.meleeV += capped;
	local dealt = capped * Armor(u, type, attacker);
	if (dealt > 0 && dealt >= u.ent.GetHealth())
	{
		if (!(type & 8))
			Fall(u);		// el soldado visible cae y queda como cadaver
		else
		{
			// Muere quemado: el cadaver sale del cuerpo oculto (Reveal, en Cleanup). Que caiga
			// donde y hacia donde estaba el soldado visible.
			if (u.yaw != null)
				u.ent.SetAngles(QAngle(0, u.yaw, 0));
			if (u.fol != null && (u.fol.pos - u.ent.GetOrigin()).Length() < 40)
				u.ent.SetOrigin(u.fol.pos);
		}
	}
	if (amount > dealt)
		u.ent.SetHealth((u.ent.GetHealth() + amount - dealt).tointeger());
};
// El chaleco del de asalto para parte de las balas que le llegan de frente (a 60 grados
// o menos de donde mira); por la espalda o los costados recibe todo. Suena a metal
// para que se note que hay que rodearlo. Devuelve la parte del dano que pasa.
FS.Armor <- function(u, type, attacker)
{
	if (!("armor" in Roles[u.role]) || !(type & (DMG_BULLET | 536870912)) || u.yaw == null)
		return 1.0;
	local who = GetPlayerFromUserID(attacker);
	if (who == null || !who.IsValid())
		return 1.0;
	local d = who.GetOrigin() - u.ent.GetOrigin();
	d.z = 0;
	d.Norm();
	local a = u.yaw * 0.0174533;
	if (d.x * cos(a) + d.y * sin(a) < 0.5)
		return 1.0;
	local now = Time();
	if (now - u.armorSound > 0.3)
	{
		u.armorSound = now;
		EmitAmbientSoundOn(ArmorSounds[RandomInt(0, ArmorSounds.len() - 1)], 0.8, 85, RandomInt(90, 110), u.ent);
	}
	local stop = Cfg.assault_armor / 100.0;
	return stop >= 1.0 ? 0.0 : stop <= 0.0 ? 1.0 : 1.0 - stop;
};

// Dano por segundo que puede recibir un superviviente entre todos; 0 = sin tope.
FS.DamageCap <- function()
{
	if (Cfg.damage_cap <= 0)
		return 0.0;
	return DPS_CAP * sqrt(Difficulty()) * Cfg.damage_cap / 100.0;
};

// Dano real que aun puede recibir ahora un superviviente. Cubo de DamageCap * CAP_BURST que
// se vacia a razon de DamageCap por segundo: en el peor caso, 12 de golpe y luego 12 por
// segundo en Normal (100 de vida aguantan unos 8 s con los cuatro acertando).
// burst: margen en segundos de tope (null = CAP_BURST; BLAST_BURST para una explosion).
FS.HeatRoom <- function(player, burst = null)
{
	if (burst == null)
		burst = CAP_BURST;
	local cap = DamageCap();
	if (cap <= 0)
		return 1e9;
	if (!(player in Heat))
		return cap * burst;
	local h = Heat[player], now = Time();
	h.v -= (now - h.t) * cap;
	if (h.v < 0) h.v = 0.0;
	h.t = now;
	return cap * burst - h.v;
};

// El superviviente ya recibio su parte: los disparos que le acierten ahora fallan.
FS.Heated <- function(player) { return HeatRoom(player) < 1.0; };

FS.AddHeat <- function(player, dmg)
{
	if (!(player in Heat))
		Heat[player] <- { v = 0.0, t = Time(), miss = 0.0 };
	Heated(player);
	Heat[player].v += dmg;
};

// Castigo reciente: el dano recibido, que se va olvidando a PAIN_FADE de la vida por segundo.
FS.Pain <- function(u)
{
	local p = u.pain - (Time() - u.painT) * u.life * PAIN_FADE;
	return p > 0 ? p : 0.0;
};

// Le estan dando y no ve a quien: no puede responder desde donde esta.
FS.UnderFire <- function(u)
{
	return !u.visible && Pain(u) > u.life * PAIN_LIMIT;
};
