// Fallen Squad - animacion: movimiento, giro, piernas, trepadas y armas en la mano.

local FS = ::FallenSquad;

// Indices de m_flPoseParameter del esqueleto (no hay funcion para buscarlos). Primero van los
// de survivor_namvet (body_pitch, body_yaw, head_pitch, head_yaw) y luego los de las
// animaciones incluidas (move_y, move_x): 2 y 3 movian la cabeza y las piernas se quedaban
// en la pose central, que no avanza (el soldado patinaba).
FS.POSE_PITCH <- 0;
FS.POSE_MOVE_Y <- 4;
FS.POSE_MOVE_X <- 5;
FS.TURN_RATE <- 360.0;		// giro maximo, grados por segundo
FS.TURN_ACCEL <- 1800.0;		// lo que tarda en coger y perder ese giro, grados por segundo al cuadrado
FS.TURN_GAIN <- 6.0;			// cerca del objetivo frena: giro = diferencia * TURN_GAIN
FS.SHOT_RESTART <- 0.35;		// en rafaga, el gesto de disparo se reinicia como mucho cada tanto (s)
FS.STOP_HOLD <- 0.3;		// cuanto tiene que ir despacio para pasar de moverse a quieto (s)
FS.FALL_HOLD <- 0.3;		// caidas mas cortas no cambian la animacion (s)
FS.GAIT_TO_RUN <- 0.15;		// cuanto tiene que ir rapido andando para ponerse a correr (s)
FS.GAIT_TO_WALK <- 0.4;		// cuanto tiene que ir despacio corriendo para ponerse a andar (s)
FS.CLIMB_STALL <- 1.5;		// trepando sin moverse: se le trata como en el suelo (ver ClimbStalled)

// El cuerpo visible va pegado al esqueleto (SetAttached): se mueve solo con el. Moverlo a mano lo
// desplaza y deja ver solo el arma.
FS.MoveBody <- function(u, origin)
{
	u.skel.SetOrigin(origin);
};

// El motor mueve al infectado cada 3 ticks (10 por segundo) a saltos de unas 24 unidades;
// copiado tal cual, el soldado avanza a tirones. El esqueleto sigue una version continua:
// cada salto se reparte entre los ticks hasta el siguiente, entre 0,7 intervalos por
// detras y 0,3 por delante del infectado (los disparos le siguen dando). Devuelve donde
// colocar el esqueleto; u.fol.v es la velocidad por salto, sin el vaiven de los ticks quietos.
FS.Follow <- function(u, origin, now)
{
	local f = u.fol;
	if (f == null)
	{
		u.fol = { pos = origin, last = origin, at = now, every = 0.1, v = Vector(0, 0, 0) };
		return origin;
	}
	local seg = origin - f.last, len = seg.Length();
	if (len > 96)
	{
		// Teletransporte o cuerpo nuevo lejos (fuego): sin transicion.
		f.pos = origin; f.last = origin; f.at = now; f.v = Vector(0, 0, 0);
		return origin;
	}
	if (len > 0.05)
	{
		local dt = now - f.at;
		if (dt > f.every * 2.5)
			dt = f.every;		// arranca tras estar parado: el primer salto duro un intervalo
		else
			f.every = f.every * 0.7 + (dt < 0.03 ? 0.03 : dt) * 0.3;
		if (dt < 0.03) dt = 0.03;
		f.v = f.v * 0.4 + seg * (0.6 / dt);
		f.last = origin;
		f.at = now;
	}
	else if (now - f.at > f.every * 1.6 + 0.03)
		f.v = Vector(0, 0, 0);		// se paro
	local ahead = now - f.at - f.every * 0.7;
	if (ahead > f.every * 0.3) ahead = f.every * 0.3;
	local want = f.last + f.v * ahead, d = want - f.pos;
	f.pos = d.Length() > 96 ? want : f.pos + d * 0.6;
	return f.pos;
};

