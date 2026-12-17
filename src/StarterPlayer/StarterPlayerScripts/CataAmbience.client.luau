-- Ambiance sonore des Catacombes (map02) : echo de cave, gouttes, eboulis, metro au loin,
-- pas fantomes derriere le joueur, chuchotements rares, clapotis dans la zone inondee.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local MAP_ID = "map02"
local ID = {
	drone = 9112775624,
	drips = { 9120510269, 9126181980, 9126179016, 125979231564558, 111137760453716 },
	dust = { 9118770617, 9125932544, 9118689425 },
	rumble = { 9114343925, 9119387133, 9119386733 },
	steps = { 85824114168429, 134198028174546 },
	whisper = { 2643071410, 128699976960071 },
	splash = { 9117940837, 9119293555 },
}

local running = false
local folder, bed, oldReverb
local rng = Random.new()

local function mapModel()
	local pid = player:GetAttribute("InMap")
	if not pid then return nil end
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("Model") and d.Name == "Map_" .. tostring(pid) then return d end
	end
end

local function root()
	local c = player.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end

-- son 3D ponctuel a une position
local function play3D(id, pos, vol, pitch, maxDist)
	if not folder then return end
	local a = Instance.new("Attachment")
	a.WorldPosition = pos
	a.Parent = workspace.Terrain
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = vol; s.PlaybackSpeed = pitch or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 6; s.RollOffMaxDistance = maxDist or 70
	s.Parent = a
	s:Play()
	task.delay(12, function() a:Destroy() end)
end

local function play2D(id, vol, pitch)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = vol; s.PlaybackSpeed = pitch or 1
	s.Parent = folder
	s:Play()
	task.delay(15, function() s:Destroy() end)
end

-- un point dans une galerie proche (centre d'un module) a une distance donnee
local function galleryPoint(minD, maxD)
	local m = mapModel(); local r = root()
	if not (m and r) then return nil end
	local g = m:FindFirstChild("Galleries")
	if not g then return nil end
	local list = {}
	for _, p in ipairs(g:GetChildren()) do
		if p:IsA("BasePart") then
			local d = (p.Position - r.Position).Magnitude
			if d > minD and d < maxD then list[#list + 1] = p end
		end
	end
	if #list == 0 then return nil end
	local p = list[rng:NextInteger(1, #list)]
	return Vector3.new(p.Position.X, r.Position.Y + rng:NextNumber(-1, 3), p.Position.Z)
end

local function pick(t) return t[rng:NextInteger(1, #t)] end

local function loop(minW, maxW, fn)
	task.spawn(function()
		task.wait(rng:NextNumber(minW * 0.3, maxW * 0.6))
		while running do
			pcall(fn)
			task.wait(rng:NextNumber(minW, maxW))
		end
	end)
end

local function start()
	if running then return end
	running = true
	folder = Instance.new("Folder"); folder.Name = "CataAmbience"; folder.Parent = SoundService
	-- MapClient met "Hallway" a l'entree (et restaure en sortie) : on passe apres lui
	task.delay(1.5, function() if running then SoundService.AmbientReverb = Enum.ReverbType.StoneCorridor end end)
	-- fond : grondement sourd (la ville au-dessus)
	bed = Instance.new("Sound"); bed.SoundId = "rbxassetid://" .. ID.drone; bed.Looped = true
	bed.Volume = 0.16; bed.PlaybackSpeed = 0.7; bed.Parent = folder; bed:Play()
	-- gouttes d'eau
	loop(1.2, 5.5, function()
		local p = galleryPoint(4, 40)
		if p then play3D(pick(ID.drips), p, rng:NextNumber(0.35, 0.8), rng:NextNumber(0.8, 1.2), 60) end
	end)
	-- poussiere / cailloux qui tombent
	loop(22, 55, function()
		local p = galleryPoint(10, 40)
		if p then play3D(pick(ID.dust), p, rng:NextNumber(0.3, 0.6), rng:NextNumber(0.7, 1.0), 70) end
	end)
	-- metro / RER qui passe au-dessus
	loop(70, 160, function()
		play2D(pick(ID.rumble), rng:NextNumber(0.35, 0.6), rng:NextNumber(0.45, 0.65))
	end)
	-- pas fantomes derriere le joueur
	loop(80, 200, function()
		local r = root(); local cam = workspace.CurrentCamera
		if not (r and cam) then return end
		local back = -Vector3.new(cam.CFrame.LookVector.X, 0, cam.CFrame.LookVector.Z).Unit
		local n = rng:NextInteger(4, 7)
		local dist = rng:NextNumber(14, 20)
		for i = 1, n do
			local rr = root(); if not rr or not running then break end
			dist -= rng:NextNumber(0.6, 1.2)
			play3D(ID.steps[(i % 2) + 1], rr.Position + back * dist + Vector3.new(0, -2.5, 0), 0.55, rng:NextNumber(0.85, 1.0), 40)
			task.wait(rng:NextNumber(0.42, 0.55))
		end
	end)
	-- chuchotements, tres rares et lointains
	loop(240, 480, function()
		local p = galleryPoint(20, 45)
		if p then play3D(pick(ID.whisper), p, 0.25, rng:NextNumber(0.8, 0.95), 50) end
	end)
	-- clapotis quand on marche dans l'eau
	task.spawn(function()
		local last = 0
		while running do
			task.wait(0.1)
			local m = mapModel(); local r = root()
			local w = m and m:FindFirstChild("Water", true)
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if w and r and hum then
				local lp = w.CFrame:PointToObjectSpace(r.Position)
				local inside = math.abs(lp.X) < w.Size.X / 2 and math.abs(lp.Z) < w.Size.Z / 2
				local speed = Vector3.new(r.AssemblyLinearVelocity.X, 0, r.AssemblyLinearVelocity.Z).Magnitude
				local gap = speed > 16 and 0.32 or 0.48
				if inside and speed > 2 and os.clock() - last > gap then
					last = os.clock()
					play3D(pick(ID.splash), Vector3.new(r.Position.X, w.Position.Y, r.Position.Z), rng:NextNumber(0.45, 0.7), rng:NextNumber(0.9, 1.15), 40)
				end
			end
		end
	end)
end

local function stop()
	if not running then return end
	running = false
	if folder then folder:Destroy(); folder = nil end
end

local function refresh()
	if player:GetAttribute("InMap") ~= nil and player:GetAttribute("PendingMap") == MAP_ID and not player:GetAttribute("Intro") then -- pas pendant l'intro (chambre)
		start()
	else
		stop()
	end
end
player:GetAttributeChangedSignal("InMap"):Connect(refresh)
player:GetAttributeChangedSignal("PendingMap"):Connect(refresh)
player:GetAttributeChangedSignal("Intro"):Connect(refresh)
refresh()
