// Fallen Squad - papeles, armas, arrojadizos, botiquines, sonidos y radio; reparto y manejo de armas.

local FS = ::FallenSquad;

// Silbido de bala que pasa cerca: delata que les disparan y desde donde.
FS.NearMiss <- ["weapons/fx/nearmiss/bulletltor08.wav", "weapons/fx/nearmiss/bulletltor10.wav", "weapons/fx/nearmiss/bulletltor11.wav",
	"weapons/fx/nearmiss/bulletltor13.wav", "weapons/fx/nearmiss/bulletltor14.wav"];

// Papel de cada puesto de la escuadra (en este orden; con mas de 4 se repite).
// guns: arma inicial, se sortea entre ellas. up: las que recoge si las encuentra, de
// peor a mejor (nunca cambia de clase). count: cuantos arrojadizos lleva (1 si no se dice).
// keep: mas cerca se aparta; flank: hasta donde dispara mientras se coloca.
FS.RoleOrder <- ["granadero", "francotirador", "asalto", "fusilero"];
FS.Roles <-
{
	// Se aparta antes que los demas: a menos de GRENADE_MIN tiene que usar la magnum.
	granadero = { guns = ["lanzagranadas"], up = ["lanzagranadas"], throwable = null, keep = 450, flank = 1000 }
	// El francotirador siempre lleva el rifle de caza (no recoge otros): su ritmo de disparo es la base
	// de la espera de punteria y de la mira laser.
	francotirador = { guns = ["caza"], up = ["caza"], throwable = "molotov", keep = 850, flank = 1700, sniper = true }
	asalto = { guns = ["escopeta"], up = ["escopeta", "autoescopeta", "spas"], throwable = null, keep = 150, flank = 500, armor = true }
	// El fusilero siempre lleva un fusil: con el subfusil, a su distancia, casi todas las balas iban al aire.
	fusilero = { guns = ["m16", "ak47"], up = ["m16", "sg552", "ak47", "scar"], throwable = null, keep = 350, flank = 900 }
};
FS.ArmorSounds <- ["physics/metal/metal_solid_impact_bullet1.wav", "physics/metal/metal_solid_impact_bullet2.wav", "physics/metal/metal_solid_impact_bullet3.wav"];