// Enciende o apaga el arma de la mano (al trepar o curarse) sin repetir la orden.
FS.ShowGun <- function(u, on)
{
	if (u.gun == null || !u.gun.IsValid() || on == u.gunOn)
		return;
	u.gunOn = on;
	DoEntFire("!self", on ? "TurnOn" : "TurnOff", "", 0.0, null, u.gun);
};

FS.SetRate <- function(u, rate)
{
	if (fabs(rate - u.rate) <= 0.08)
		return;
	u.rate = rate;
	DoEntFire("!self", "SetPlaybackRate", rate.tostring(), 0.0, null, u.skel);
};

// Que hace el cuerpo oculto: "ladder" (escalera), "wall" (muro alto), "hop" (muro bajo),
// "fall" (cae) o null (en el suelo). Sus trepadas se llaman ClimbNN_xx, con NN la altura.
// Tras cada trepada y en cada escalon el infectado pasa 0,1 s por una caida (Fall_xx):
// las de menos de FALL_HOLD (bordillos, escalones) no cambian la animacion.
// Altura del borde del muro que empieza a trepar: se mira hacia abajo un poco mas alla de la
// pared. Si no se encuentra, la altura que dice la secuencia.
FS.LedgeZ <- function(u, origin)
{
	local f = u.ent.GetForwardVector();
	f.z = 0;
	f.Norm();
	local top = origin.z + u.climbH;
	local at = origin + f * 40, t = { start = Vector(at.x, at.y, top + 40), end = Vector(at.x, at.y, origin.z + 10), mask = MASK_SOLID, ignore = u.ent };
	TraceLine(t);
	// Un borde mucho mas bajo que la secuencia es otra cosa (un coche, una baranda delante).
	if (t.hit && !("startsolid" in t && t.startsolid) && t.pos.z > origin.z + u.climbH * 0.7)
		return t.pos.z;
	return origin.z + u.climbH * 0.9;
};

FS.ClimbMode <- function(u, origin, now)
{
	local name = u.ent.GetSequenceName(u.ent.GetSequence());
	local mode = null;
	if (name.find("Fall_") == 0)
	{
		if (u.fallAt == 0.0)
			u.fallAt = now;
		mode = now - u.fallAt < FALL_HOLD ? u.mode : "fall";
	}
	else
	{
		u.fallAt = 0.0;
		if (name.find("Ladder") != null)
			mode = "ladder";
		else if (name.find("Climb") == 0)
		{
			if (name != u.climbSeq)
			{
				u.climbSeq = name;
				u.climbZ = origin.z;
				u.climbTop = false;
				u.climbOver = false;
				local digits = "";
				for (local i = 5; i < name.len() && name[i] >= '0' && name[i] <= '9'; i++)
					digits += name.slice(i, i + 1);
				u.climbH = digits == "" ? 100 : digits.tointeger();
				u.climbTopZ = LedgeZ(u, origin);
			}
			mode = u.climbH > 60 ? "wall" : "hop";
		}
	}
	if (mode != "wall" && mode != "hop")
		u.climbSeq = "";
	u.mode = mode;
	return mode;
};

// Lo que lleva en la mano cuelga del hueso de arma del esqueleto.
FS.AttachProp <- function(u, model)
{
	local prop = SpawnEntityFromTable("prop_dynamic_override",
		{ model = model, solid = "0", origin = u.ent.GetOrigin() + Vector(0, 0, 45), disableshadows = "1" });
	if (!prop)
		return null;
	DoEntFire("!self", "SetParent", "!activator", 0.0, u.skel, prop);
	DoEntFire("!self", "SetParentAttachment", "weapon_bone", 0.02, u.skel, prop);
	return prop;
};

// Trepando sin moverse: el cuerpo oculto puede quedarse enganchado en una secuencia de trepar.
// Pasado CLIMB_STALL se le trata como en el suelo, para que se defienda (trepando no dispara)
// y vuelva a buscar camino.
// Solo cuenta el tiempo quieto trepando sin interrupcion. Deja el resultado en u.stalled.
FS.ClimbStalled <- function(u, origin, now, climbing)
{
	if (!climbing || (origin - u.stallPos).Length() > 8.0)
	{
		u.stallPos = origin;
		u.stallAt = now;
	}
	u.stalled = climbing && now - u.stallAt > CLIMB_STALL;
	return u.stalled;
};

