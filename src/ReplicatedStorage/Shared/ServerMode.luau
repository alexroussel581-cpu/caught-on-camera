-- ServerMode : dit si ce serveur est le lobby ou un serveur de partie (privé, réservé à un groupe)
--
-- Un serveur réservé (TeleportService:ReserveServer) a un PrivateServerId et aucun propriétaire.
-- Dans ce cas, le lobby n'est pas chargé : seule la map est jouée, avec les joueurs téléportés depuis le lobby.
-- Pour tester ce mode dans Studio : ReplicatedStorage > Attributs > ForceMatch (bool) = true.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerMode = {}

function ServerMode.isMatch()
	if ReplicatedStorage:GetAttribute("ForceMatch") == true then
		return true
	end
	return game.PrivateServerId ~= "" and game.PrivateServerOwnerId == 0
end

return ServerMode
