-- MapService : lance les parties dans un serveur privé et gère la map
--
-- SERVEUR LOBBY (public) : quand l'hôte lance, le groupe est téléporté dans un serveur réservé
--   (TeleportService:ReserveServer + TeleportAsync) avec l'id de la map en TeleportData.
--   Dans Studio la téléportation n'existe pas : la map est alors chargée dans le même serveur (mode test).
-- SERVEUR DE PARTIE (réservé) : le lobby est supprimé, seule la map est chargée, les joueurs y apparaissent.
--   Quand un joueur quitte la map, il est téléporté de nouveau vers un serveur lobby.

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local ServerMode = require(Shared:WaitForChild("ServerMode"))

local Maps = ServerStorage:WaitForChild("Maps")
local StartMap = ServerStorage:WaitForChild("StartMap")
local MapStarted = ServerStorage:WaitForChild("MapStarted")
local MapEnded = ServerStorage:WaitForChild("MapEnded")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local MapEvent = Remotes:WaitForChild("MapEvent")
local MapAction = Remotes:WaitForChild("MapAction")
local Notify = Remotes:WaitForChild("Notify")

local IS_MATCH = ServerMode.isMatch()
local IS_STUDIO = RunService:IsStudio()

local SLOT_SPACING = 1000
local WALK_SPEED = 14
local JUMP_HEIGHT = 3.5

local activeFolder = Workspace:FindFirstChild("ActiveMaps")
if not activeFolder then
	activeFolder = Instance.new("Folder")
	activeFolder.Name = "ActiveMaps"
	activeFolder.Parent = Workspace
end

local active = {} -- [partyId] = { partyId, mapId, model, spawns, members = {[userId] = true}, index, slot }
local playerMap = {} -- [userId] = partyId
local usedSlots = {} -- [slot] = true
local lastExit = {} -- [player] = os.clock()
local teleporting = {} -- [userId] = partyId (téléportation en cours depuis le lobby)

---------------------------------------------------------------------
-- Utilitaires
---------------------------------------------------------------------

local function takeSlot()
	local s = 1
	while usedSlots[s] do
		s += 1
	end
	usedSlots[s] = true
	return s
end

local function lobbyCFrame()
	local spawn = Workspace:FindFirstChild("SpawnLocation")
	if spawn then
		return spawn.CFrame + Vector3.new(0, 3, 0)
	end
	return CFrame.new(0, 5, 22)
end

local function setMovement(hum, enabled)
	if not hum then
		return
	end
	hum.WalkSpeed = enabled and WALK_SPEED or 0
	hum.JumpHeight = enabled and JUMP_HEIGHT or 0
end

local function placeCharacter(player, cf)
	local char = player.Character
	if not char then
		return
	end
	char:PivotTo(cf)
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if hrp then
		hrp.AssemblyLinearVelocity = Vector3.zero
	end
end