// "climb" si trepa un muro o una escalera, "fall" si cae; null en el suelo.
FS.Climbing <- function(ent)
{
	local name = ent.GetSequenceName(ent.GetSequence());
	if (name.find("Climb") == 0 || name.find("Ladder") != null)
		return "climb";
	if (name.find("Fall_") == 0)
		return "fall";
	return null;
};

// Como un superviviente: corre a 220, cojea con poca vida y apenas anda con muy poca.
FS.MaxSpeed <- function(health, life)
{
	local part = health * 1.0 / life;
	return part >= 0.4 ? 220.0 : part >= 0.25 ? 150.0 : 110.0;
};

// Familia de animaciones segun el arma. crouch: quieto disparando con el rifle de precision
// o recargando; jump: muro bajo; fall: caida (con el arma en la mano, no la caida libre).
FS.AnimSet <- function(w)
{
	if (w.melee)
		return { idle = "Idle_Standing_axe", run = "Run_Axe", walk = "Walk_axe", hurt = "Idle_Injured_axe", limp = "LimpRun_axe", crawl = "LimpWalk_axe",
			crouch = "Idle_Crouching_axe", jump = "Jump_axe_01", fall = "Fall", attack = "AXE_primary_attack_reverse_idle", time = 0.7, full = null };
	if (w.pellets > 1)
		return { idle = "Idle_Standing_PumpShotgun", run = "Run_PumpShotgun", walk = "Walk_PumpShotgun", hurt = "Idle_Injured_PumpShotgun", limp = "LimpRun_PumpShotgun", crawl = "LimpWalk_PumpShotgun",
			crouch = "Idle_Crouching_PumpShotgun", jump = "Jump_Shotgun_01", fall = "Fall",
			full = w.cls == "weapon_autoshotgun" || w.cls == "weapon_shotgun_spas" ? "AutoShotgun" : "PumpShotgun",
			shootT = w.cls == "weapon_autoshotgun" || w.cls == "weapon_shotgun_spas" ? 0.8 : 1.23, reloadT = 0.0 };
	if (w.name == "smg")
		return { idle = "Idle_Standing_SMG", run = "Run_SMG", walk = "Walk_SMG", hurt = "Idle_Injured_SMG", limp = "LimpRun_SMG", crawl = "LimpWalk_SMG",
			crouch = "Idle_Crouching_SMG", jump = "Jump_Smg_01", fall = "Fall", full = "SMG", shootT = 0.6, reloadT = 3.97 };
	if (w.name == "magnum")
		return { idle = "Idle_Standing_Pistol", run = "Run_Pistol", walk = "Walk_Pistol", hurt = "Idle_Injured_Pistol", limp = "LimpRun_Pistol", crawl = "LimpWalk_Pistol",
			crouch = "Idle_Crouching_Pistol", jump = "Jump_Pistol_01", fall = "Fall", full = "Pistol", shootT = 0.6, reloadT = 2.17 };
	if (w.cls.find("sniper") != null || w.cls == "weapon_hunting_rifle")
		return { idle = "Idle_Standing_Sniper", run = "Run_Sniper", walk = "Walk_Sniper", hurt = "Idle_Injured_Sniper", limp = "LimpRun_Sniper", crawl = "LimpWalk_Sniper",
			crouch = "Idle_Crouching_Sniper", jump = "Jump_Rifle_01", fall = "Fall", full = "Sniper", shootT = 1.3, reloadT = 3.67 };
	return { idle = "Idle_Standing_Rifle", run = "Run_Rifle", walk = "Walk_Rifle", hurt = "Idle_Injured_Rifle", limp = "LimpRun_Rifle", crawl = "LimpWalk_Rifle",
		crouch = "Idle_Crouching_Rifle", jump = "Jump_Rifle_01", fall = "Fall", full = "Rifle", shootT = 1.3, reloadT = 2.96 };
};