// interval: segundos entre disparos. spread: desviacion (tangente del angulo).
// burst: disparos por rafaga (como maximo; ver NextBurst) y pause: descanso entre rafagas.
// El M60 no esta en la tabla. El lanzagranadas (tier 3) solo lo lleva el granadero y nadie lo
// recoge del mapa; damage es el del centro de la explosion (ver LaunchGrenade).
FS.Weapons <-
{
	lanzagranadas = { tier = 3, cls = "weapon_grenade_launcher", model = "models/w_models/weapons/w_grenade_launcher.mdl", sound = "weapons/grenade_launcher/grenadefire/grenade_launcher_fire_1.wav",
		damage = 15, interval = 1.0, burst = 1, pause = 0.5, clip = 1, reload = 4.0, pellets = 1, spread = 0.06, launcher = true }

	// Iniciales
	smg = { tier = 1, cls = "weapon_smg", model = "models/w_models/weapons/w_smg_uzi.mdl", sound = "weapons/smg/gunfire/smg_fire_1.wav",
		damage = 3, interval = 0.1, burst = 4, pause = 1.6, clip = 35, reload = 3.0, pellets = 1, spread = 0.07 }
	escopeta = { tier = 1, cls = "weapon_pumpshotgun", model = "models/w_models/weapons/w_shotgun.mdl", sound = "weapons/shotgun/gunfire/shotgun_fire_1.wav",
		damage = 2, interval = 1.1, burst = 2, pause = 1.6, clip = 8, reload = 4.0, pellets = 8, spread = 0.09 }

	// T2: solo si las encuentran en el mapa
	m16 = { tier = 2, cls = "weapon_rifle", model = "models/w_models/weapons/w_rifle_m16a2.mdl", sound = "weapons/rifle/gunfire/rifle_fire_1.wav",
		damage = 4.5, interval = 0.1, burst = 3, pause = 1.5, clip = 30, reload = 3.0, pellets = 1, spread = 0.05 }
	ak47 = { tier = 2, cls = "weapon_rifle_ak47", model = "models/w_models/weapons/w_rifle_ak47.mdl", sound = "weapons/rifle_ak47/gunfire/rifle_fire_1.wav",
		damage = 6, interval = 0.2, burst = 3, pause = 1.7, clip = 24, reload = 3.2, pellets = 1, spread = 0.055 }
	scar = { tier = 2, cls = "weapon_rifle_desert", model = "models/w_models/weapons/w_desert_rifle.mdl", sound = "weapons/rifle_desert/gunfire/rifle_fire_1.wav",
		damage = 5, interval = 0.1, burst = 3, pause = 1.4, clip = 30, reload = 3.4, pellets = 1, spread = 0.045 }
	sg552 = { tier = 2, cls = "weapon_rifle_sg552", model = "models/w_models/weapons/w_rifle_sg552.mdl", sound = "weapons/sg552/gunfire/sg552-1.wav",
		damage = 4.5, interval = 0.1, burst = 3, pause = 1.5, clip = 30, reload = 3.2, pellets = 1, spread = 0.045 }
	autoescopeta = { tier = 2, cls = "weapon_autoshotgun", model = "models/w_models/weapons/w_autoshot_m4super.mdl", sound = "weapons/auto_shotgun/gunfire/auto_shotgun_fire_1.wav",
		damage = 2, interval = 0.5, burst = 2, pause = 1.8, clip = 10, reload = 4.0, pellets = 9, spread = 0.09 }
	spas = { tier = 2, cls = "weapon_shotgun_spas", model = "models/w_models/weapons/w_shotgun_spas.mdl", sound = "weapons/auto_shotgun_spas/gunfire/shotgun_fire_1.wav",
		damage = 2, interval = 0.5, burst = 2, pause = 1.8, clip = 10, reload = 4.0, pellets = 9, spread = 0.075 }
	caza = { tier = 2, cls = "weapon_hunting_rifle", model = "models/w_models/weapons/w_sniper_mini14.mdl", sound = "weapons/hunting_rifle/gunfire/hunting_rifle_fire_1.wav",
		damage = 9, interval = 0.9, burst = 2, pause = 1.9, clip = 15, reload = 3.5, pellets = 1, spread = 0.025 }
	militar = { tier = 2, cls = "weapon_sniper_military", model = "models/w_models/weapons/w_sniper_military.mdl", sound = "weapons/sniper_military/gunfire/sniper_military_fire_1.wav",
		damage = 9, interval = 0.8, burst = 2, pause = 1.9, clip = 30, reload = 3.5, pellets = 1, spread = 0.025 }
	scout = { tier = 2, cls = "weapon_sniper_scout", model = "models/w_models/weapons/w_sniper_scout.mdl", sound = "weapons/scout/gunfire/scout_fire-1.wav",
		damage = 11, interval = 1.5, burst = 1, pause = 2.0, clip = 15, reload = 3.5, pellets = 1, spread = 0.02 }
	awp = { tier = 2, cls = "weapon_sniper_awp", model = "models/w_models/weapons/w_sniper_awp.mdl", sound = "weapons/awp/gunfire/awp1.wav",
		damage = 16, interval = 2.0, burst = 1, pause = 2.5, clip = 20, reload = 3.7, pellets = 1, spread = 0.02 }

	// Secundarias. tier 0 = no cuenta como arma principal.
	magnum = { tier = 0, cls = "weapon_pistol_magnum", model = "models/w_models/weapons/w_desert_eagle.mdl", sound = "weapons/magnum/gunfire/magnum_shoot.wav",
		damage = 7, interval = 0.5, burst = 2, pause = 1.2, clip = 8, reload = 2.0, pellets = 1, spread = 0.05 }
	hacha = { tier = 0, cls = "weapon_melee", script = "fireaxe", melee = true, model = "models/weapons/melee/w_fireaxe.mdl", sound = "weapons/axe/axe_swing_miss1.wav",
		hit = "weapons/axe/axe_impact_flesh1.wav", damage = 12, interval = 1.1 }
	motosierra = { tier = 0, cls = "weapon_chainsaw", melee = true, model = "models/weapons/melee/w_chainsaw.mdl", sound = null, hit = null,
		start = "weapons/chainsaw/chainsaw_start_02.wav", loop = "weapons/chainsaw/chainsaw_high_speed_lp_01.wav", damage = 3, interval = 0.2 }
};

