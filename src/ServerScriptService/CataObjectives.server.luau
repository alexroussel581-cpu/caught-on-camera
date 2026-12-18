-- Objectif des Catacombes : retrouver les 5 cassettes VHS perdues par le groupe de 1998.
-- La 5e porte la cle de la grille cadenassee du puits de sortie.
-- Attributs de la map : Tapes (nombre trouve), TapesTotal, GrateOpen.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local PROPS = game.ServerStorage.Assets:WaitForChild("Props")
local TOTAL = 5
local SND = { pickup = 107601815810038, locked = 9113757098, gate = 9118901593, gust = 105585374282271, whisper = 128699976960071 }

local pickers = {} -- objet -> action (sert aussi aux tests dans Studio)
local ev = RS:FindFirstChild("CataTapes") or Instance.new("RemoteEvent")
ev.Name = "CataTapes"; ev.Parent = RS

local function playersOf(map)
	local pid = map.Name:sub(5)
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if tostring(p:GetAttribute("InMap")) == pid then t[#t + 1] = p end
	end
	return t
end
local function tell(map, ...)
	for _, p in ipairs(playersOf(map)) do ev:FireClient(p, ...) end
end
local function sound(parent, id, vol, maxd)
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = vol or 0.8
	s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 6; s.RollOffMaxDistance = maxd or 60
	s.Parent = parent; s:Play(); Debris:AddItem(s, 10)
end

-- sol sous un point (galeries + murs invisibles)
local function floorAt(map, pos)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { map.Galleries, map.Colliders }
	local r = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -10, 0), rp)
	return r and r.Position.Y or pos.Y
end

