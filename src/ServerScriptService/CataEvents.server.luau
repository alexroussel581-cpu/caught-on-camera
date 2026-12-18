-- Petits evenements qui suivent l'histoire des Catacombes :
--  * la chatiere s'effondre derriere le groupe (on ne peut plus repartir par la)
--  * le plafond lache des cailloux et de la poussiere, parfois un bloc
--  * des repliques sourdes de l'eboulement
--  * des pas derriere un joueur isole (apres la 2e cassette)
--  * la grille du puits qui claque au loin (une fois la cle trouvee)
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local fx = RS:FindFirstChild("CataFX") or Instance.new("RemoteEvent")
fx.Name = "CataFX"; fx.Parent = RS

local SND = {
	collapse = 9118586292, scrape = 9125880099, crack = 9113542694,
	pebbles = 9118770617, wiggle = 9118694095, steps = 128834525586744, grate = 9116603727,
}

local function playersIn(map)
	local pid = map.Name:sub(5)
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if tostring(p:GetAttribute("InMap")) == pid and not p:GetAttribute("Dead") then
			local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
			if hrp then out[#out + 1] = { p = p, hrp = hrp } end
		end
	end
	return out
end
local function sound(at, id, vol, pitch, maxd)
	local part = at
	if typeof(at) == "Vector3" then
		part = Instance.new("Part"); part.Anchored = true; part.CanCollide = false; part.CanQuery = false; part.CanTouch = false
		part.Transparency = 1; part.Size = Vector3.one; part.Position = at; part.Parent = workspace
		Debris:AddItem(part, 20)
	end
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = vol; s.PlaybackSpeed = pitch or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 6; s.RollOffMaxDistance = maxd or 80
	s.Parent = part; s:Play(); Debris:AddItem(s, 20)
	return s
end
local function shake(map, pos, strength, range)
	for _, v in ipairs(playersIn(map)) do
		local d = (v.hrp.Position - pos).Magnitude
		if d < range then fx:FireClient(v.p, "Shake", strength * (1 - d / range), 1.2 + strength) end
	end
end
local function rockPart(parent, pos, size)
	local r = Instance.new("Part"); r.Name = "FallRock"
	r.Shape = Enum.PartType.Block; r.Size = size
	r.Material = Enum.Material.Limestone; r.Color = Color3.fromRGB(150 + math.random(-15, 10), 140 + math.random(-15, 10), 118 + math.random(-15, 10))
	r.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
	r.CanQuery = false; r.CanTouch = false; r.CollisionGroup = "Ragdoll"
	r.Parent = parent
	return r
end
local function dust(parent, cf, size, rate, dur, color)
	local a = Instance.new("Part"); a.Anchored = true; a.CanCollide = false; a.CanQuery = false; a.CanTouch = false; a.Transparency = 1
	a.Size = size; a.CFrame = cf; a.Parent = parent
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(color or Color3.fromRGB(178, 168, 148))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 4.5) })
	e.Lifetime = NumberRange.new(3, 6); e.Speed = NumberRange.new(0.4, 1.6); e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -0.6, 0); e.Drag = 1.5; e.RotSpeed = NumberRange.new(-20, 20); e.Rotation = NumberRange.new(0, 360)
	e.LightInfluence = 1; e.Rate = rate; e.Parent = a
	task.delay(dur, function() e.Enabled = false end)
	Debris:AddItem(a, dur + 8)
	return a
end

