// Fallen Squad - robo: botiquines y armas que quitan a los supervivientes.

local FS = ::FallenSquad;

// Lo mejor que lleva encima un superviviente: { info, ent } o null.
FS.BestCarried <- function(player)
{
	local inv = {};
	GetInvTable(player, inv);
	foreach (info in Stealable)
		foreach (ent in inv)
			if (ent != null && ent.IsValid() && ent.GetClassname() == info.cls)
				return { info = info, ent = ent };
	return null;
};

FS.LooseInfo <- function(ent)
{
	foreach (info in Stealable)
		if (ent.GetClassname() == info.cls)
			return info;
	return null;
};

FS.CanRob <- function(ent)
{
	if (ent == null || !ent.IsValid())
		return false;
	if (ent.GetClassname() != "player")
		return IsFreeWeapon(ent);
	return !ent.IsDead() && ent.IsIncapacitated() && !ent.IsHangingFromLedge() && BestCarried(ent) != null;
};

// Uno de ellos se acerca al abatido si nadie en pie lo protege de cerca.
FS.TryRob <- function(u)
{
	local now = Time();
	if (u.robbed >= 2 || now < u.nextRob || now < StrikeAt || now - u.hurtAt < 1.5 || u.state == "charge")
		return false;
	u.nextRob = now + 1.5;
	local standing = [], options = [], here = u.ent.GetOrigin();
	foreach (o in Units)
		if (o.state == "rob") return false;
	foreach (s in Survivors())
	{
		if (!s.IsIncapacitated()) standing.append(s);
		else if (CanRob(s)) options.append(s);
	}
	// Lo que se le cayo a un muerto.
	local body = null, ent = null;
	while (body = Entities.FindByClassname(body, "survivor_death_model"))
	{
		ent = null;
		while (ent = Entities.FindInSphere(ent, body.GetOrigin(), 150))
			if (LooseInfo(ent) != null && IsFreeWeapon(ent)) options.append(ent);
	}
	local area = NavMesh.GetNearestNavArea(here, 300, false, true);
	if (area == null)
		return false;
	foreach (e in options)
	{
		local pos = e.GetOrigin();
		if ((pos - here).Length() > 900 || NearestDist(pos, standing) < 180 || !PathOk(area, pos, 1500.0))
			continue;
		Enter(u, "rob", 12.0);
		u.robEnt = e;
		return true;
	}
	return false;
};

FS.ThinkRob <- function(u)
{
	local now = Time();
	if (!CanRob(u.robEnt) || now > u.stateUntil || u.stateHealth - u.ent.GetHealth() > u.life * 0.2)
	{
		u.nextRob = now + 5.0;
		return Enter(u, "cover", 2.0);
	}
	local d = u.ent.GetOrigin() - u.robEnt.GetOrigin();
	u.busy = d.Length2D() < 105 && fabs(d.z) < 80;
	if (u.busy)
	{
		// Agachado unos segundos junto a la victima: hay tiempo de impedirlo.
		if (u.robSince == 0.0) u.robSince = now;
		else if (now - u.robSince > 2.5) return Steal(u);
		if (d.Length2D() > 60)
			return GoTo(u, u.ent.GetOrigin(), 0.3);
	}
	else
		u.robSince = 0.0;
	d.z = 0;
	d.Norm();
	GoTo(u, u.robEnt.GetOrigin() + d * 75, 0.4);
};

FS.Steal <- function(u)
{
	local from = u.robEnt, info = null, ent = from, who = null;
	if (from.GetClassname() == "player")
	{
		local best = BestCarried(from);
		info = best.info;
		ent = best.ent;
		who = from.GetPlayerName();
	}
	else
		info = LooseInfo(from);
	ent.Kill();
	// Lo usa el si le falta; si no, lo carga y lo suelta al morir. Con loot = 0 siempre lo
	// carga: es lo unico que suelta.
	if (Cfg.loot && "heal" in info && u.heal == null) u.heal = info.heal;
	else if (Cfg.loot && "throwable" in info && info.throwable == "pipe" && u.throwable == null) u.throwable = info.throwable;
	else u.loot.append(Item(info.cls, null, true));
	if (who != null)
		SayAll("Un soldado le robó " + info.label + " a " + who + ". Mátalo para recuperar el botín.",
			"A soldier stole " + info.label_en + " from " + who + ". Kill it to get the loot back.");
	Log("soldado #" + u.id + " roba " + info.cls + (who != null ? " a " + who : " del suelo"));
	u.robbed++;
	u.nextRob = Time() + 8.0;
	Enter(u, "cover", 3.0);
};