FS.PlayAnim <- function(u, name)
{
	if (u.anim == name)
		return;
	u.anim = name;
	u.rate = 1.0;		// SetAnimation vuelve al ritmo normal
	DoEntFire("!self", "SetDefaultAnimation", name, 0.0, null, u.skel);
	DoEntFire("!self", "SetAnimation", name, 0.0, null, u.skel);
};

// Gira el cuerpo hacia una direccion sin saltos: el giro arranca y frena poco a poco (TURN_ACCEL),
// no pasa de TURN_RATE y se suaviza al llegar (TURN_GAIN). A velocidad constante, como antes,
// cada cambio de objetivo (de correr a apuntar) o cada quiebro del camino era un tiron.
FS.Turn <- function(u, dir, dt)
{
	if (u.yaw == null)
	{
		u.yaw = u.skel.GetAngles().y;
		u.yawVel = 0.0;
	}
	dt = dt > 0.1 ? 0.1 : dt;
	if (dir != null && dir.Length2D() > 0.1)
	{
		local diff = atan2(dir.y, dir.x) * 57.2958 - u.yaw;
		while (diff > 180) diff -= 360;
		while (diff < -180) diff += 360;
		// Frena a tiempo: no gira mas rapido de lo que le deja parar en lo que queda. Si el objetivo
		// cambia de lado, frena y vuelve en vez de pararse en seco.
		local want = Clamp(diff * TURN_GAIN, -TURN_RATE, TURN_RATE), most = TURN_ACCEL * dt;
		local stop = sqrt(2.0 * TURN_ACCEL * fabs(diff));
		if (fabs(want) > stop)
			want = diff > 0 ? stop : -stop;
		u.yawVel += Clamp(want - u.yawVel, -most, most);
		local turn = u.yawVel * dt;
		if (turn * diff > 0 && fabs(turn) > fabs(diff))
		{
			turn = diff;		// llega: no se pasa
			u.yawVel = 0.0;
		}
		u.yaw += turn;
	}
	else if (u.yawVel != 0.0)
	{
		// Sin hacia donde mirar: el giro que llevaba se acaba poco a poco, no de golpe.
		local most = TURN_ACCEL * dt;
		u.yawVel = fabs(u.yawVel) <= most ? 0.0 : u.yawVel - (u.yawVel > 0 ? most : -most);
		u.yaw += u.yawVel * dt;
	}
	u.skel.SetAngles(QAngle(0, u.yaw, 0));
};

// Las animaciones de correr de los supervivientes mezclan 8 direcciones segun los
// parametros de pose; en un modelo suelto nadie los fija y se queda "corriendo quieto".
// Se rellenan con la direccion de la velocidad respecto a donde mira (vector unitario) y el
// ritmo es velocidad real / pace: asi los pies avanzan lo mismo que el cuerpo. Escalar
// tambien la amplitud acercaba la mezcla a la pose central, que no avanza, y patinaba.
// Tambien inclina el torso hacia el blanco. Devuelve el ritmo.
// pace: velocidad de la animacion a ritmo 1 (medida en sus SMD: correr 220, andar 84,
// cojear 150, cojear despacio 85); 0 = parado.
FS.Legs <- function(u, pace)
{
	local mx = 0.0, my = 0.0, rate = 1.0;
	if (pace > 0)
	{
		local a = u.yaw * 0.0174533, fx = cos(a), fy = sin(a);
		mx = (u.vel.x * fx + u.vel.y * fy) / pace;
		my = (u.vel.x * fy - u.vel.y * fx) / pace;		// positivo hacia la derecha
		local len = sqrt(mx * mx + my * my);
		if (len > 0.01) { mx /= len; my /= len; }
		else mx = 1.0;
		// Suavizado: la velocidad sale de saltos de 3 ticks y su ruido hacia variar el paso a tirones.
		u.legRate += (Clamp(u.vel.Length2D() / pace, 0.4, 1.4) - u.legRate) * 0.25;
		rate = u.legRate;
	}
	else
		u.legRate = 1.0;
	local pitch = 0.0;
	if (u.aiming && u.target != null && u.target.IsValid())
	{
		local d = Chest(u.target) - Eye(u.ent);
		pitch = atan2(-d.z, d.Length2D()) * 57.2958;	// positivo hacia abajo
		pitch = pitch > 60 ? 60 : pitch < -60 ? -60 : pitch;
	}
	NetProps.SetPropFloatArray(u.skel, "m_flPoseParameter", 0.5 + 0.5 * mx, POSE_MOVE_X);
	NetProps.SetPropFloatArray(u.skel, "m_flPoseParameter", 0.5 + 0.5 * my, POSE_MOVE_Y);
	NetProps.SetPropFloatArray(u.skel, "m_flPoseParameter", 0.5 + pitch / 180.0, POSE_PITCH);
	return rate;
};