---------------------------------------------------------------- la chatiere s'effondre
local function collapse(map)
	local crawl = map:FindFirstChild("CrawlZone", true); if not crawl then return end
	local cf = crawl.CFrame
	local fold = Instance.new("Folder"); fold.Name = "Collapse"; fold.Parent = map
	-- grondement qui monte, puis ca lache
	sound(cf.Position, SND.scrape, 1.4, 0.7, 120)
	shake(map, cf.Position, 0.35, 70)
	task.wait(1.3)
	sound(cf.Position, SND.collapse, 2, 0.85, 160)
	sound(cf.Position, SND.crack, 1.3, 0.6, 120)
	shake(map, cf.Position, 1, 90)
	-- mur invisible : on ne repasse plus
	local col = Instance.new("Part"); col.Name = "Col"; col.Anchored = true; col.Transparency = 1; col.CanQuery = false; col.CanTouch = false
	col.Size = Vector3.new(crawl.Size.X + 1, crawl.Size.Y, 2.4); col.CFrame = cf * CFrame.new(0, 0, -crawl.Size.Z / 2 + 1.2)
	col.Parent = map:FindFirstChild("Colliders") or fold
	-- tas de gravats (memes modeles que les eboulements du tunnel)
	local tpl = map:FindFirstChild("Tunnel") and map.Tunnel:FindFirstChild("P_Rubble")
	for k = 1, 5 do
		if tpl then
			local r = tpl:Clone(); r.Name = "CollapseRubble"
			r.Size = r.Size * (0.5 + 0.12 * k) * Vector3.new(1, 1.6, 1)
			local x = (k - 3) * 1.05
			r.CFrame = cf * CFrame.new(x, -crawl.Size.Y / 2 + r.Size.Y * 0.32, -crawl.Size.Z / 2 + 0.6 + (k % 2) * 1.2) * CFrame.Angles(0, k * 1.9, 0)
			r.Anchored = true; r.CanCollide = false; r.CanTouch = false; r.Transparency = 1
			r.Parent = fold
			task.delay(0.15 * k, function() r.Transparency = 0 end)
		end
	end
	-- haut du trou bouche aussi : blocs coinces contre la voute
	if tpl then
		for k = 1, 3 do
			local r = tpl:Clone(); r.Name = "CollapseRubble"
			r.Size = r.Size * 0.75 * Vector3.new(1, 1.3, 1)
			r.CFrame = cf * CFrame.new((k - 2) * 1.4, 1.2 + (k % 2) * 0.6, -crawl.Size.Z / 2 + 1.4) * CFrame.Angles(0.5 * k, k * 2.3, 0.3)
			r.Anchored = true; r.CanCollide = false; r.CanTouch = false; r.Transparency = 1
			r.Parent = fold
			task.delay(0.9 + 0.2 * k, function() r.Transparency = 0 end)
		end
	end
	-- blocs qui tombent du plafond
	for i = 1, 26 do
		local s = math.random(35, 120) / 100
		local p = cf * CFrame.new(math.random(-20, 20) / 10, crawl.Size.Y / 2 - 0.6, -crawl.Size.Z / 2 + math.random(-8, 25) / 10)
		local r = rockPart(fold, p.Position, Vector3.new(s, s * math.random(5, 9) / 10, s * math.random(6, 12) / 10))
		if i % 4 == 0 then task.wait(0.05) end
		task.delay(14, function() if r.Parent then r.Anchored = true end end)
	end
	dust(fold, cf * CFrame.new(0, 0, -crawl.Size.Z / 2), Vector3.new(4, 6, 2), 40, 3.5)
	dust(fold, cf * CFrame.new(0, 0, -crawl.Size.Z / 2 - 5), Vector3.new(4, 6, 4), 18, 5)
	task.wait(2.5)
	sound(cf.Position, SND.wiggle, 1, 0.9, 60)
	map:SetAttribute("Collapsed", true)
end

