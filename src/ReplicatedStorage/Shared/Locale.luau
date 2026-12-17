-- Locale : textes du jeu en anglais (par défaut) et en français
-- Les joueurs dont la langue Roblox est le français voient le jeu en français, tous les autres en anglais.
-- Pour ajouter une langue : ajoute un bloc dans S, dans Locale.Languages et dans Locale.Names.

local Locale = {}

local S = {}

S.en = {
	title = "CAUGHT ON CAMERA",
	subtitle = "LOBBY  —  gather your team before entering the dark",
	btn_create = "CREATE A PARTY",
	btn_join = "JOIN A PARTY",
	btn_settings = "SETTINGS",
	music_on = "MUSIC: ON",
	music_off = "MUSIC: OFF",

	create_title = "NEW PARTY",
	create_sub = "Choose the team size and who can join.",
	max_players = "Max players",
	visibility = "Who can join",
	vis_public = "PUBLIC",
	vis_friends = "FRIENDS",
	vis_private = "PRIVATE",
	vis_short = "Access",
	vis_desc_public = "Anyone can see your party and join it.",
	vis_desc_friends = "Only your Roblox friends can see and join your party.",
	vis_desc_private = "Hidden from the list. Players need your 4-character code.",
	btn_create_confirm = "CREATE THE PARTY",
	btn_back = "BACK",

	browse_title = "AVAILABLE PARTIES",
	browse_one = "%d party waiting",
	browse_many = "%d parties waiting",
	browse_empty = "No party available right now.\nCreate your own!",
	players_count = "%d / %d players",
	btn_join_small = "JOIN",
	btn_full = "FULL",
	friends_tag = "FRIENDS ONLY",
	code_placeholder = "CODE",
	btn_join_code = "JOIN WITH CODE",
	err_code_len = "The code has 4 characters.",

	party_name = "%s's team",
	code_label = "CODE: %s",
	map_label = "Map",
	map_soon = "COMING SOON",
	map_ready = "READY",
	d_easy = "EASY",
	d_medium = "MEDIUM",
	d_hard = "HARD",
	host_tag = "★ HOST",
	you = "(you)",
	kick = "KICK",
	kick_confirm = "SURE?",
	waiting_slot = "Waiting for a player…",
	start = "START THE INVESTIGATION",
	cancel_start = "CANCEL START (%d)",
	waiting_host = "Waiting for the host…",
	starting_in = "Starting in %d…",
	leave = "LEAVE THE PARTY",

	settings_title = "SETTINGS",
	graphics = "Graphics quality",
	q_low = "LOW",
	q_medium = "MEDIUM",
	q_high = "HIGH",
	q_ultra = "ULTRA",
	quality_hint = "Lower it if the game lags on your device.",
	language = "Language",
	sfx = "Interface sounds",

	n_already = "You are already in a party.",
	n_starting = "This party is about to start.",
	n_full = "This party is full.",
	n_notfound = "Party not found.",
	n_badcode = "Invalid code.",
	n_nocode = "No party with this code.",
	n_friends_only = "This party is for friends only.",
	n_banned = "You were kicked from this party.",
	n_joined = "%s joined the party.",
	n_left = "%s left the party.",
	n_left_self = "You left the party.",
	n_host_now = "You are now the host.",
	n_cancel_left = "Start cancelled: a player left.",
	n_cancel_host = "Start cancelled by the host.",
	n_kicked = "You were kicked from the party.",
	n_only_host = "Only the host can do that.",
	n_too_small = "There are already more players than that in the party.",
	n_in_game = "This party is already in a game.",
	map_exit = "RETURN TO LOBBY",
	map_flashlight = "[F]  Flashlight",
		map_zoom = "[Wheel]  Zoom",
		map_run = "[Shift]  Run",
	map_exit_hint = "[X]  Return to lobby",
	map_exit_confirm = "Press X again to return to the lobby",
	n_map_error = "Could not start the map. Try again.",
	n_teleporting = "Teleporting to the map…",
	n_returning = "Returning to the lobby…",
	n_map_soon = "This map isn't ready yet… coming soon!",
	n_perf = "Low FPS detected: graphics set to %s.",
}