// El attachment tiene ejes propios: se pasa la direccion de tiro a esos ejes.
// Sin esto el arma no apunta (ni quieto ni corriendo): las animaciones de superviviente
// dejan la punteria a una capa que un prop no tiene.
// Las animaciones de disparo y recarga del superviviente son capas (puestas solas dejan los
// brazos colgando). Quieto las hace el esqueleto propio (FS_*, ver PlayFull); en marcha el
// retroceso y la recarga se hacen moviendo el arma. full: solo apuntar, el resto lo anima.
FS.AimGun <- function(u, full = false)
{
	local id = u.skel.LookupAttachment("weapon_bone");
	local ax = u.skel.GetAttachmentAngles(id);
	local x = ax.Forward(), z = ax.Up(), y = z.Cross(x);
	local f = u.skel.GetAngles().Forward();
	if (u.aiming && u.target != null && u.target.IsValid())
	{
		f = Chest(u.target) - u.skel.GetAttachmentOrigin(id);
		f.Norm();
	}
	local now = Time(), s = u.active;
	// Recargando: el arma baja y se gira hacia el pecho hasta poco antes de acabar.
	if (!full && s != null && !s.w.melee && now < s.reloadUntil - 0.3)
	{
		local side = Vector(0, 0, 1).Cross(f);
		side.Norm();
		f = f - Vector(0, 0, 0.75) + side * 0.35;
		f.Norm();
	}
	// Retroceso: el canon sube un instante tras cada disparo; mas con escopeta y rifle de precision.
	local kick = now - u.kickAt;
	if (!full && s != null && kick < 0.15)
	{
		f = f + Vector(0, 0, (s.w.pellets > 1 || s.w.damage >= 9 || s.w.launcher ? 0.35 : 0.15) * (1.0 - kick / 0.15));
		f.Norm();
	}
	local left = Vector(0, 0, 1).Cross(f);
	left.Norm();
	local up = f.Cross(left);
	local fz = f.Dot(z);
	u.gun.SetLocalAngles(QAngle(-asin(fz) * 57.2958, atan2(f.Dot(y), f.Dot(x)) * 57.2958, atan2(left.Dot(z), up.Dot(z)) * 57.2958));
};