// Otras armas cuerpo a cuerpo que pueden recoger; pegan igual que el hacha.
FS.MeleeModels <-
[
	"bat", "cricket_bat", "crowbar", "didgeridoo", "electric_guitar", "frying_pan", "golfclub",
	"katana", "machete", "pitchfork", "riotshield", "shovel", "tonfa"
];

FS.PrimaryByModel <- {};
FS.MeleeByModel <- {};

FS.MELEE_RANGE <- 100;		// alcance del golpe
// Lo que les quita el cuerpo a cuerpo de los supervivientes, sobre la vida base: por golpe y
// por segundo entre todos los atacantes (10 golpes desde la vida entera; motosierra, ~10 s).
FS.MELEE_HIT <- 0.10;
FS.MELEE_RATE <- 0.10;
FS.LOOT_RADIUS <- 900;		// a que distancia ven un arma mejor
FS.Throwables <-
{
	molotov = "models/w_models/weapons/w_eq_molotov.mdl"
	pipe = "models/w_models/weapons/w_eq_pipebomb.mdl"
	bile = "models/w_models/weapons/w_eq_bile_flask.mdl"
};

FS.ThrowMin <- { molotov = 500, pipe = 400, bile = 300 };	// a menos distancia les alcanzaria a ellos
FS.THROW_GAP <- 12.0;		// segundos entre un arrojadizo y el siguiente del mismo soldado
// La bomba avisa mas que la normal (4 s de pitidos y destellos) y pega mas fuerte.
FS.PIPE_FUSE <- 4.0;
FS.PIPE_DAMAGE <- 45.0;		// en el centro, en Normal; baja hasta 0 en el borde
FS.PIPE_RADIUS <- 300.0;
// Granada del lanzagranadas: sale con estampido, se ve volar y estalla al chocar. No adelanta
// el tiro, asi que corriendo se esquiva casi siempre; quieto, la explosion alcanza aunque falle.
FS.GRENADE_MODEL <- "models/w_models/weapons/w_he_grenade.mdl";
FS.GRENADE_SPEED <- 1100.0;		// velocidad media hacia el blanco (600 u: 0,7 s de vuelo)
FS.GRENADE_GRAVITY <- 400.0;
FS.GRENADE_RADIUS <- 220.0;		// el dano baja del centro (damage del arma) a 0 en el borde
FS.GRENADE_MIN <- 300;			// mas cerca usa la magnum: la explosion le pillaria encima
FS.GRENADE_STAGGER <- 100.0;		// a menos de esto del estallido el superviviente se tambalea
FS.LOB_GAP <- 8.0;				// entre granadas en arco a quien se esconde quieto (ver TryFlush)
// Margen del tope de dano para una explosion, en segundos de tope: una granada puede quitar
// de golpe hasta el doble que una rafaga, y luego el tope frena las balas un momento.
FS.BLAST_BURST <- 2.0;

// Curacion de cada puesto; el arrojadizo lo da el papel (ninguno lleva de salida: solo los
// que roban). La molotov solo aparece como reaccion a una baja (ver OnDeath).
FS.Loadouts <-
[
	{ heal = "medkit" }
	{ heal = "pills" }
	{ heal = "medkit" }
	{ heal = "pills" }
];
FS.Heals <-
{
	pills = { model = "models/w_models/weapons/w_eq_painpills.mdl", at = 0.5, amount = 0.3, time = 1.2 }
	medkit = { model = "models/w_models/weapons/w_eq_medkit.mdl", at = 0.35, amount = 0.6, time = 4.0 }
};