local function spawnCFrameFor(entry, index)
	local sp = entry.spawns[((index - 1) % #entry.spawns) + 1]
	return sp.CFrame + Vector3.new(0, 3, 0)
end

-- clone la map demandée ; offset = décalage en X (0 dans un serveur de partie)
local function loadMap(partyId, mapId, offsetX, slot, difficulty)
	local template = Maps:FindFirstChild(mapId)
	local spawnsFolder = template and template:FindFirstChild("Spawns")
	if not template or not spawnsFolder then
		warn("MapService : map introuvable ou sans dossier Spawns : " .. tostring(mapId))
		return nil
	end
	local model = template:Clone()
	model.Name = "Map_" .. tostring(partyId)
	model:SetAttribute("Difficulty", difficulty or "normal")   -- facile / normal / difficile / cauchemar
	if offsetX ~= 0 then
		model:PivotTo(model:GetPivot() + Vector3.new(offsetX, 0, 0))
	end
	model.Parent = activeFolder
	require(script.Parent:WaitForChild("DoorController")).setup(model)

	local spawns = {}
	for _, s in ipairs(model.Spawns:GetChildren()) do
		spawns[#spawns + 1] = s
	end
	table.sort(spawns, function(a, b)
		return a.Name < b.Name
	end)
	local entry = { partyId = partyId, mapId = mapId, model = model, spawns = spawns, members = {}, index = {}, slot = slot or 0 }
	active[partyId] = entry
	return entry
end

local function closeMap(partyId)
	local entry = active[partyId]
	if not entry then
		return
	end
	active[partyId] = nil
	if entry.slot and entry.slot > 0 then
		usedSlots[entry.slot] = nil
	end
	if entry.model then
		entry.model:Destroy()
	end
	MapEnded:Fire(partyId)
end

local function enterPlayer(entry, player, index)
	playerMap[player.UserId] = entry.partyId
	entry.members[player.UserId] = true
	entry.index[player.UserId] = index
	player:SetAttribute("PendingMap", entry.mapId)
	player:SetAttribute("InMap", entry.partyId)
	player:SetAttribute("Difficulty", entry.model and entry.model:GetAttribute("Difficulty") or "normal")
	local char = player.Character or player.CharacterAdded:Wait()
	local hum = char:WaitForChild("Humanoid")
	char:WaitForChild("HumanoidRootPart")
	setMovement(hum, true)
	placeCharacter(player, spawnCFrameFor(entry, index))
	MapEvent:FireClient(player, "Enter", entry.mapId)
end

-- retire le joueur de la map (sans le déplacer) ; ferme la copie locale si elle est vide
local function detach(player)
	local pid = playerMap[player.UserId]
	if not pid then
		return nil
	end
	playerMap[player.UserId] = nil
	local entry = active[pid]
	if entry then
		entry.members[player.UserId] = nil
		if not IS_MATCH and next(entry.members) == nil then
			closeMap(pid)
		end
	end
	return entry
end

-- sortie volontaire (touche X)
local function leaveMap(player)
	if not playerMap[player.UserId] then
		return
	end
	if IS_MATCH then
		-- serveur de partie : on renvoie le joueur vers un serveur lobby
		Notify:FireClient(player, "info", "n_returning")
		local options = Instance.new("TeleportOptions")
		options:SetTeleportData({ returnFromMatch = true })
		local ok, err = pcall(function()
			return TeleportService:TeleportAsync(game.PlaceId, { player }, options)
		end)
		if not ok then
			warn("MapService : retour au lobby impossible : " .. tostring(err))
			Notify:FireClient(player, "error", "n_map_error")
		end
		return
	end

	-- mode test (Studio) : on déplace le joueur vers le lobby du même serveur
	detach(player)
	player:SetAttribute("InMap", nil)
	local char = player.Character
	if char then
		local lh = char:FindFirstChildOfClass("Humanoid")
		if lh then lh.WalkSpeed = 12; lh.JumpHeight = 4 end -- le lobby est un salon ou l'on se promene
		placeCharacter(player, lobbyCFrame())
	end
	MapEvent:FireClient(player, "Exit")
end

---------------------------------------------------------------------
-- SERVEUR LOBBY : lancer une partie
---------------------------------------------------------------------

local function failParty(partyId, players)
	for _, p in ipairs(players) do
		teleporting[p.UserId] = nil
		Notify:FireClient(p, "error", "n_map_error")
	end
	MapEnded:Fire(partyId)
end

local function launchViaTeleport(partyId, mapId, userIds, difficulty)
	local plrs = {}
	for _, uid in ipairs(userIds) do
		local p = Players:GetPlayerByUserId(uid)
		if p then
			plrs[#plrs + 1] = p
		end
	end
	if #plrs == 0 then
		MapEnded:Fire(partyId)
		return
	end

	local okReserve, accessCode = pcall(function()
		return TeleportService:ReserveServer(game.PlaceId)
	end)
	if not okReserve or not accessCode then
		warn("MapService : ReserveServer a échou : " .. tostring(accessCode))
		failParty(partyId, plrs)
		return
	end

	MapStarted:Fire(partyId) -- accusé de réception pour PartyService
	local options = Instance.new("TeleportOptions")
	options.ReservedServerAccessCode = accessCode
	options:SetTeleportData({ mapId = mapId, partyId = partyId, members = userIds, difficulty = difficulty })
	for _, p in ipairs(plrs) do
		teleporting[p.UserId] = partyId
		p:SetAttribute("PendingMap", mapId)
		Notify:FireClient(p, "info", "n_teleporting")
	end

	local ok, err = pcall(function()
		return TeleportService:TeleportAsync(game.PlaceId, plrs, options)
	end)
	if not ok then
		warn("MapService : TeleportAsync a échou : " .. tostring(err))
		failParty(partyId, plrs)
	end
end

local function launchLocally(partyId, mapId, userIds, difficulty)
	-- mode test dans Studio : pas de téléportation possible, la map est chargée plus loin dans le même serveur
	if active[partyId] then
		return
	end
	local slot = takeSlot()
	local entry = loadMap(partyId, mapId, slot * SLOT_SPACING, slot, difficulty)
	if not entry then
		usedSlots[slot] = nil
		MapEnded:Fire(partyId)
		return
	end
	MapStarted:Fire(partyId)
	local count = 0
	for _, userId in ipairs(userIds) do
		local plr = Players:GetPlayerByUserId(userId)
		if plr then
			count += 1
			task.spawn(enterPlayer, entry, plr, count)
		end
	end
	if count == 0 then
		closeMap(partyId)
	end
end

if not IS_MATCH then
	StartMap.Event:Connect(function(partyId, mapId, userIds, difficulty)
		if IS_STUDIO then
			launchLocally(partyId, mapId, userIds, difficulty)
		else
			launchViaTeleport(partyId, mapId, userIds, difficulty)
		end
	end)

	TeleportService.TeleportInitFailed:Connect(function(player, _, errorMessage)
		local pid = teleporting[player.UserId]
		teleporting[player.UserId] = nil
		warn("MapService : téléportation refusée pour " .. player.Name .. " : " .. tostring(errorMessage))
		Notify:FireClient(player, "error", "n_map_error")
		if pid then
			MapEnded:Fire(pid)
		end
	end)
end

---------------------------------------------------------------------
-- SERVEUR DE PARTIE : on charge la map et on y fait apparaître les joueurs
---------------------------------------------------------------------

if IS_MATCH then
	ReplicatedStorage:SetAttribute("MatchServer", true)

	-- le lobby ne sert à rien ici : on le retire pour alléger le serveur et les clients
	local lobby = Workspace:FindFirstChild("Lobby")
	if lobby then lobby:Destroy() end
	local lobbySpawn = Workspace:FindFirstChild("SpawnLocation")
	if lobbySpawn then lobbySpawn:Destroy() end
	local basePlate = Workspace:FindFirstChild("Baseplate")
	if basePlate then basePlate:Destroy() end

	local matchEntry = nil
	local joined = 0
	local function onJoin(player)
		local data = nil
		pcall(function()
			local jd = player:GetJoinData()
			data = jd and jd.TeleportData
		end)
		if not matchEntry then
			local mapId = MapConfig.Default
			if type(data) == "table" and type(data.mapId) == "string" and MapConfig.get(data.mapId) then
				mapId = data.mapId
			end
			local diff = type(data) == "table" and type(data.difficulty) == "string" and data.difficulty or "normal"
			matchEntry = loadMap(game.PrivateServerId ~= "" and game.PrivateServerId or "match", mapId, 0, 0, diff)
		end
		if not matchEntry then
			return
		end
		joined += 1
		task.spawn(enterPlayer, matchEntry, player, joined)
	end
	Players.PlayerAdded:Connect(onJoin)
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onJoin, p)
	end
end

---------------------------------------------------------------------
-- Commun
---------------------------------------------------------------------

MapAction.OnServerEvent:Connect(function(player, action)
	if action ~= "Exit" then
		return
	end
	local now = os.clock()
	if now - (lastExit[player] or 0) < 1 then
		return
	end
	lastExit[player] = now
	leaveMap(player)
end)

-- si un joueur meurt dans la map il réapparaît à son point de départ ; sinon (lobby) il reste immobile
local function onCharacter(player, char)
	local pid = playerMap[player.UserId]
	local entry = pid and active[pid]
	local hum = char:WaitForChild("Humanoid", 10)
	char:WaitForChild("HumanoidRootPart", 10)
	if entry and playerMap[player.UserId] == pid and hum then
		setMovement(hum, true)
		placeCharacter(player, spawnCFrameFor(entry, entry.index[player.UserId] or 1))
	end
end
local function watchPlayer(player)
	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
end
Players.PlayerAdded:Connect(watchPlayer)
for _, p in ipairs(Players:GetPlayers()) do
	watchPlayer(p)
end

Players.PlayerRemoving:Connect(function(player)
	detach(player)
	teleporting[player.UserId] = nil
	lastExit[player] = nil
end)

-- lumieres qui gresillent dans les maps actives (seulement celles marquees Flicker)
task.spawn(function()
	while true do
		task.wait(math.random(6, 22) / 10)
		local list = {}
		for _, e in pairs(active) do list[#list + 1] = e end
		if #list > 0 then
			local e = list[math.random(1, #list)]
			local folder = e.model and e.model:FindFirstChild("Lights")
			local cands = {}
			if folder then
				for _, p in ipairs(folder:GetChildren()) do if p:GetAttribute("Flicker") then cands[#cands + 1] = p end end
			end
			if e.model then
				for _, p in ipairs(e.model:GetDescendants()) do
					if p.Name == "SurgicalLight" and p:GetAttribute("Flicker") then cands[#cands + 1] = p end
				end
			end
			local p = #cands > 0 and cands[math.random(1, #cands)] or nil
			local l = p and (p:FindFirstChildOfClass("PointLight") or p:FindFirstChildOfClass("SpotLight"))
			if l and p.Parent then
				local base = p:GetAttribute("BaseBrightness") or l.Brightness
				local ov = p:FindFirstChild("Diffuser")
				local diff = ov and ov.Value
				for _ = 1, math.random(3, 9) do
					if not p.Parent then break end
					local off = math.random() < 0.55
					l.Brightness = off and 0 or base * (0.2 + math.random() * 0.8)
					if diff then diff.Material = off and Enum.Material.SmoothPlastic or Enum.Material.Neon end
					local halo = p:FindFirstChild("Halo"); if halo then halo.Enabled = not off end
					task.wait(0.02 + math.random() * 0.09)
				end
				if p.Parent then
					l.Brightness = base
					if diff then diff.Material = Enum.Material.Neon end
					local halo = p:FindFirstChild("Halo"); if halo then halo.Enabled = true end
				end
			end
		end
	end
end)
