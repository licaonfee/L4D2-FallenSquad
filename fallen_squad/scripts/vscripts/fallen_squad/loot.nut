// Fallen Squad - botin: armas mejores que recogen del suelo.

local FS = ::FallenSquad;

// Que ganaria recogiendo esta entidad: "primary" o null. Solo cambia a un arma mejor
// de su clase (el de asalto no suelta la escopeta por un fusil).
FS.LootSlot <- function(u, ent)
{
	local model = ent.GetModelName().tolower();
	if (!(model in PrimaryByModel))
		return null;		// las armas cuerpo a cuerpo no les interesan
	local up = Roles[u.role].up;
	local have = up.find(u.primary.w.name), want = up.find(PrimaryByModel[model].name);
	return want != null && (have == null || want > have) ? "primary" : null;
};

FS.IsFreeWeapon <- function(ent)
{
	return ent.GetClassname().find("weapon_") == 0 && ent.GetMoveParent() == null
		&& (!NetProps.HasProp(ent, "m_hOwner") || NetProps.GetPropEntity(ent, "m_hOwner") == null);
};

// Busca armas mejores cerca y va a por ellas. Las T2 tienen prioridad sobre el resto.
FS.SeekWeapon <- function(u, dist)
{
	local now = Time();
	if (u.goal != null)
	{
		if (!u.goal.IsValid() || !IsFreeWeapon(u.goal))
			u.goal = null;
		else if (now > u.goalUntil)
		{
			u.ignored[u.goal.GetEntityIndex()] <- true;		// no pudo llegar
			u.goal = null;
		}
		else
		{
			local d = u.goal.GetOrigin() - u.ent.GetOrigin();
			if (d.Length2D() < 90 && fabs(d.z) < 80)
				TakeWeapon(u, u.goal);
		}
		return;
	}
	if (now < u.nextLoot)
		return;
	u.nextLoot = now + 2.0;

	local best = null, bestScore = 1e9, ent = null;
	local origin = u.ent.GetOrigin();
	// Con un superviviente encima solo se desvia por algo muy cercano.
	local radius = u.visible && dist < 300 ? 250 : LOOT_RADIUS;
	local taken = {}, survivors = Survivors();		// una vez, no por cada arma candidata
	foreach (o in Units)
		if (o.goal != null && o.goal.IsValid()) taken[o.goal] <- true;
	while (ent = Entities.FindInSphere(ent, origin, radius))
	{
		if (ent in taken || ent.GetEntityIndex() in u.ignored || !IsFreeWeapon(ent))
			continue;
		local slot = LootSlot(u, ent);
		if (slot == null)
			continue;
		local score = (ent.GetOrigin() - origin).Length();
		if (NearestDist(ent.GetOrigin(), survivors) < 300)
			continue;		// no se mete entre los supervivientes por un arma
		if (slot != "primary")
		{
			// No abandona la emboscada por una secundaria lejana.
			if (score > 300) continue;
			score += 1000;
		}
		if (score < bestScore) { best = ent; bestScore = score; }
	}
	if (best != null)
	{
		u.goal = best;
		u.goalUntil = now + 12.0;
		u.nextMove = 0.0;
		Debug("#" + u.id + " va a por " + best.GetModelName());
	}
};

FS.TakeWeapon <- function(u, ent)
{
	u.goal = null;
	u.nextMove = 0.0;
	local which = LootSlot(u, ent);
	if (which == null)
		return;
	local model = ent.GetModelName().tolower();
	local w = which == "primary" ? PrimaryByModel[model] : MeleeByModel[model];

	// Los puntos de armas del mapa quedan intactos; un arma suelta se la lleva
	// y la suelta al morir.
	local old = which == "primary" ? u.primary : u.secondary;
	if (old.item != null)
		u.loot.append(old.item);
	local slot = MakeSlot(w);
	local cls = ent.GetClassname();
	if (cls.find("_spawn") == null)
	{
		local item = Item(cls, null, true);
		if (cls == "weapon_melee")
			item.melee = NetProps.GetPropString(ent, "m_strMapSetScriptName");
		else
		{
			item.clip = NetProps.GetPropInt(ent, "m_iClip1");
			item.ammo = NetProps.GetPropInt(ent, "m_iExtraPrimaryAmmo");
		}
		slot.item = item;
		ent.Kill();
	}
	if (which == "primary") u.primary = slot;
	else u.secondary = slot;
	Equip(u, slot);
	u.nextShot = Time() + 0.8;
	Log("soldado #" + u.id + " recoge " + w.name);
};