// Lo que pueden quitar a un superviviente, por orden de preferencia.
FS.Stealable <-
[
	{ cls = "weapon_first_aid_kit", heal = "medkit", label = "el botiquín", label_en = "the first aid kit" }
	{ cls = "weapon_pain_pills", heal = "pills", label = "las pastillas", label_en = "the pain pills" }
	{ cls = "weapon_adrenaline", label = "la adrenalina", label_en = "the adrenaline" }
	{ cls = "weapon_defibrillator", label = "el desfibrilador", label_en = "the defibrillator" }
	{ cls = "weapon_molotov", throwable = "molotov", label = "el molotov", label_en = "the molotov" }
	{ cls = "weapon_pipe_bomb", throwable = "pipe", label = "la bomba", label_en = "the pipe bomb" }
	{ cls = "weapon_vomitjar", throwable = "bile", label = "la bilis", label_en = "the bile jar" }
];

FS.Sounds <-
[
	"weapons/smg/gunother/smg_clip_in_1.wav", "weapons/molotov/molotov_detonate_3.wav",
	"weapons/hegrenade/beep.wav", "weapons/hegrenade/explode5.wav",
	"weapons/ceda_jar/ceda_jar_explode.wav", "player/items/pain_pills/pills_use_1.wav",
	"weapons/axe/axe_impact_flesh1.wav", "weapons/chainsaw/chainsaw_start_02.wav",
	"weapons/chainsaw/chainsaw_high_speed_lp_01.wav", "player/survivor/voice/coach/grenade09.wav",
	"player/survivor/voice/gambler/grenade09.wav", "player/survivor/voice/mechanic/grenade09.wav",
	"weapons/grenade_launcher/grenadefire/grenade_launcher_explode_1.wav", "weapons/grenade_launcher/grenadefire/grenade_launcher_explode_2.wav",
	"weapons/grenade_launcher/grenadeother/grenade_launcher_shellin.wav", "weapons/shotgun/gunother/shotgun_pump_1.wav"
];
// "Throwing a Molotov!" con voz de hombre, mas grave para no confundirlo con un superviviente.
FS.MolotovCalls <- ["player/survivor/voice/coach/grenade09.wav", "player/survivor/voice/gambler/grenade09.wav", "player/survivor/voice/mechanic/grenade09.wav"];

// Voces de los soldados del puente (The Parish), mas graves. Las frases, por momento:
FS.Radio <-
{
	alerta = ["npc/soldier1/misc15.wav", "npc/soldier1/misc04.wav", "npc/soldier2/chatter06.wav", "npc/soldier2/chatter07.wav", "npc/soldier1/chatter06.wav"]
	//         I have visual / We had flashes / We are seeing something / Unclear / Are you seeing Whiskey Delta?
	respuesta = ["npc/soldier1/misc17.wav", "npc/soldier1/misc22.wav", "npc/soldier1/misc19.wav", "npc/soldier1/misc02.wav", "npc/soldier2/chatter11.wav"]
	//         Roger / Copy that / Affirmative / Roger Rescue 7, over / Affirmative, out
	combate = ["npc/soldier1/misc03.wav", "npc/soldier1/misc06.wav", "npc/soldier1/misc21.wav", "npc/soldier1/misc18.wav",
		"npc/soldier1/chatter03.wav", "npc/soldier2/chatter08.wav", "npc/soldier1/misc05.wav", "npc/soldier1/misc23.wav"]
	//         Gunfire heard / Only prosecute targets... / Say again? / Negative / Did not copy / Unclear, it's... / Keeping our posture / Over
	retirada = ["npc/soldier1/misc08.wav", "npc/soldier1/misc09.wav"]		// Consolidate / Extracted
	resistir = ["npc/soldier1/misc07.wav", "npc/soldier1/misc05.wav"]		// Holding position / Keeping our posture
};

// Solo atacan a distancia: nunca cuerpo a cuerpo. La principal depende del papel.
FS.RandomWeapons <- function(role)
{
	local guns = Roles[role].guns;
	return { role = role, primary = guns[RandomInt(0, guns.len() - 1)], secondary = "magnum" };
};