---------------------------------------------------------------- le plafond lache
local function pebbles(map, v, big)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { map.Colliders }
	local look = v.hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
	local at = v.hrp.Position + (look.Magnitude > 0.1 and look.Unit or Vector3.zero) * (big and 3.2 or 1.4)
	local up = workspace:Raycast(at, Vector3.new(0, 12, 0), rp)
	local top = up and up.Position.Y - 0.4 or at.Y + 6
	local fold = Instance.new("Folder"); fold.Name = "Pebbles"; fold.Parent = map
	Debris:AddItem(fold, 30)
	sound(Vector3.new(at.X, top, at.Z), SND.pebbles, big and 1.2 or 0.8, math.random(85, 110) / 100, 45)
	for i = 1, big and 14 or 7 do
		local s = math.random(8, 22) / 100
		local r = rockPart(fold, Vector3.new(at.X + math.random(-8, 8) / 10, top, at.Z + math.random(-8, 8) / 10), Vector3.new(s, s, s))
		task.wait(math.random() * 0.12)
	end
	if big then
		task.wait(0.4)
		local r = rockPart(fold, Vector3.new(at.X, top - 0.3, at.Z), Vector3.new(1.3, 0.9, 1.1))
		task.delay(0.5, function() sound(Vector3.new(at.X, 1, at.Z), SND.crack, 1.4, 0.55, 70) end)
		shake(map, at, 0.45, 14)
	end
	dust(fold, CFrame.new(at.X, top - 0.5, at.Z), Vector3.new(1.5, 0.5, 1.5), big and 14 or 6, 1.5)
end

---------------------------------------------------------------- deroulement
local function run(map)
	if not map:FindFirstChild("CrawlZone", true) then return end
	-- l'eboulement : declenche par CataStory quand tout le groupe a passe la chatiere
	map:GetAttributeChangedSignal("CollapseNow"):Connect(function()
		if map:GetAttribute("CollapseNow") and not map:GetAttribute("Collapsed") then task.spawn(collapse, map) end
	end)
	local nextFall = os.clock() + math.random(70, 110)
	local nextRumble = os.clock() + math.random(120, 200)
	local nextGrate = 0
	local stepsDone = false
	while map.Parent do
		task.wait(1)
		local stage = map:GetAttribute("Stage")
		local ps = playersIn(map)
		if #ps > 0 and map:GetAttribute("Collapsed") and stage ~= "exit" then
			if os.clock() > nextFall then
				nextFall = os.clock() + math.random(60, 140)
				task.spawn(pebbles, map, ps[math.random(1, #ps)], math.random() < 0.3)
			end
			if os.clock() > nextRumble then
				-- replique au loin : on ne sait pas d'ou ca vient
				nextRumble = os.clock() + math.random(150, 260)
				local v = ps[math.random(1, #ps)]
				local dir = CFrame.Angles(0, math.random() * 6.28, 0).LookVector
				sound(v.hrp.Position + dir * 30, SND.collapse, 0.5, 0.55, 140)
				for _, w in ipairs(ps) do fx:FireClient(w.p, "Shake", 0.18, 2.5) end
			end
			-- des pas derriere quelqu'un qui est seul (une seule fois, apres la 2e cassette)
			if not stepsDone and (map:GetAttribute("Tapes") or 0) >= 2 then
				for _, v in ipairs(ps) do
					local alone = true
					for _, w in ipairs(ps) do if w ~= v and (w.hrp.Position - v.hrp.Position).Magnitude < 30 then alone = false end end
					if alone then
						stepsDone = true
						local back = v.hrp.Position - v.hrp.CFrame.LookVector * 10
						local s = sound(back, SND.steps, 0.9, 0.8, 30); s.Looped = true
						task.delay(2.6, function() s:Stop() end)
						break
					end
				end
			end
		end
		-- la grille du puits claque dans le courant d'air
		if stage == "key" and os.clock() > nextGrate then
			nextGrate = os.clock() + math.random(25, 45)
			local wl = map:FindFirstChild("WellLadder", true)
			if wl then sound(wl.Position + Vector3.new(0, 4, 0), SND.grate, 0.45, math.random(80, 100) / 100, 150) end
		end
	end
end

local seen = {}
local function watch(m)
	if seen[m] or not (m:IsA("Model") and m.Name:sub(1, 4) == "Map_") then return end
	task.defer(function()
		if m:FindFirstChild("Galleries") and m:FindFirstChild("Well") then seen[m] = true; run(m) end
	end)
end
workspace.DescendantAdded:Connect(watch)
for _, d in ipairs(workspace:GetDescendants()) do watch(d) end
