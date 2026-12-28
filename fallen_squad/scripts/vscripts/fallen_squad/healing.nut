// Fallen Squad - curacion.

local FS = ::FallenSquad;

FS.NeedsHeal <- function(u)
{
	return u.heal != null && u.state != "retreat" && u.ent.GetHealth() <= u.life * Heals[u.heal].at;
};

// A cubierto, o a la vista si lleva demasiado sin encontrar donde.
FS.TryStartHeal <- function(u)
{
	if (!NeedsHeal(u) || Time() < u.healBan || (u.visible && (u.lowSince == 0.0 || Time() - u.lowSince < 5.0)))
		return false;
	local h = Heals[u.heal];
	u.healEnd = Time() + h.time;
	u.healProp = AttachProp(u, h.model);
	ShowGun(u, false);		// UpdateHands la mantiene apagada hasta acabar
	// Se queda quieto mientras se cura: es el momento de rematarlo.
	CommandABot({ cmd = 1, pos = u.ent.GetOrigin(), bot = u.ent });
	Debug("#" + u.id + " empieza a usar " + u.heal);
	return true;
};

// Interrumpida: guarda el botiquin o las pastillas para despues.
FS.CancelHeal <- function(u)
{
	Remove(u.healProp);
	u.healProp = null;
	u.healEnd = 0.0;
	u.lowSince = Time();
	u.healBan = Time() + 6.0;
	ShowGun(u, true);
	Debug("#" + u.id + " deja de curarse: le estan dando");
};

FS.FinishHeal <- function(u)
{
	local h = Heals[u.heal];
	local hp = u.ent.GetHealth() + u.life * h.amount;
	u.ent.SetHealth((hp > u.life ? u.life : hp).tointeger());
	PlaySound("player/items/pain_pills/pills_use_1.wav", u.ent);
	Debug("#" + u.id + " curado: " + u.ent.GetHealth());
	Remove(u.healProp);
	u.healProp = null;
	u.healEnd = 0.0;
	ShowGun(u, true);
	u.heal = null;
};