FS.RoleOf <- function(index) { return RoleOrder[index % RoleOrder.len()]; };
FS.RollWeapons <- function(mode, n)
{
	local map = MapName();
	if (mode == "versus")
	{
		local s = LoadVersus();
		local second = SecondHalf();
		if ("map" in s && s.map == map && s.n == n && (second == null ? s.used < 2 : second))
		{
			::FallenSquadFlow <- s.flow;
			::FallenSquadRolls <- [];
			::FallenSquadReactions <- [];
			for (local i = 0; i < n; i++)
			{
				::FallenSquadRolls.append({ role = s["role" + i], primary = s["primary" + i], secondary = "magnum" });
				::FallenSquadReactions.append(s["reaction" + i]);
			}
			s.used++;
			SaveVersus(s);
			Log("versus: la misma escuadra que en la otra mitad");
			return;
		}
	}
	::FallenSquadFlow <- RandomFloat(20.0, 45.0);
	::FallenSquadRolls <- [];
	for (local i = 0; i < n; i++)
		::FallenSquadRolls.append(RandomWeapons(RoleOf(i)));
	// Que hacen tras cada baja, decidido de antemano para que en versus se repita.
	::FallenSquadReactions <- [];
	for (local i = 0; i < n; i++)
		::FallenSquadReactions.append(RollReaction());
	if (mode != "versus")
		return;
	Log("versus: escuadra nueva (segunda mitad = " + SecondHalf() + ")");
	// Solo valores simples: SaveTable no guarda listas ni tablas anidadas.
	local s = { map = map, n = n, used = 1, flow = ::FallenSquadFlow };
	for (local i = 0; i < n; i++)
	{
		s["role" + i] <- ::FallenSquadRolls[i].role;
		s["primary" + i] <- ::FallenSquadRolls[i].primary;
		s["reaction" + i] <- ::FallenSquadReactions[i];
	}
	SaveVersus(s);
};

FS.MakeSlot <- function(w)
{
	return { w = w, clip = w.melee ? 0 : w.clip, burst = w.melee ? 0 : NextBurst(w), reloadUntil = 0.0, item = null };
};

// Rafagas cortas y de largo variable: dosifican la municion y no tienen un ritmo fijo.
FS.NextBurst <- function(w)
{
	return w.burst > 1 ? RandomInt(w.burst - 1, w.burst) : 1;
};

// Cambia el arma que lleva en la mano.
FS.Equip <- function(u, slot)
{
	if (u.active == slot)
		return;
	HideGun(u);
	u.active = slot;
	local w = slot.w;
	u.gun = AttachProp(u, w.model);
	u.gunOn = true;		// el arma nueva se ve; ShowGun la apaga si trepa o se cura
	if ("loop" in w && u.gun != null)
	{
		PlaySound(w.start, u.gun);
		PlaySound(w.loop, u.gun);
	}
	if (!w.melee)
		u.flash = SpawnEntityFromTable("info_particle_system",
			{ effect_name = w.pellets > 1 ? "weapon_muzzle_flash_shotgun" : "weapon_muzzle_flash_assaultrifle",
			start_active = "0", origin = u.ent.IsValid() ? Eye(u.ent) : u.lastPos });
	Debug("#" + u.id + " empuna " + w.name);
};

FS.HideGun <- function(u)
{
	if (u.gun != null && u.gun.IsValid() && u.active != null && "loop" in u.active.w)
		StopAmbientSoundOn(u.active.w.loop, u.gun);		// si no, el motor sonaria para siempre
	Remove(u.gun);
	Remove(u.flash);
	RemoveLaser(u);
	u.gun = null;
	u.flash = null;
};

// El francotirador lleva mira laser, como la de los jugadores: mientras apunta a alguien, un rayo
// rojo va de la boca del rifle al objetivo, con un punto rojo al final que tiembla mientras afina
// la punteria (ver SpreadScale): con el rifle no dispara hasta tenerla asentada, cuando el punto ya
// apenas se mueve. Delata desde donde dispara.
// El juego solo dibuja la mira en el arma de un jugador: aqui es un env_beam entre dos
// info_particle_target (entre info_target no se dibuja) que se mueven en cada repaso (0,03 s).
FS.IsRifle <- function(w) { return w.cls.find("sniper") != null || w.cls == "weapon_hunting_rifle"; };

// Hasta donde dispara: el francotirador, mas lejos que el resto.
FS.Range <- function(u)
{
	return "sniper" in Roles[u.role] ? Cfg.sniper_range : Cfg.range;
};