// Lleva el esqueleto a donde esta el infectado y elige su animacion.
FS.UpdateHands <- function()
{
	local now = Time();
	foreach (u in Units)
	{
		if (!IsAlive(u.ent) || !u.skel.IsValid())
			continue;
		if (u.laser != null || "sniper" in Roles[u.role])
			Laser(u);
		local origin = u.ent.GetOrigin();
		local step = origin - u.lastXY;
		local dt = now - u.lastStep;
		local set = AnimSet(u.active.w);
		// Trepando o cayendo el cuerpo oculto hace su propia animacion: se imita.
		local mode = ClimbMode(u, origin, now);
		if (ClimbStalled(u, origin, now, mode != null))
			mode = null;
		if (mode != null)
		{
			local pos = Follow(u, origin, now), vz = u.fol.v.z;
			u.climb = vz < -5 ? -1 : 1;
			Turn(u, u.ent.GetForwardVector(), dt);		// de cara al muro
			local anim = set.fall, rate = 1.0, gun = true;
			if (mode == "ladder")
			{
				anim = vz < -5 ? "Ladder_Descend" : "Ladder_Ascend";
				rate = Clamp(fabs(vz) / 25.0, 0.5, 2.0);
				gun = false;
			}
			else if (mode == "wall")
			{
				// Muro alto, en tres tramos. Sube agarrandose como por una escalera, al ritmo al
				// que sube el cuerpo oculto, hasta tener las manos en el borde; desde ahi se
				// encarama de un salto siguiendo al cuerpo oculto; arriba, de pie y con el arma.
				if (origin.z > u.climbTopZ - 12 || (vz < 8 && origin.z - u.climbZ > u.climbH * 0.5))
					u.climbTop = true;		// ya esta arriba
				// Con la pose de escalera las manos quedan ~75 por encima de los pies.
				local cap = u.climbTopZ - 72 > u.climbZ ? u.climbTopZ - 72 : u.climbZ;
				if (!u.climbTop && pos.z > cap)
					u.climbOver = true;		// manos en el borde
				if (u.climbTop)
					anim = set.idle;
				else if (u.climbOver)
					anim = set.jump;
				else
				{
					anim = "Ladder_Ascend";
					rate = Clamp(vz / 25.0, 0.5, 2.0);
					gun = false;
				}
			}
			else if (mode == "hop")
				anim = set.jump;		// muro bajo: un salto con el arma en la mano
			PlayAnim(u, anim);
			u.vel = Vector(0, 0, 0);
			Legs(u, 0.0);
			SetRate(u, rate);
			ShowGun(u, gun);
			MoveBody(u, pos);
			u.lastXY = origin;
			u.lastStep = now;
			u.budget = 0.0;
			if (gun && u.gun != null && u.gun.IsValid() && !u.active.w.melee)
				AimGun(u);
			continue;
		}
		u.climb = 0;
		ShowGun(u, u.healEnd == 0.0);
		// Los infectados corren mas que un superviviente: en el suelo se recorta el paso.
		// Al trepar o saltar no, para no romper el movimiento del motor.
		local speed = MaxSpeed(u.lastHealth, u.life);
		// El motor los mueve a saltos de varios fotogramas: se acumula lo permitido.
		local length = step.Length2D(), limit = u.budget + speed * dt;
		if (limit > speed * 0.2) limit = speed * 0.2;
		u.budget = length < limit ? limit - length : 0.0;
		if (length > limit && length < 60 && (NetProps.GetPropInt(u.ent, "m_fFlags") & 1))
		{
			local part = limit / length;
			origin = Vector(u.lastXY.x + step.x * part, u.lastXY.y + step.y * part, origin.z);
			u.ent.SetOrigin(origin);
		}
		u.lastStep = now;
		u.lastXY = origin;
		local pos = Follow(u, origin, now);
		u.vel = Vector(u.fol.v.x, u.fol.v.y, 0);
		// Con margen: los pasitos que da al llegar a su sitio (40-50 por segundo) no cuentan, y
		// para arrancar tiene que mantener la velocidad 0,1 s.
		// Para pararse tambien tiene que mantenerse despacio un momento (STOP_HOLD): los comunes
		// avanzan a trompicones y cada frenazo de un instante era quieto-correr-quieto.
		local v = u.vel.Length2D();
		if (u.moving)
		{
			if (v > 30.0)
				u.stopCand = 0.0;
			else
			{
				if (u.stopCand == 0.0)
					u.stopCand = now;
				if (now - u.stopCand >= STOP_HOLD)
				{
					u.moving = false;
					u.stopCand = 0.0;
				}
			}
		}
		else if (v > 60.0)
		{
			if (u.moveCand == 0.0)
				u.moveCand = now;
			if (now - u.moveCand >= 0.1)
			{
				u.moving = true;
				u.moveStart = now;
				u.runGait = true;
				u.gaitCand = 0.0;
			}
		}
		if (u.moving || v <= 60.0)
			u.moveCand = 0.0;
		// Correr o andar, con histeresis y un tiempo minimo antes de cambiar (GAIT_TO_RUN,
		// GAIT_TO_WALK): con la velocidad rondando el umbral alternaba las dos a cada momento.
		if (u.moving)
		{
			local wantRun = now - u.moveStart < 0.35 || v > (u.runGait ? 100.0 : 140.0);
			if (wantRun == u.runGait)
				u.gaitCand = 0.0;
			else
			{
				if (u.gaitCand == 0.0)
					u.gaitCand = now;
				if (now - u.gaitCand >= (wantRun ? GAIT_TO_RUN : GAIT_TO_WALK))
				{
					u.runGait = wantRun;
					u.gaitCand = 0.0;
				}
			}
		}
		// Apuntando mira al objetivo; si no, hacia donde corre.
		local look = null;
		if (u.busy && u.robEnt != null && u.robEnt.IsValid())
			look = u.robEnt.GetOrigin() - origin;
		else if (u.door != null && u.door.IsValid())
			look = u.door.GetCenter() - origin;
		else if (u.aiming && u.target != null && u.target.IsValid())
			look = u.target.GetOrigin() - origin;
		else if (u.moving)
			look = u.vel;
		Turn(u, look, dt);
		// Despacio anda: la carrera a medio ritmo parece patinar. Al arrancar corre (acelera en
		// 0,2 s): si no, cada arranque o frenada encadenaba tres animaciones.
		local fast = u.runGait;
		local anim = u.busy ? "Heal_Incap_Crouching" : u.moving ? (speed > 200 ? (fast ? set.run : set.walk) : speed > 120 ? set.limp : set.crawl) : speed > 200 ? set.idle : set.hurt;
		// Quieto se agacha para recargar; el francotirador ademas dispara arrodillado (y sigue
		// asi entre disparos).
		local reloading = !u.active.w.melee && now < u.active.reloadUntil;
		if (!u.moving && !u.busy && (reloading || ((u.aiming || u.state == "fire") && "sniper" in Roles[u.role])))
			anim = set.crouch;
		local rate = Legs(u, anim == set.run ? 220.0 : anim == set.limp ? 150.0 : anim == set.walk || anim == set.crawl ? 85.0 : 0.0);
		// Quieto, recargando o recien disparado: secuencia de cuerpo entero (pose de reposo,
		// punteria y gesto juntos, en fs_skeleton.mdl). Agachado si ya lo estaba. Herido no: la
		// pose base es la del sano y cada disparo lo enderezaba de golpe (el retroceso lo hace AimGun).
		local full = false;
		if (set.full != null && !u.moving && !u.busy && (anim == set.idle || anim == set.crouch))
		{
			local post = anim == set.crouch ? "_Crouching" : "_Standing";
			if (reloading)
			{
				anim = "FS_Reload_" + set.full + post;
				// La escopeta mete cartuchos en bucle; las demas acaban a la vez que la recarga.
				if (set.reloadT > 0)
					rate = Clamp(set.reloadT / u.active.w.reload, 0.5, 2.5);
				full = true;
			}
			else if (now - u.kickAt < set.shootT * 0.9)
			{
				anim = "FS_Shoot_" + set.full + post;
				full = true;
			}
		}
		if (now >= u.attackUntil)
		{
			// Los disparos vuelven a empezar el gesto (si no, una rafaga seria un solo retroceso),
			// pero no mas de una vez cada SHOT_RESTART: reiniciarlo en cada bala de una rafaga lo
			// dejaba temblando sin acabar nunca. Un disparo saltado se muestra al cumplirse el plazo.
			if (full && anim.find("FS_Shoot") == 0)
			{
				if (u.anim != anim)
					u.shotRestart = now;
				else if (u.kickAt > u.shotRestart && now - u.shotRestart >= SHOT_RESTART)
				{
					DoEntFire("!self", "SetAnimation", anim, 0.0, null, u.skel);
					u.shotRestart = now;
				}
			}
			PlayAnim(u, anim);
		}
		SetRate(u, rate);
		MoveBody(u, pos);
		if (u.gun != null && u.gun.IsValid() && !u.active.w.melee)
			AimGun(u, full);
	}
};

FS.Face <- function(u)
{
	local d = u.target.GetOrigin() - u.ent.GetOrigin();
	d.z = 0;
	d.Norm();
	u.ent.SetForwardVector(d);
};
