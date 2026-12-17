-- MapConfig : liste des maps et limites des parties (partagé serveur + client)
-- Pour ajouter une map : copie une ligne dans Maps, change id/name/difficulty et mets available = true
-- quand la map est prête. difficulty : "easy", "medium" ou "hard".

local MapConfig = {}

MapConfig.MinPlayers = 1
MapConfig.MaxPlayers = 10
MapConfig.DefaultPlayers = 4

MapConfig.Default = "map02"

MapConfig.Maps = {
	{ id = "map01", name = "Map 01", names = { en = "Saint Aldric Hospital", fr = "Hôpital Saint-Aldric" }, difficulty = "easy", available = false }, -- hopital : garde pour plus tard, cache du livre,
	{ id = "map02", name = "Map 02", names = { en = "The Catacombs", fr = "Les Catacombes" }, difficulty = "medium", available = true },
	{ id = "map03", name = "Map 03", difficulty = "hard", available = false },
}

function MapConfig.get(id)
	for _, m in ipairs(MapConfig.Maps) do
		if m.id == id then
			return m
		end
	end
	return nil
end

function MapConfig.index(id)
	for i, m in ipairs(MapConfig.Maps) do
		if m.id == id then
			return i
		end
	end
	return 1
end

return MapConfig