// taken: lo cogio del mapa o de un superviviente; lo devuelve aunque loot sea 0.
FS.Item <- function(cls, melee = null, taken = false) { return { cls = cls, melee = melee, clip = -1, ammo = -1, taken = taken }; };

// Sus dos armas, lo que no llego a usar y lo robado; nunca se va sin nada util.
// Con loot = 0, solo lo que cogio del mapa o robo.
// hand: el arma de la mano ({ cls, pos, ang }) o null.
FS.DropEverything <- function(u, hand = null)
{
	local items = u.loot;
	foreach (slot in [u.primary, u.secondary])
		items.append(slot.item != null ? slot.item : Item(slot.w.cls, "script" in slot.w ? slot.w.script : null));
	if (Cfg.loot)
	{
		foreach (s in Stealable)
		{
			if ("heal" in s && s.heal == u.heal)
				items.append(Item(s.cls));
			if ("throwable" in s && s.throwable == u.throwable)
				for (local i = 0; i <= u.extra; i++)
					items.append(Item(s.cls));
		}
		local supplies = false;
		foreach (item in items)
			foreach (s in Stealable)
				if (item.cls == s.cls) supplies = true;
		if (!supplies)
			items.append(Item(RandomInt(0, 1) ? "weapon_pain_pills" : "weapon_adrenaline"));
	}
	else
	{
		local back = [];
		foreach (item in items)
			if (item.taken) back.append(item);
		items = back;
	}
	foreach (item in items)
	{
		if (hand != null && item.cls == hand.cls)
		{
			DropLoot(item, u.lastPos, hand);
			hand = null;
		}
		else
			DropLoot(item, u.lastPos);
	}
	u.loot = [];
};

FS.DropLoot <- function(item, pos, hand = null)
{
	// Repartido alrededor, sin atravesar paredes.
	local from = pos + Vector(0, 0, 30);
	local t = { start = from, end = from + Vector(RandomInt(-30, 30), RandomInt(-30, 30), 0), mask = MASK_SOLID };
	TraceLine(t);
	local keys = { origin = t.hit ? from : t.end, angles = Vector(0, RandomInt(0, 359), 0) };
	// El arma de la mano sale de donde estaba y cae por su peso (si no queda dentro de una pared).
	if (hand != null)
	{
		local h = { start = from, end = hand.pos, mask = MASK_SOLID };
		TraceLine(h);
		if (!h.hit)
			keys = { origin = hand.pos, angles = Vector(hand.ang.x, hand.ang.y, hand.ang.z) };
	}
	if (item.melee != null)
		keys.melee_script_name <- item.melee;
	local ent = SpawnEntityFromTable(item.cls, keys);
	if (!ent)
		return;
	// Cada campana admite solo algunas armas cuerpo a cuerpo; las demas salen rotas.
	if (item.cls == "weapon_melee" && !(ent.GetModelName().tolower() in MeleeByModel))
	{
		ent.Kill();
		return;
	}
	if (item.clip >= 0)
	{
		NetProps.SetPropInt(ent, "m_iClip1", item.clip);
		NetProps.SetPropInt(ent, "m_iExtraPrimaryAmmo", item.ammo);
	}
	else if (item.cls != "weapon_pistol_magnum")
	{
		local clip = NetProps.GetPropInt(ent, "m_iClip1");
		if (clip > 0 && clip < 255 && item.cls != "weapon_chainsaw")
			NetProps.SetPropInt(ent, "m_iExtraPrimaryAmmo", clip * 3);
	}
	Debug("suelta " + item.cls);
};
