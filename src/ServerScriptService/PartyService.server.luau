-- PartyService : gère les parties (création, rejoindre, quitter, expulser, visibilité, map, lancement)
-- Caught on Camera — lobby
-- Le serveur n'envoie que des CODES de messages (n_joined, n_full...) : le client les traduit.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
if require(Shared:WaitForChild("ServerMode")).isMatch() then return end -- pas de lobby dans un serveur de partie
local MapConfig = require(Shared:WaitForChild("MapConfig"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PartyRequest = Remotes:WaitForChild("PartyRequest")
local PartyUpdate = Remotes:WaitForChild("PartyUpdate")
local Notify = Remotes:WaitForChild("Notify")

local ServerStorage = game:GetService("ServerStorage")
local StartMap = ServerStorage:WaitForChild("StartMap")
local MapEnded = ServerStorage:WaitForChild("MapEnded")
local MapStarted = ServerStorage:WaitForChild("MapStarted")

local MIN_SIZE = MapConfig.MinPlayers
local MAX_SIZE = MapConfig.MaxPlayers
local DEFAULT_SIZE = MapConfig.DefaultPlayers
local COUNTDOWN = 5 -- secondes avant le départ
local ACTION_COOLDOWN = 0.25 -- anti-spam par joueur
local CODE_CHARS = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"
local VISIBILITIES = { public = true, friends = true, private = true }

local parties = {} -- [partyId] = party
local partyOf = {} -- [userId] = partyId
local lastAction = {} -- [player] = os.clock()
local friendCache = {} -- [hostUserId][userId] = bool
local nextId = 0

local broadcast -- déclarée plus bas

---------------------------------------------------------------------
-- Utilitaires
---------------------------------------------------------------------

local function notify(player, kind, code, arg)
	if player and player.Parent then
		Notify:FireClient(player, kind, code, arg)
	end
end

local function notifyMembers(party, kind, code, arg, exceptUserId)
	for _, userId in ipairs(party.members) do
		if userId ~= exceptUserId then
			notify(Players:GetPlayerByUserId(userId), kind, code, arg)
		end
	end
end

local function displayName(userId)
	local plr = Players:GetPlayerByUserId(userId)
	return plr and plr.DisplayName or "???"
end

local function generateCode()
	local code
	repeat
		local chars = {}
		for i = 1, 4 do
			local r = math.random(1, #CODE_CHARS)
			chars[i] = string.sub(CODE_CHARS, r, r)
		end
		code = table.concat(chars)
		local taken = false
		for _, p in pairs(parties) do
			if p.code == code then
				taken = true
				break
			end
		end
	until not taken
	return code
end

local function sanitizeSize(value)
	local n = tonumber(value)
	if not n or n ~= n then
		n = DEFAULT_SIZE
	end
	return math.clamp(math.floor(n), MIN_SIZE, MAX_SIZE)
end

local DIFFS = { easy = true, normal = true, hard = true, nightmare = true }
local function sanitizeDifficulty(value)
	if type(value) == "string" and DIFFS[value] then return value end
	return "normal"
end

local function sanitizeVisibility(value)
	if type(value) == "string" and VISIBILITIES[value] then
		return value
	end
	return "public"
end

---------------------------------------------------------------------
-- Amis (mode "amis uniquement")
---------------------------------------------------------------------

-- peut attendre (appel réseau) : à utiliser dans un handler ou un task.spawn, jamais dans broadcast
local function isFriendOfHost(hostId, userId)
	if hostId == userId then
		return true
	end
	local row = friendCache[hostId]
	if row and row[userId] ~= nil then
		return row[userId]
	end
	local host = Players:GetPlayerByUserId(hostId)
	if not host then
		return false
	end
	local ok, res = pcall(function()
		return host:IsFriendsWith(userId)
	end)
	row = friendCache[hostId]
	if not row then
		row = {}
		friendCache[hostId] = row
	end
	row[userId] = ok and res == true
	return row[userId]
end

local function visibleTo(party, userId)
	if party.visibility == "public" then
		return true
	end
	if party.visibility == "friends" then
		if party.hostId == userId then
			return true
		end
		local row = friendCache[party.hostId]
		return row ~= nil and row[userId] == true
	end
	return false
end

local function refreshFriends(party)
	if party.visibility ~= "friends" then
		return
	end
	task.spawn(function()
		local changed = false
		for _, plr in ipairs(Players:GetPlayers()) do
			local row = friendCache[party.hostId]
			if plr.UserId ~= party.hostId and (not row or row[plr.UserId] == nil) then
				isFriendOfHost(party.hostId, plr.UserId)
				changed = true
			end
		end
		if changed then
			broadcast()
		end
	end)
end

---------------------------------------------------------------------
-- Envoi de l'état aux clients
---------------------------------------------------------------------

local function snapshot(party)
	local members = {}
	for _, userId in ipairs(party.members) do
		members[#members + 1] = {
			userId = userId,
			name = displayName(userId),
			isHost = userId == party.hostId,
		}
	end
	return {
		id = party.id,
		code = party.code,
		hostId = party.hostId,
		hostName = displayName(party.hostId),
		members = members,
		maxSize = party.maxSize,
		visibility = party.visibility,
		mapId = party.mapId,
		difficulty = party.difficulty,
		starting = party.starting,
		startAt = party.startAt,
	}
end

function broadcast()
	local all = {}
	for _, party in pairs(parties) do
		if party.visibility ~= "private" and not party.starting and not party.inMap then
			all[#all + 1] = party
		end
	end
	table.sort(all, function(a, b)
		return a.id < b.id
	end)

	for _, plr in ipairs(Players:GetPlayers()) do
		local list = {}
		for _, party in ipairs(all) do
			if visibleTo(party, plr.UserId) then
				list[#list + 1] = {
					id = party.id,
					hostName = displayName(party.hostId),
					count = #party.members,
					maxSize = party.maxSize,
					visibility = party.visibility,
					mapId = party.mapId,
					difficulty = party.difficulty,
				}
			end
		end
		local mine = nil
		local pid = partyOf[plr.UserId]
		if pid and parties[pid] then
			mine = snapshot(parties[pid])
		end
		PartyUpdate:FireClient(plr, list, mine)
	end
end

---------------------------------------------------------------------
-- Logique des parties
---------------------------------------------------------------------

local function cancelCountdown(party)
	if party.starting then
		party.starting = false
		party.startAt = nil
		party.token += 1
		return true
	end
	return false
end

local function removeMember(userId)
	local pid = partyOf[userId]
	if not pid then
		return nil
	end
	partyOf[userId] = nil
	local party = parties[pid]
	if not party then
		return nil
	end

	local idx = table.find(party.members, userId)
	if idx then
		table.remove(party.members, idx)
	end

	if #party.members == 0 then
		parties[pid] = nil
		return nil
	end

	if cancelCountdown(party) then
		notifyMembers(party, "error", "n_cancel_left")
	end

	if party.hostId == userId then
		party.hostId = party.members[1]
		notify(Players:GetPlayerByUserId(party.hostId), "info", "n_host_now")
		refreshFriends(party)
	end
	return party
end

local function joinParty(player, party)
	if partyOf[player.UserId] then
		notify(player, "error", "n_already")
		return
	end
	if party.banned[player.UserId] then
		notify(player, "error", "n_banned")
		return
	end
	-- vérification des amis (peut attendre), puis on revérifie l'état de la party
	if party.visibility == "friends" and not isFriendOfHost(party.hostId, player.UserId) then
		notify(player, "error", "n_friends_only")
		return
	end
	if parties[party.id] ~= party or partyOf[player.UserId] then
		notify(player, "error", "n_notfound")
		return
	end
	if party.inMap then
		notify(player, "error", "n_in_game")
		return
	end
	if party.starting then
		notify(player, "error", "n_starting")
		return
	end
	if #party.members >= party.maxSize then
		notify(player, "error", "n_full")
		return
	end

	table.insert(party.members, player.UserId)
	partyOf[player.UserId] = party.id
	notifyMembers(party, "info", "n_joined", player.DisplayName, player.UserId)
	broadcast()
end

local function launchParty(party)
	party.starting = false
	party.startAt = nil
	local map = MapConfig.get(party.mapId)
	if not map or not map.available then
		notifyMembers(party, "info", "n_map_soon")
	else
		party.inMap = true
		party.mapAck = false
		StartMap:Fire(party.id, party.mapId, table.clone(party.members), party.difficulty or "normal")
		-- garde-fou : si MapService ne repond pas, la party redevient disponible
		task.delay(8, function()
			if parties[party.id] == party and party.inMap and not party.mapAck then
				party.inMap = false
				notifyMembers(party, "error", "n_map_error")
				broadcast()
			end
		end)
	end
	broadcast()
end

local function startCountdown(party)
	party.starting = true
	party.startAt = workspace:GetServerTimeNow() + COUNTDOWN
	party.token += 1
	local token = party.token
	broadcast()

	task.delay(COUNTDOWN, function()
		if parties[party.id] == party and party.starting and party.token == token then
			launchParty(party)
		end
	end)
end

local function getOwnParty(player)
	local pid = partyOf[player.UserId]
	return pid and parties[pid] or nil
end

local function getHostParty(player)
	local party = getOwnParty(player)
	if not party then
		return nil
	end
	if party.hostId ~= player.UserId then
		notify(player, "error", "n_only_host")
		return nil
	end
	return party
end

---------------------------------------------------------------------
-- Actions envoyées par les clients
---------------------------------------------------------------------

local handlers = {}

function handlers.Sync(player)
	broadcast()
end

function handlers.Create(player, data)
	if partyOf[player.UserId] then
		notify(player, "error", "n_already")
		return
	end
	if type(data) ~= "table" then
		data = {}
	end

	nextId += 1
	local party = {
		id = nextId,
		code = generateCode(),
		hostId = player.UserId,
		members = { player.UserId },
		maxSize = sanitizeSize(data.maxSize),
		visibility = sanitizeVisibility(data.visibility),
		mapId = (type(data.mapId) == "string" and MapConfig.get(data.mapId) and MapConfig.get(data.mapId).available) and data.mapId or MapConfig.Default, -- histoire choisie dans le livre
		difficulty = sanitizeDifficulty(data.difficulty),
		banned = {},
		starting = false,
		startAt = nil,
		token = 0,
	}
	parties[party.id] = party
	partyOf[player.UserId] = party.id
	broadcast()
	refreshFriends(party)
end

function handlers.Join(player, data)
	local id = type(data) == "table" and data.partyId or nil
	local party = type(id) == "number" and parties[id] or nil
	if not party or party.visibility == "private" then
		notify(player, "error", "n_notfound")
		return
	end
	joinParty(player, party)
end

function handlers.JoinCode(player, data)
	local code = type(data) == "table" and data.code or nil
	if type(code) ~= "string" or #code ~= 4 then
		notify(player, "error", "n_badcode")
		return
	end
	code = string.upper(code)
	for _, party in pairs(parties) do
		if party.code == code then
			joinParty(player, party)
			return
		end
	end
	notify(player, "error", "n_nocode")
end

function handlers.Leave(player)
	if not partyOf[player.UserId] then
		return
	end
	local party = removeMember(player.UserId)
	if party then
		notifyMembers(party, "info", "n_left", player.DisplayName)
	end
	notify(player, "info", "n_left_self")
	broadcast()
end

function handlers.Kick(player, data)
	local party = getHostParty(player)
	if not party then
		return
	end
	local targetId = type(data) == "table" and data.userId or nil
	if type(targetId) ~= "number" or targetId == player.UserId or partyOf[targetId] ~= party.id then
		return
	end
	local target = Players:GetPlayerByUserId(targetId)
	party.banned[targetId] = true -- ne peut plus rejoindre cette party
	removeMember(targetId)
	notify(target, "error", "n_kicked")
	broadcast()
end

function handlers.SetVisibility(player, data)
	local party = getHostParty(player)
	if not party or party.starting then
		return
	end
	local value = type(data) == "table" and data.visibility or nil
	if type(value) ~= "string" or not VISIBILITIES[value] then
		return
	end
	party.visibility = value
	broadcast()
	refreshFriends(party)
end

function handlers.SetSize(player, data)
	local party = getHostParty(player)
	if not party or party.starting then
		return
	end
	local size = sanitizeSize(type(data) == "table" and data.maxSize or nil)
	if size < #party.members then
		notify(player, "error", "n_too_small")
		return
	end
	party.maxSize = size
	broadcast()
end

function handlers.SetMap(player, data)
	local party = getHostParty(player)
	if not party or party.starting then
		return
	end
	local id = type(data) == "table" and data.mapId or nil
	if type(id) ~= "string" or not MapConfig.get(id) then
		return
	end
	party.mapId = id
	broadcast()
end

function handlers.Start(player)
	local party = getHostParty(player)
	if not party or party.starting then
		return
	end
	if party.inMap then
		notify(player, "error", "n_in_game")
		return
	end
	startCountdown(party)
end

function handlers.Cancel(player)
	local party = getHostParty(player)
	if not party then
		return
	end
	if cancelCountdown(party) then
		notifyMembers(party, "info", "n_cancel_host")
		broadcast()
	end
end

PartyRequest.OnServerEvent:Connect(function(player, action, data)
	if type(action) ~= "string" then
		return
	end
	local handler = handlers[action]
	if not handler then
		return
	end
	local now = os.clock()
	if now - (lastAction[player] or 0) < ACTION_COOLDOWN then
		return
	end
	lastAction[player] = now
	handler(player, data)
end)

Players.PlayerAdded:Connect(function()
	task.delay(1.5, function()
		for _, party in pairs(parties) do
			refreshFriends(party)
		end
		broadcast()
	end)
end)

Players.PlayerRemoving:Connect(function(player)
	local party = removeMember(player.UserId)
	if party then
		notifyMembers(party, "info", "n_left", player.DisplayName)
	end
	lastAction[player] = nil
	friendCache[player.UserId] = nil
	for _, row in pairs(friendCache) do
		row[player.UserId] = nil
	end
	broadcast()
end)

-- la map est terminee (tout le monde est revenu) : la party redevient disponible
MapEnded.Event:Connect(function(partyId)
	local party = parties[partyId]
	if party then
		party.inMap = false
		broadcast()
	end
end)

MapStarted.Event:Connect(function(partyId)
	local party = parties[partyId]
	if party then
		party.mapAck = true
	end
end)
