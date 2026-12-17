-- SettingsService : sauvegarde les réglages des joueurs (qualité graphique, langue, sons, musique)
-- Utilise un DataStore. Si les services API ne sont pas activés dans Studio, les réglages
-- fonctionnent quand même pendant la session (ils ne sont juste pas sauvegardés).

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local GetSettings = Remotes:WaitForChild("GetSettings")
local SaveSettings = Remotes:WaitForChild("SaveSettings")

local store = nil
pcall(function()
	store = DataStoreService:GetDataStore("PlayerSettings_v1")
end)

local QUALITY = { low = true, medium = true, high = true, ultra = true }
local LANGS = { en = true, fr = true }

local cache = {} -- [userId] = settings
local saveToken = {} -- [userId] = n
local lastSave = {} -- [player] = os.clock()

local function sanitize(d)
	local out = {}
	if type(d) ~= "table" then
		return out
	end
	if type(d.quality) == "string" and QUALITY[d.quality] then
		out.quality = d.quality
	end
	if type(d.lang) == "string" and LANGS[d.lang] then
		out.lang = d.lang
	end
	if type(d.autoQuality) == "boolean" then
		out.autoQuality = d.autoQuality
	end
	if type(d.sfx) == "boolean" then
		out.sfx = d.sfx
	end
	if type(d.musicOn) == "boolean" then
		out.musicOn = d.musicOn
	end
	return out
end

local function loadFor(player)
	local cached = cache[player.UserId]
	if cached then
		return cached
end
	local data = {}
	if store then
		local ok, res = pcall(function()
			return store:GetAsync("u_" .. player.UserId)
		end)
		if ok then
			data = sanitize(res)
		end
	end
	cache[player.UserId] = data
	return data
end

local function saveFor(userId)
	local data = cache[userId]
	if not store or not data then
		return
	end
	pcall(function()
		store:SetAsync("u_" .. userId, data)
	end)
end

GetSettings.OnServerInvoke = function(player)
	return loadFor(player)
end

SaveSettings.OnServerEvent:Connect(function(player, data)
	local now = os.clock()
	if now - (lastSave[player] or 0) < 0.5 then
		return
	end
	lastSave[player] = now

	cache[player.UserId] = sanitize(data)
	local userId = player.UserId
	saveToken[userId] = (saveToken[userId] or 0) + 1
	local token = saveToken[userId]
	task.delay(5, function()
		if saveToken[userId] == token then
			saveFor(userId)
		end
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	saveFor(player.UserId)
	cache[player.UserId] = nil
	saveToken[player.UserId] = nil
	lastSave[player] = nil
end)