S.fr = {
	title = "CAUGHT ON CAMERA",
	subtitle = "LOBBY  —  réunis ton équipe avant d'entrer dans le noir",
	btn_create = "CRÉER UNE PARTY",
	btn_join = "REJOINDRE UNE PARTY",
	btn_settings = "RÉGLAGES",
	music_on = "MUSIQUE : ON",
	music_off = "MUSIQUE : OFF",

	create_title = "NOUVELLE PARTY",
	create_sub = "Choisis la taille de l'équipe et qui peut rejoindre.",
	max_players = "Joueurs maximum",
	visibility = "Qui peut rejoindre",
	vis_public = "PUBLIC",
	vis_friends = "AMIS",
	vis_private = "PRIVÉE",
	vis_short = "Accès",
	vis_desc_public = "Tout le monde peut voir ta party et la rejoindre.",
	vis_desc_friends = "Seuls tes amis Roblox peuvent voir ta party et la rejoindre.",
	vis_desc_private = "Cachée de la liste. Les joueurs ont besoin de ton code à 4 caractères.",
	btn_create_confirm = "CRÉER LA PARTY",
	btn_back = "RETOUR",

	browse_title = "PARTIES DISPONIBLES",
	browse_one = "%d party en attente",
	browse_many = "%d parties en attente",
	browse_empty = "Aucune party disponible pour l'instant.\nCrée la tienne !",
	players_count = "%d / %d joueurs",
	btn_join_small = "REJOINDRE",
	btn_full = "PLEINE",
	friends_tag = "AMIS UNIQUEMENT",
	code_placeholder = "CODE",
	btn_join_code = "REJOINDRE PAR CODE",
	err_code_len = "Le code contient 4 caractères.",

	party_name = "Équipe de %s",
	code_label = "CODE : %s",
	map_label = "Map",
	map_soon = "BIENTÔT",
	map_ready = "PRÊTE",
	d_easy = "FACILE",
	d_medium = "MOYEN",
	d_hard = "DIFFICILE",
	host_tag = "★ HÔTE",
	you = "(toi)",
	kick = "EXPULSER",
	kick_confirm = "SÛR ?",
	waiting_slot = "En attente d'un joueur…",
	start = "LANCER L'ENQUÊTE",
	cancel_start = "ANNULER LE DÉPART (%d)",
	waiting_host = "En attente de l'hôte…",
	starting_in = "Départ dans %d…",
	leave = "QUITTER LA PARTY",

	settings_title = "RÉGLAGES",
	graphics = "Qualité graphique",
	q_low = "BAS",
	q_medium = "MOYEN",
	q_high = "ÉLEVÉ",
	q_ultra = "ULTRA",
	quality_hint = "Baisse-la si le jeu rame sur ton appareil.",
	language = "Langue",
	sfx = "Sons de l'interface",

	n_already = "Tu es déjà dans une party.",
	n_starting = "Cette party est sur le point de démarrer.",
	n_full = "Cette party est pleine.",
	n_notfound = "Party introuvable.",
	n_badcode = "Code invalide.",
	n_nocode = "Aucune party avec ce code.",
	n_friends_only = "Cette party est réservée aux amis.",
	n_banned = "Tu as été expulsé de cette party.",
	n_joined = "%s a rejoint la party.",
	n_left = "%s a quitté la party.",
	n_left_self = "Tu as quitté la party.",
	n_host_now = "Tu es maintenant l'hôte.",
	n_cancel_left = "Départ annulé : un joueur est parti.",
	n_cancel_host = "Départ annulé par l'hôte.",
	n_kicked = "Tu as été expulsé de la party.",
	n_only_host = "Seul l'hôte peut faire ça.",
	n_too_small = "Il y a déjà plus de joueurs que ça dans la party.",
	n_in_game = "Cette party est déjà en jeu.",
	map_exit = "RETOUR AU LOBBY",
	map_flashlight = "[F]  Lampe torche",
		map_zoom = "[Molette]  Zoom",
		map_run = "[Maj]  Courir",
	map_exit_hint = "[X]  Retour au lobby",
	map_exit_confirm = "Appuie encore sur X pour revenir au lobby",
	n_map_error = "Impossible de lancer la map. Réessaie.",
	n_teleporting = "Téléportation vers la map…",
	n_returning = "Retour au lobby…",
	n_map_soon = "Cette map n'est pas encore prête… bientôt !",
	n_perf = "FPS faibles détectés : qualité réglée sur %s.",
}

Locale.Languages = { "en", "fr" }
Locale.Names = { en = "English", fr = "Français" }

-- Détecte la langue à partir de la langue Roblox du joueur (player.LocaleId, ex. "fr-fr", "en-us")
function Locale.detect(localeId)
	local id = string.lower(tostring(localeId or "en"))
	if string.sub(id, 1, 2) == "fr" then
		return "fr"
	end
	return "en"
end

function Locale.t(lang, key, ...)
	local tbl = S[lang] or S.en
	local s = tbl[key] or S.en[key] or key
	if select("#", ...) > 0 then
		local ok, res = pcall(string.format, s, ...)
		if ok then
			return res
		end
	end
	return s
end

return Locale