---------------------------------------------------------------- cassettes
local function placeTapes(map)
	local tpl = PROPS:FindFirstChild("VHSTape")
	if not tpl then warn("[CataObjectives] modele VHSTape manquant"); return end
	local spawns = {}
	if map:FindFirstChild("Spawns") then for _, s in ipairs(map.Spawns:GetChildren()) do spawns[#spawns + 1] = s.Position end end
	local wl = map:FindFirstChild("WellLadder", true)
	-- culs-de-sac et salles, loin de l'entree et du puits
	local cand = {}
	for _, g in ipairs(map.Galleries:GetChildren()) do
		if g.Name == "C_End_p0" or g.Name == "C_Room_p0" then
			local p = g.Position
			local ok = true
			for _, s in ipairs(spawns) do if (Vector3.new(s.X, p.Y, s.Z) - p).Magnitude < 40 then ok = false end end
			if wl and (Vector3.new(wl.Position.X, p.Y, wl.Position.Z) - p).Magnitude < 14 then ok = false end
			local asp = map:FindFirstChild("Aspairt", true)
			if asp and asp:IsA("Model") and (asp:GetPivot().Position - p).Magnitude < 8 then ok = false end -- la tombe d'Aspairt reste a part
			-- pas derriere les planches d'une cachette
			local hides = map:FindFirstChild("Hides")
			if hides then for _, h in ipairs(hides:GetChildren()) do if h:FindFirstChild("Front") and (h.Front.Position - p).Magnitude < 7 then ok = false end end end
			if ok then cand[#cand + 1] = g end
		end
	end
	local rng = Random.new(tonumber(map.Name:match("%d+")) or os.time())
	-- tirage bien reparti : chaque cassette le plus loin possible des precedentes (avec un peu de hasard)
	local chosen = {}
	local seeds = table.clone(spawns)
	for i = 1, math.min(TOTAL, #cand) do
		local best, bs = nil, -1
		for _, g in ipairs(cand) do
			if not table.find(chosen, g) then
				local dmin = math.huge
				for _, s in ipairs(seeds) do dmin = math.min(dmin, (s - g.Position).Magnitude) end
				local score = dmin * rng:NextNumber(0.7, 1.0)
				if score > bs then best, bs = g, score end
			end
		end
		chosen[#chosen + 1] = best; seeds[#seeds + 1] = best.Position
	end
	local folder = Instance.new("Folder"); folder.Name = "Tapes"; folder.Parent = map
	for i, g in ipairs(chosen) do
		local t = tpl:Clone()
		t.Name = "Tape" .. i
		local c = g.Position + Vector3.new(rng:NextNumber(-1.4, 1.4), 0, rng:NextNumber(-1.4, 1.4))
		local y = floorAt(map, c)
		t.Anchored = true; t.CanCollide = false; t.CanTouch = false; t.CanQuery = true
		t.CFrame = CFrame.new(c.X, y + t.Size.Y / 2 + 0.02, c.Z) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0) * CFrame.Angles(rng:NextNumber(-0.06, 0.06), 0, rng:NextNumber(-0.06, 0.06))
		local pr = Instance.new("ProximityPrompt")
		pr.ActionText = "Pick up"; pr.ObjectText = "VHS tape"; pr.HoldDuration = 0.6
		pr.MaxActivationDistance = 7; pr.RequiresLineOfSight = false; pr:SetAttribute("Kind", "Tape")
		pr.Parent = t
		local function pick(plr)
			if not t.Parent or plr:GetAttribute("Dead") or tostring(plr:GetAttribute("InMap")) ~= map.Name:sub(5) then return end
			sound(t.Parent, SND.pickup, 0.9, 40)
			local n = (map:GetAttribute("Tapes") or 0) + 1
			map:SetAttribute("Tapes", n)
			t:Destroy()
			-- l'ordre des enregistrements suit l'ordre de decouverte : l'histoire se lit toujours dans l'ordre
			tell(map, "Found", n, TOTAL, plr.DisplayName)
		end
		pr.Triggered:Connect(pick)
		t:SetAttribute("Pickable", true); pickers[t] = pick
		t.Parent = folder
	end
	map:SetAttribute("TapesTotal", #chosen)
end

---------------------------------------------------------------- grille du puits
local function placeGrate(map)
	local tpl = PROPS:FindFirstChild("WellGrate")
	local wl = map:FindFirstChild("WellLadder", true)
	if not (tpl and wl) then warn("[CataObjectives] grille ou puits manquant"); return end
	local cell = wl.CFrame * CFrame.new(2.15, -19.5, 0)          -- centre du puits, au sol
	local g = tpl:Clone(); g.Name = "WellGrate"
	g.Anchored = true; g.CanCollide = false; g.CanTouch = false; g.CanQuery = false
	local closed = CFrame.new(cell.Position + Vector3.new(0, 8.65, 0)) * (cell - cell.Position)
	g.CFrame = closed
	g.Parent = wl.Parent
	-- bloque l'echelle tant que c'est ferme
	local block = Instance.new("Part"); block.Name = "GrateBlock"; block.Anchored = true; block.Transparency = 1; block.CastShadow = false
	block.CanQuery = false; block.CanTouch = false; block.Size = Vector3.new(6, 0.6, 6); block.CFrame = closed; block.Parent = wl.Parent
	-- cadenas : la ou on l'atteint depuis l'echelle
	local lock = Instance.new("Part"); lock.Name = "GrateLock"; lock.Anchored = true; lock.Transparency = 1; lock.CanCollide = false
	lock.CanQuery = false; lock.CanTouch = false; lock.Size = Vector3.new(1, 1, 1)
	lock.CFrame = closed * CFrame.new(-2.2, -1.2, 0); lock.Parent = wl.Parent
	local pr = Instance.new("ProximityPrompt"); pr.ActionText = "Unlock"; pr.ObjectText = "Padlocked grate"
	pr.HoldDuration = 1.2; pr.MaxActivationDistance = 10; pr.RequiresLineOfSight = false; pr:SetAttribute("Kind", "Grate"); pr.Parent = lock
	local function unlock(plr)
		if map:GetAttribute("GrateOpen") or plr:GetAttribute("Dead") then return end
		if (map:GetAttribute("Tapes") or 0) < (map:GetAttribute("TapesTotal") or TOTAL) then
			sound(lock, SND.locked, 0.8, 30)
			ev:FireClient(plr, "Locked", map:GetAttribute("Tapes") or 0, map:GetAttribute("TapesTotal") or TOTAL)
			return
		end
		map:SetAttribute("GrateOpen", true)
		pr.Enabled = false
		sound(lock, SND.locked, 0.9, 40)
		task.wait(0.6)
		sound(lock, SND.gate, 1, 70)
		-- la grille bascule vers le bas sur sa charniere (cote oppose a l'echelle)
		local hinge = closed * CFrame.new(2.6, 0, 0)
		local open = hinge * CFrame.Angles(0, 0, math.rad(100)) * hinge:Inverse() * closed
		local cv = Instance.new("CFrameValue"); cv.Value = closed
		cv.Changed:Connect(function(v) g.CFrame = v end)
		local tw = TweenService:Create(cv, TweenInfo.new(0.9, Enum.EasingStyle.Bounce, Enum.EasingDirection.Out), { Value = open })
		tw:Play(); tw.Completed:Once(function() cv:Destroy() end)
		block:Destroy()
		tell(map, "Unlocked", plr.DisplayName)
	end
	pr.Triggered:Connect(unlock)
	pickers[lock] = unlock
end

---------------------------------------------------------------- tombe de Philibert Aspairt
-- lire la stele : l'inscription s'affiche ; la premiere fois, un courant d'air souffle les bougies
-- et le bruit attire le Sans-Visage (attributs NoisePos / NoiseT lus par FacelessAI)
local function setupAspairt(map)
	local asp = map:FindFirstChild("Aspairt", true)
	local st = asp and asp:FindFirstChild("P_AspairtStele")
	local pr = st and st:FindFirstChildOfClass("ProximityPrompt")
	if not pr then return end
	local readers, blown = {}, false
	local function read(plr)
		if plr:GetAttribute("Dead") or tostring(plr:GetAttribute("InMap")) ~= map.Name:sub(5) then return end
		ev:FireClient(plr, "Aspairt", readers[plr] and true or false)
		readers[plr] = true
		if blown then return end
		blown = true
		task.delay(7, function()
			if not st.Parent then return end
			sound(st, SND.whisper, 0.5, 25)
			task.wait(1.5)
			sound(st, SND.gust, 0.9, 45)
			local glow = asp:FindFirstChild("CandleGlow", true)
			if glow then
				for i = 1, 6 do glow.Brightness = (i % 2 == 0) and 0.9 or 0.25; task.wait(0.07) end
				glow.Enabled = false
			end
			map:SetAttribute("NoisePos", st.Position)
			map:SetAttribute("NoiseT", os.clock())
		end)
	end
	pr.Triggered:Connect(read)
	pickers[st] = read
end

local function setup(map)
	if map:GetAttribute("ObjectivesReady") then return end
	map:SetAttribute("ObjectivesReady", true)
	map:SetAttribute("Tapes", 0); map:SetAttribute("TapesTotal", TOTAL); map:SetAttribute("GrateOpen", false)
	placeTapes(map)
	placeGrate(map)
	setupAspairt(map)
end

local function isCatacomb(m) return m:IsA("Model") and m.Name:sub(1, 4) == "Map_" and m:FindFirstChild("Galleries") and m:FindFirstChild("Well") end
workspace.DescendantAdded:Connect(function(d)
	if d:IsA("Model") and d.Name:sub(1, 4) == "Map_" then task.defer(function() if isCatacomb(d) then setup(d) end end) end
end)
for _, d in ipairs(workspace:GetDescendants()) do if isCatacomb(d) then setup(d) end end

-- tests dans Studio : ServerStorage.CataTest:Fire(objet, joueur) declenche l'action comme le ferait l'invite
if game:GetService("RunService"):IsStudio() then
	local b = game.ServerStorage:FindFirstChild("CataTest") or Instance.new("BindableEvent")
	b.Name = "CataTest"; b.Parent = game.ServerStorage
	b.Event:Connect(function(obj, plr) local f = pickers[obj]; if f then f(plr) end end)
end
