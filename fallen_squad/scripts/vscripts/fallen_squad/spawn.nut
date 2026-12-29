// Fallen Squad - aparicion de un soldado: cuerpo oculto, esqueleto y uniforme.

local FS = ::FallenSquad;

// El infectado que hace de cuerpo: IA, vida y balas. No se ve.
FS.MakeBody <- function(pos, hp, life)
{
	local ent = SpawnEntityFromTable("infected", { origin = pos, angles = Vector(0, RandomInt(0, 359), 0) });
	if (!ent)
		return null;
	// SetModel tambien cambia el tipo de infectado (el antidisturbios, por ejemplo, solo recibe dano por
	// la espalda) y al comun corriente lo mata cualquier tiro a la cabeza: se le da el tipo
	// del caido, que no tiene ni lo uno ni lo otro.
	ent.SetModel(SOLDIER);
	NetProps.SetPropInt(ent, "m_Gender", GENDER_FALLEN);
	MatchLook(ent, SKIN_HIDDEN);
	// El desvanecido oculta el modelo pero no su sombra.
	DoEntFire("!self", "DisableShadow", "", 0.0, null, ent);
	ent.SetMaxHealth(life);
	ent.SetHealth(hp);
	// Los comunes ignoran EF_NODRAW y los modos de render, pero si respetan la
	// distancia de desvanecido. Conserva su tamano para recibir balas.
	NetProps.SetPropFloat(ent, "m_fadeMinDist", 1.0);
	NetProps.SetPropFloat(ent, "m_fadeMaxDist", 2.0);
	NetProps.SetPropFloat(ent, "m_flFadeScale", 1.0);
	return ent;
};

// El mismo aspecto que el cuerpo visible: sin el tinte oscuro al azar de los comunes ni
// otras piezas del modelo. Al morir se ve este cuerpo, y luego su cadaver (ver Reveal).
// skin: SKIN_HIDDEN mientras hace de cuerpo oculto; 0, la cara del cuerpo visible.
FS.MatchLook <- function(ent, skin)
{
	NetProps.SetPropInt(ent, "m_clrRender", -1);
	NetProps.SetPropInt(ent, "m_nBody", 0);
	NetProps.SetPropInt(ent, "m_nSkin", skin);
};

// m: datos del soldado (ver NewMember). index -1 = de prueba, fuera de la escuadra.
FS.Spawn <- function(pos, m)
{
	local ent = MakeBody(pos, m.health, m.life);
	if (!ent)
	{
		Log("ERROR: el juego no creo el infectado");
		return null;
	}
	local now = Time();
	local unit =
	{
		ent = ent, id = ++Counter, index = m.index, last = m.last, role = m.role
		throwable = m.throwable, extra = m.extra, heal = m.heal, loot = m.loot, life = m.life
		primary = m.primary, secondary = m.secondary, active = null
		nextShot = 0.0, nextThrow = now + 1.0, nextLob = 0.0, nextMove = 0.0, nextLook = 0.0
		target = null, visible = false, sawSince = 0.0, lostSince = now
		healEnd = 0.0, healProp = null, gun = null, flash = null, lowSince = 0.0
		goal = null, goalUntil = 0.0, nextLoot = 0.0, ignored = {}, wantsMelee = RandomInt(0, 1) == 1
		forceThrow = false, throwAt = 0.0, lights = 0, burnAt = -10.0, burnTick = -10.0, noCover = 0.0, shotDead = false, hits = {}, robEnt = null, robSince = 0.0, nextRob = 0.0, robbed = 0, busy = false, huntUntil = 0.0
		lastPos = pos, lastHealth = m.health, hurtAt = -10.0, died = false, hitBy = null, hitByAt = -99.0, nest = null, nestAt = -99.0, planted = false, rushStay = false, kneel = false, nestOkAt = 0.0
		// punteria (ver SpreadScale) y caza (ver ThinkFlank)
		aimTarget = null, aimSince = now, aimHurtAt = 0.0, seenPos = null, huntStep = 0
		meleeV = 0.0, meleeT = now		// dano cuerpo a cuerpo reciente (ver LimitDamage)
		// tacticas
		state = "flank", stateUntil = now + 8.0, stateHealth = m.health, spot = null, ready = false, leave = null, exit = "final", struck = false, chargeCall = 0.0
		atRefuge = "atRefuge" in m && m.atRefuge, contactAt = now
		door = null, doorAt = 0.0, doorGive = 0.0, doorProbe = 0.0, doorMiss = 0, doorFrom = pos, moveTo = pos, stallPos = pos, stallAt = now, stalled = false
		pain = 0.0, painT = now, pinnedAt = 0.0, blockedPos = null, blockedUntil = 0.0, healBan = 0.0
		checkAt = now + 1.5, checkPos = pos, checkDist = 99999.0, yieldUntil = 0.0, meleeBan = 0.0, relocAt = -99.0
		// aspecto
		skel = null, body = null, climb = 0, anim = "", attackUntil = 0.0, lastXY = pos, lastStep = now, budget = 0.0, moving = false, aiming = false,
		vel = Vector(0, 0, 0), yaw = null, yawVel = 0.0, rate = 1.0, legRate = 1.0, shotRestart = 0.0, armorSound = 0.0, closeIn = 0.0
		fol = null, mode = null, climbSeq = "", climbZ = 0.0, climbH = 0, climbTopZ = 0.0, climbTop = false, climbOver = false, fallAt = 0.0, dropZ = null, kickAt = -10.0, gunOn = true
		revealed = false, fallen = false, hand = null, moveStart = 0.0, moveCand = 0.0, stopCand = 0.0, runGait = true, gaitCand = 0.0
		laser = null		// mira laser del francotirador (ver Laser)
		prey = null			// presa del francotirador: el superviviente con mas vida (ver SniperTarget)
		preySeenAt = -99.0	// cuando la tuvo a tiro por ultima vez
	};
	Dress(unit);
	Equip(unit, unit.primary);
	Units.append(unit);
	Log("aparece soldado #" + unit.id + " (" + m.role + ", " + m.primary.w.name + ", " + m.secondary.w.name + ", " + (m.throwable != null ? m.throwable : "-") + ", " + (m.heal != null ? m.heal : "-") + ") en " + pos.ToKVString());
	return ent;
};

// Infectado invisible (IA, vida, golpes) -> esqueleto de superviviente
// invisible (animaciones) -> cuerpo de soldado y arma.
FS.Dress <- function(u)
{
	local ent = u.ent;
	// Nombre unico: el cuerpo se engancha por nombre y no debe dar con un esqueleto viejo.
	local name = UniqueString("fs_skel_" + u.id + "_");
	u.skelName <- name;
	u.skel = SpawnEntityFromTable("prop_dynamic_override",
		{ targetname = name, model = SKELETON, solid = "0", origin = ent.GetOrigin(), rendermode = "10", disableshadows = "1", DefaultAnim = "Idle_Standing_Rifle" });
	u.skel.SetAngles(ent.GetAngles());
	MakeSoldierBody(u);
};

// Cuerpo de soldado pegado al esqueleto (copia su pose hueso a hueso).
FS.MakeSoldierBody <- function(u)
{
	u.body = SpawnEntityFromTable("prop_dynamic_ornament",
		{ model = SOLDIER, solid = "0", origin = u.skel.GetOrigin() });
	DoEntFire("!self", "SetAttached", u.skelName, 0.05, null, u.body);
};
