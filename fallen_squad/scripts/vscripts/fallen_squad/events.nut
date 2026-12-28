// Fallen Squad - eventos del juego.

::FallenSquadEvents <-
{
	function OnGameEvent_player_death(params)
	{
		if (!("entityid" in params))
			return;
		foreach (u in ::FallenSquad.Units)
			if (u.ent.IsValid() && u.ent.GetEntityIndex() == params.entityid)
			{
				u.died = true;
				// En el mismo instante: si se espera al siguiente repaso (hasta 0,1 s), el cuerpo
				// oculto empieza su muerte. El fuego no: ahi SurviveFire le da otro cuerpo y el
				// soldado sigue.
				if (!("type" in params) || !(params.type & 8))
					::FallenSquad.Fall(u);
			}
	}

	function OnGameEvent_infected_hurt(params)
	{
		foreach (u in ::FallenSquad.Units)
			if (u.ent.IsValid() && u.ent.GetEntityIndex() == params.entityid)
				::FallenSquad.LimitDamage(u, params.amount, params.type, params.attacker);
	}

	// Comandos de chat, solo para el anfitrion: !caidos, !emboscada y !caido [papel] [arma].
	// Ejemplo: !caido asalto spas. Lo que no se indica se sortea. En ingles: !fallen, !ambush
	// y !soldier [role] [weapon], con los nombres de RoleEn y WeaponEn (!soldier assault spas).
	// !fs (menu de ajustes, menu.nut) lo puede usar cualquiera para verlos; cambiarlos, solo el anfitrion.
	// Al empezar el final el juego borra los comunes, y con ellos a los soldados (ver UpdateUnits).
	function OnGameEvent_finale_start(params)
	{
		::FallenSquad.FinaleAt = Time();
	}

	function OnGameEvent_player_say(params)
	{
		if (!("userid" in params) || !("text" in params))
			return;
		local player = GetPlayerFromUserID(params.userid);
		if (player == null || IsPlayerABot(player))
			return;
		local words = split(params.text.tolower(), " ");
		if (words.len() == 0)
			return;
		local fs = ::FallenSquad;
		local host = player == GetListenServerHost();
		if (words[0] == "!fs")
			return fs.MenuCommand(player, words, host);
		if (!host)
			return;
		foreach (i, word in words)
			words[i] = fs.FromEnglish(fs.WeaponEn, fs.FromEnglish(fs.RoleEn, word));
		if (words[0] == "!caidos" || words[0] == "!caídos" || words[0] == "!fallen")
			fs.Info(player);
		else if (words[0] == "!caido" || words[0] == "!caído" || words[0] == "!soldier")
		{
			local role = fs.RoleOrder[RandomInt(0, fs.RoleOrder.len() - 1)];
			foreach (word in words)
				if (word in fs.Roles) role = word;
			local guns = fs.RandomWeapons(role);
			local load = fs.Loadouts[fs.RoleOrder.find(role) % fs.Loadouts.len()];
			foreach (word in words)
				if (word in fs.Weapons && fs.Weapons[word].tier > 0)
					guns.primary = word;
			fs.SpawnInFront(player, guns, load);
		}
		else if (words[0] == "!emboscada" || words[0] == "!ambush")
		{
			if (!fs.Active)
				return fs.Say(player, fs.Tr(player, "no hay emboscadas en este modo de juego (solo cooperativo, realismo y versus)",
					"there are no ambushes in this game mode (co-op, realism and versus only)"));
			local n = fs.ForceAmbush();
			fs.Say(player, fs.Tr(player, "emboscada en camino: " + n + " soldados", "ambush incoming: " + n + " soldiers")
				+ (Director.HasAnySurvivorLeftSafeArea() ? "" : fs.Tr(player, " (al salir del refugio)", " (once you leave the saferoom)")));
		}
	}
}

__CollectEventCallbacks(::FallenSquadEvents, "OnGameEvent_", "GameEventCallbacks", RegisterScriptGameEventListener);
