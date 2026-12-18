-- Le monstre des Catacombes : rode, ecoute, chasse et tue.
-- Mise a mort : il souleve la victime par la tete et la lui arrache avec la colonne vertebrale.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local PFS = game:GetService("PathfindingService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local PhysicsService = game:GetService("PhysicsService")
pcall(function() PhysicsService:RegisterCollisionGroup("Monster") end)
pcall(function() PhysicsService:RegisterCollisionGroup("Ladder") end)
pcall(function() PhysicsService:RegisterCollisionGroup("Ragdoll") end)
PhysicsService:CollisionGroupSetCollidable("Ragdoll", "Ragdoll", false)
PhysicsService:CollisionGroupSetCollidable("Ragdoll", "Monster", false)
PhysicsService:CollisionGroupSetCollidable("Monster", "Ladder", false) -- il ne grimpe pas a l'echelle du puits
local TEMPLATE = game.ServerStorage.Assets.Monsters:WaitForChild("Faceless")
local ev = RS:FindFirstChild("FacelessEvent") or Instance.new("RemoteEvent")
ev.Name = "FacelessEvent"; ev.Parent = RS

local CFG = {
	spawnDelay = 120,     -- au plus tard ; il vient des que la 1re cassette est ramassee
	walk = 6, chase = 15, burst = 21,
	hear = 42,            -- un joueur qui court s'entend de loin
	see = 34,             -- vu en ligne directe
	near = 9,             -- trop pres : il sent
	killRange = 4.2,
	forget = 6,
	secondAt = 6,         -- 6 joueurs ou plus : 2e monstre
	secondTapes = 3,      -- il arrive a la 3e cassette...
	secondDelay = 240,    -- ...ou au plus tard 4 min apres le premier
}
-- difficulte (attribut Difficulty de la map) : vitesse, ouie, vue, traque, oubli, delai d'apparition
local DIFF = {
	easy      = { speed = 0.8,  hear = 0.65, see = 0.8, stalk = 0.6, forget = 0.7, spawn = 1.6 },
	normal    = { speed = 1,    hear = 1,    see = 1,   stalk = 1,   forget = 1,   spawn = 1 },
	hard      = { speed = 1.15, hear = 1.3,  see = 1.2, stalk = 1.5, forget = 1.5, spawn = 0.7 },
	nightmare = { speed = 1.3,  hear = 1.7,  see = 1.4, stalk = 2.5, forget = 2.2, spawn = 0.45 },
}
local function diffOf(map) return DIFF[map:GetAttribute("Difficulty") or "normal"] or DIFF.normal end
local SND = { scream = 113309977574893, growl = { 9114628620, 9114630281, 9114628818 }, crack = { 9113542694, 9113544629 }, wet = 9113821695, breath = 2643071410 }

local function sound(parent, id, vol, pitch, maxd)
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = vol; s.PlaybackSpeed = pitch or 1
	s.RollOffMode = Enum.RollOffMode.InverseTapered; s.RollOffMinDistance = 8; s.RollOffMaxDistance = maxd or 90
	s.Parent = parent; s:Play(); Debris:AddItem(s, 12); return s
end
local function pick(t) return t[math.random(1, #t)] end

-- carte des Catacombes : un modele Map_* qui contient des galeries
local function isCatacomb(m) return m:IsA("Model") and m.Name:sub(1, 4) == "Map_" and m:FindFirstChild("Galleries") and m:FindFirstChild("Colliders") end
local function playersIn(map)
	local pid = map.Name:sub(5)
	local out = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if tostring(p:GetAttribute("InMap")) == pid and not p:GetAttribute("Dead") then
			local c = p.Character; local hrp = c and c:FindFirstChild("HumanoidRootPart"); local hum = c and c:FindFirstChildOfClass("Humanoid")
			if hrp and hum and hum.Health > 0 then out[#out + 1] = { p = p, c = c, hrp = hrp, hum = hum } end
		end
	end
	return out
end
local function cells(map)
	local t = {}
	local wl = map:FindFirstChild("Well") and map.Well:FindFirstChild("WellLadder", true)
	local well = wl and wl.Position
	for _, g in ipairs(map.Galleries:GetChildren()) do
		if g:IsA("BasePart") and g.Name:find("_p0") then
			local p = Vector3.new(g.Position.X, 0.5, g.Position.Z)
			-- pas dans le puits (echelle) 
			if not well or (Vector3.new(well.X, 0.5, well.Z) - p).Magnitude > 16 then t[#t + 1] = p end
		end
	end
	return t
end

----------------------------------------------------------------
-- mise a mort
----------------------------------------------------------------
local function jointParts(j)
	if j:IsA("JointInstance") then return j.Part0, j.Part1 end
	if j:IsA("WeldConstraint") or j:IsA("NoCollisionConstraint") then return j.Part0, j.Part1 end
	if j:IsA("Constraint") then
		local a0, a1 = j.Attachment0, j.Attachment1
		return a0 and a0.Parent, a1 and a1.Parent
	end
end

-- coupe tout ce qui relie la tete au corps (Motor6D des anciens avatars, AnimationConstraint + rotules des nouveaux)
local function severHead(char, head)
	for _, j in ipairs(char:GetDescendants()) do
		if (j:IsA("JointInstance") or j:IsA("Constraint") or j:IsA("WeldConstraint")) and not j:FindFirstAncestorOfClass("Accessory") then
			local p0, p1 = jointParts(j)
			if (p0 == head and p1 and p1 ~= head and not p1:FindFirstAncestorOfClass("Accessory"))
				or (p1 == head and p0 and p0 ~= head and not p0:FindFirstAncestorOfClass("Accessory")) then
				j:Destroy()
			end
		end
	end
end

local function ragdoll(char, head)
	for _, j in ipairs(char:GetDescendants()) do
		if j:IsA("Motor6D") and j.Part0 and j.Part1 and j.Part0 ~= head and j.Part1 ~= head then
			local a0 = Instance.new("Attachment"); a0.CFrame = j.C0; a0.Parent = j.Part0
			local a1 = Instance.new("Attachment"); a1.CFrame = j.C1; a1.Parent = j.Part1
			local b = Instance.new("BallSocketConstraint"); b.Attachment0 = a0; b.Attachment1 = a1; b.LimitsEnabled = true; b.UpperAngle = 60; b.TwistLimitsEnabled = true; b.Parent = j.Part0
			j.Enabled = false
		elseif j:IsA("AnimationConstraint") then
			local bs = j.Parent and j.Parent:FindFirstChild(j.Name .. "BallSocket")
			if bs and bs:IsA("BallSocketConstraint") then
				bs.Enabled = true
			elseif j.Attachment0 and j.Attachment1 then
				local b = Instance.new("BallSocketConstraint"); b.Attachment0 = j.Attachment0; b.Attachment1 = j.Attachment1
				b.LimitsEnabled = true; b.UpperAngle = 60; b.Parent = j.Parent
			end
			j.Enabled = false
		end
	end
	-- les membres ne se cognent pas entre eux (sinon le corps explose), seulement contre le decor
	for _, p in ipairs(char:GetDescendants()) do
		if p:IsA("BasePart") and p ~= head and not p:FindFirstAncestorOfClass("Accessory") and p.Name ~= "Vertebra" and p.Name ~= "Flesh" then
			p.CollisionGroup = "Ragdoll"
			p.CanCollide = p.Name ~= "HumanoidRootPart"
		end
	end
end

local spineSimple
-- colonne modelisee dans Blender (ServerStorage.Assets.Monsters.Spine) ; sinon version simple en blocs
local function spine(head)
	local tpl = game.ServerStorage.Assets.Monsters:FindFirstChild("Spine")
	if tpl then
		local sp = tpl:Clone()
		sp.Name = "Vertebra"; sp.Anchored = false; sp.CanCollide = false; sp.CanQuery = false; sp.CanTouch = false; sp.Massless = true
		-- taille adaptee a la tete de la victime (modele fait pour une tete de 1.2 de large)
		local k = math.clamp(head.Size.X / 1.2, 0.7, 1.6)
		local top = tpl:GetAttribute("TopOffset") or 0.25
		sp.Size = tpl.Size * k
		sp.CFrame = head.CFrame * CFrame.new(0, -head.Size.Y / 2 - sp.Size.Y / 2 + top * k, 0.05)
		local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = sp; w.Parent = sp
		sp.Parent = head.Parent
		return { sp }
	end
	return spineSimple(head)
end

function spineSimple(head)
	-- colonne vertebrale arrachee avec la tete : vertebres osseuses + chair
	local parts = {}
	local prev = head
	local y = -head.Size.Y / 2
	for i = 1, 9 do
		local v = Instance.new("Part"); v.Name = "Vertebra"; v.Shape = Enum.PartType.Cylinder
		v.Size = Vector3.new(0.22, 0.34 - i * 0.012, 0.34 - i * 0.012); v.Material = Enum.Material.SmoothPlastic
		v.Color = Color3.fromRGB(214, 200, 176); v.CanCollide = false; v.Massless = true
		v.CFrame = head.CFrame * CFrame.new(0, y - 0.13 - (i - 1) * 0.27, 0.05 + math.sin(i * 0.6) * 0.04) * CFrame.Angles(0, 0, math.pi / 2)
		local w = Instance.new("WeldConstraint"); w.Part0 = head; w.Part1 = v; w.Parent = v
		v.Parent = head.Parent
		local f = Instance.new("Part"); f.Name = "Flesh"; f.Shape = Enum.PartType.Ball; f.Size = Vector3.new(0.3, 0.3, 0.3) * (1 - i * 0.05)
		f.Material = Enum.Material.Glass; f.Color = Color3.fromRGB(95, 8, 8); f.Transparency = 0.1; f.CanCollide = false; f.Massless = true
		f.CFrame = v.CFrame * CFrame.new(0, 0, 0.05)
		local w2 = Instance.new("WeldConstraint"); w2.Part0 = head; w2.Part1 = f; w2.Parent = f
		f.Parent = head.Parent
		parts[#parts + 1] = v; parts[#parts + 1] = f
	end
	return parts
end

local function blood(part, attachCF, dur, rate)
	local a = Instance.new("Attachment"); a.CFrame = attachCF or CFrame.new(); a.Parent = part
	local pe = Instance.new("ParticleEmitter"); pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(Color3.fromRGB(120, 0, 0), Color3.fromRGB(50, 0, 0)); pe.LightInfluence = 1
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18), NumberSequenceKeypoint.new(1, 0.05) })
	pe.Lifetime = NumberRange.new(0.5, 1.1); pe.Speed = NumberRange.new(4, 9); pe.SpreadAngle = Vector2.new(35, 35)
	pe.Acceleration = Vector3.new(0, -35, 0); pe.Rate = rate or 160; pe.Drag = 1; pe.Parent = a
	task.delay(dur or 1.5, function() pe.Enabled = false end)
	Debris:AddItem(a, (dur or 1.5) + 2)
end

local function bloodPool(pos, map)
	local p = Instance.new("Part"); p.Name = "BloodPool"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.Shape = Enum.PartType.Cylinder
	p.Material = Enum.Material.Glass; p.Color = Color3.fromRGB(60, 3, 3); p.Transparency = 0.05; p.Reflectance = 0.15
	p.Size = Vector3.new(0.04, 0.4, 0.4); p.CFrame = CFrame.new(pos.X, 0.03, pos.Z) * CFrame.Angles(0, 0, math.pi / 2); p.Parent = map
	TweenService:Create(p, TweenInfo.new(6, Enum.EasingStyle.Quad), { Size = Vector3.new(0.04, 4.2, 4.2) }):Play()
end

-- pose du bras droit : on tourne l'attache de l'epaule (replique a tous les clients)
local function armPose(m, x, z, t)
	local sh = m:FindFirstChild("RightShoulder", true)
	if not sh or not sh.Attachment1 then return end
	local a1 = sh.Attachment1
	if not a1:GetAttribute("BaseCF") then a1:SetAttribute("BaseCF", a1.CFrame) end
	local base = a1:GetAttribute("BaseCF")
	local goal = base * (CFrame.Angles(math.rad(x), 0, 0) * CFrame.Angles(0, 0, math.rad(z))):Inverse()
	if t and t > 0 then
		local tw = TweenService:Create(a1, TweenInfo.new(t, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = goal })
		tw:Play()
		return tw
	else
		a1.CFrame = goal
	end
end

-- ralenti pour les tests (attribut workspace FacelessSlowMo)
local function W(t) return task.wait(t * (workspace:GetAttribute("FacelessSlowMo") or 1)) end
-- hauteur du plafond au-dessus d'un point (galerie, tunnel, chatiere...)
local function ceilingY(map, pos, ignore)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
	rp.FilterDescendantsInstances = ignore; rp.RespectCanCollide = true
	local r = workspace:Raycast(Vector3.new(pos.X, 2, pos.Z), Vector3.new(0, 30, 0), rp)
	return r and r.Position.Y or 9
end
-- point le plus haut de la tete, chapeaux compris
local function headTop(char, head)
	local top = head.Position.Y + head.Size.Y / 2
	for _, a in ipairs(char:GetChildren()) do
		if a:IsA("Accessory") then
			local h = a:FindFirstChild("Handle")
			if h and (h.Position - head.Position).Magnitude < 3 then top = math.max(top, h.Position.Y + h.Size.Y / 2) end
		end
	end
	return top
end

local function kill(mon, victim, map)
	if victim.c:GetAttribute("Grabbed") then return end -- deja attrape par l'autre monstre
	victim.c:SetAttribute("Grabbed", true)
	-- il l'arrache de sa cachette
	pcall(function() game.ServerStorage.HideRelease:Invoke(victim.c) end)
	mon.state = "kill"
	local m, mh, mhrp = mon.model, mon.hum, mon.hrp
	local char, hum, hrp = victim.c, victim.hum, victim.hrp
	local head = char:FindFirstChild("Head")
	local real = typeof(victim.p) == "Instance" and victim.p:IsA("Player")
	if real then victim.p:SetAttribute("Dead", true) end
	hum.BreakJointsOnDeath = false; hum.RequiresNeck = false
	pcall(function() hrp:SetNetworkOwner(nil) end)
	mh.WalkSpeed = 0; mh:MoveTo(mhrp.Position)
	local animator = mh:FindFirstChildOfClass("Animator")
	if animator then for _, t in ipairs(animator:GetPlayingAnimationTracks()) do t:Stop(0.1) end end
	-- le monstre se tourne vers sa proie
	local look = Vector3.new(hrp.Position.X, mhrp.Position.Y, hrp.Position.Z)
	mhrp.Anchored = true
	mhrp.CFrame = CFrame.lookAt(mhrp.Position, look)
	hum.WalkSpeed = 0; hum.JumpHeight = 0; hum.AutoRotate = false
	hrp.Anchored = true
	if real then ev:FireClient(victim.p, "Grabbed", m:FindFirstChild("Head")) end
	ev:FireAllClients("Scream", mhrp.Position)
	-- 1. le bras se leve et il souleve la victime par la tete, face a lui, les pieds dans le vide
	-- le bras se tend vers la victime ; on lit ensuite ou est vraiment la main (la taille du monstre peut changer)
	local ignore0 = { m, char }
	local ceil0 = ceilingY(map, mhrp.Position, ignore0)
	local grabTw = armPose(m, 100, -40, 0.25)
	local handPart = m:FindFirstChild("RightHand") or mhrp
	local t0 = os.clock()
	while os.clock() - t0 < 0.3 do
		-- plafond bas : on arrete le bras avant que la main le touche
		if handPart.Position.Y + handPart.Size.Y / 2 > ceil0 - 0.9 then if grabTw then grabTw:Cancel() end break end
		task.wait()
	end
	local handLocal = mhrp.CFrame:PointToObjectSpace(handPart.Position) + Vector3.new(0, 0, -0.25)
	local headOff = head and hrp.CFrame:ToObjectSpace(head.CFrame).Position or Vector3.new(0, 1.5, 0)
	local cf = mhrp.CFrame * CFrame.new(handLocal) * CFrame.Angles(0, math.pi, 0)  -- la victime regarde le monstre
	local liftTo = cf * CFrame.new(-headOff)
	-- si la victime est tres grande, on evite que ses pieds traversent le sol
	local feet = liftTo.Position.Y - (hum.HipHeight + hrp.Size.Y / 2)
	if feet < 0.4 then liftTo = liftTo + Vector3.new(0, 0.4 - feet, 0) end
	-- ... mais la tete ne doit jamais traverser le plafond (le plafond passe avant les pieds)
	local ignore = { m, char }
	local ceil = math.min(ceilingY(map, mhrp.Position, ignore), ceilingY(map, liftTo.Position, ignore))
	if head then
		local extra = headTop(char, head) - head.Position.Y           -- chapeau, cheveux...
		local hy = (liftTo * CFrame.new(headOff)).Position.Y
		local over = hy + extra - (ceil - 0.9)  -- marge pour qu'on voie encore la tete monter a l'arrachage
		if over > 0 then
			-- on descend la victime, sans jamais lui enfoncer les pieds dans le sol
			local feetNow = liftTo.Position.Y - (hum.HipHeight + hrp.Size.Y / 2)
			liftTo = liftTo - Vector3.new(0, math.min(over, math.max(0, feetNow - 0.05)), 0)
		end
	end
	TweenService:Create(hrp, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { CFrame = liftTo }):Play()
	sound(hrp, pick(SND.crack), 0.8, 1.1, 60)
	W(0.5)
	-- 2. il lui hurle au visage ; la victime se debat
	sound(m:FindFirstChild("Head") or mhrp, SND.scream, 1.0, 0.85, 130)
	for i = 1, 14 do
		hrp.CFrame = liftTo * CFrame.new(math.random(-10, 10) / 70, math.random(-10, 10) / 90, 0) * CFrame.Angles(math.random(-10, 10) / 80, 0, math.random(-10, 10) / 50)
		W(0.08)
	end
	hrp.CFrame = liftTo
	-- 3. il tire d'un coup vers le haut : la tete part avec la colonne vertebrale
	if head then
		local ut = char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso")
		severHead(char, head)
		local sp = spine(head)
		-- la tete est soudee a la main : c'est le bras qui l'arrache
		local hand = m:FindFirstChild("RightHand") or mhrp
		head.Anchored = false; head.Massless = true; head.CanCollide = false
		for _, a in ipairs(char:GetChildren()) do
			if a:IsA("Accessory") then
				local h = a:FindFirstChild("Handle")
				local w = h and (h:FindFirstChild("AccessoryWeld") or h:FindFirstChildOfClass("Weld"))
				if h and w and (w.Part1 == head or w.Part0 == head) then h.Massless = true end
			end
		end
		-- tenue par le crane : d'abord soudee (pour l'arracher net), puis elle pend au bout du bras, colonne vers le bas
		local hw = Instance.new("WeldConstraint"); hw.Part0 = hand; hw.Part1 = head; hw.Parent = head
		task.delay(0.35 * (workspace:GetAttribute("FacelessSlowMo") or 1), function()
			if not hw.Parent then return end
			local ah = Instance.new("Attachment"); ah.Name = "GripHand"; ah.Parent = hand; ah.WorldPosition = head.Position + Vector3.new(0, head.Size.Y / 2, 0)
			local at = Instance.new("Attachment"); at.Name = "GripHead"; at.Position = Vector3.new(0, head.Size.Y / 2, 0); at.Parent = head
			local bs = Instance.new("BallSocketConstraint"); bs.Name = "Grip"; bs.Attachment0 = ah; bs.Attachment1 = at; bs.Parent = head
			head.Massless = false
			hw:Destroy()
			hw = bs
		end)
		sound(head, pick(SND.crack), 1.0, 0.8, 80)
		sound(head, SND.wet, 1.0, 0.7, 60)
		local ripTw = armPose(m, 150, -30, 0.28)
		-- on stoppe le bras des que la tete touche presque le plafond
		local watch
		watch = game:GetService("RunService").Heartbeat:Connect(function()
			if not head.Parent or not hw or not hw:IsA("WeldConstraint") or not hw.Parent then watch:Disconnect() return end
			if headTop(char, head) > ceil - 0.45 or hand.Position.Y + hand.Size.Y / 2 > ceil - 0.7 then
				if ripTw then ripTw:Cancel() end
				watch:Disconnect()
			end
		end)
		task.delay(1, function() if watch.Connected then watch:Disconnect() end end)
		if ut then blood(ut, CFrame.new(0, ut.Size.Y / 2, 0), 2.6, 240) end
		blood(head, CFrame.new(0, -head.Size.Y / 2 - 2.4, 0), 1.6, 120)
		if real then ev:FireClient(victim.p, "Ripped") end
		W(0.25)
		-- le corps retombe, desarticule
		ragdoll(char, head)
		hum.PlatformStand = true
		pcall(function() hum:ChangeState(Enum.HumanoidStateType.Physical) end)
		hrp.Anchored = false
		hrp.CanCollide = false
		task.delay(0.8, function() bloodPool(hrp.Position, map) end)
		W(1.4)
		-- il regarde la tete un instant, puis l'emporte bras le long du corps
		armPose(m, 35, -15, 0.6)
		task.delay(10, function()
			if hw and hw.Parent then
				hw:Destroy(); head.Massless = false; head.CanCollide = true
				armPose(m, 0, 0, 0.5)
			end
		end)
	end
	W(0.8)
	sound(m:FindFirstChild("Head") or mhrp, pick(SND.growl), 0.9, 0.6, 70)
	mhrp.Anchored = false
	if animator then
		for _, t in ipairs(mon.tracks or {}) do if t.Looped and t.Name == "Idle" then t:Play() end end
	end
	mon.state = "wander"; mon.target = nil; mon.lastSeen = 0
	-- tout le monde est mort ?
	if #playersIn(map) == 0 then
		W(4) -- on laisse le temps a "SIGNAL LOST"
		for _, p in ipairs(Players:GetPlayers()) do
			if tostring(p:GetAttribute("InMap")) == map.Name:sub(5) then ev:FireClient(p, "AllDead") end
		end
	end
end

----------------------------------------------------------------
-- comportement
----------------------------------------------------------------
local function los(map, a, b)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { map.Colliders }
	return workspace:Raycast(a, b - a, rp) == nil
end

local function moveTo(mon, target, retry)
	local path = PFS:CreatePath({ AgentRadius = 1.4, AgentHeight = 8, AgentCanJump = false, WaypointSpacing = 4 })
	-- le calcul de chemin echoue si le depart est en l'air : on ramene depart et arrivee au ras du sol
	local from = Vector3.new(mon.hrp.Position.X, 1, mon.hrp.Position.Z)
	target = Vector3.new(target.X, 1, target.Z)
	local ok = pcall(function() path:ComputeAsync(from, target) end)
	if ok and path.Status == Enum.PathStatus.Success then
		mon.waypoints = path:GetWaypoints(); mon.wi = 2
	elseif not retry and mon.list then
		-- cible hors du maillage (tunnel, chatiere) : on vise la galerie la plus proche d'elle
		local best, bd = nil, math.huge
		for _, c in ipairs(mon.list) do local d = (c - target).Magnitude; if d < bd then best, bd = c, d end end
		if best then return moveTo(mon, best, true) end
	else
		mon.waypoints = { { Position = target } }; mon.wi = 1
	end
end

local spawnOne
local function run(map)
	-- il se reveille quand on touche aux cassettes (ou au bout d'un moment)
	local limit = workspace:GetAttribute("FacelessSpawnDelay") or CFG.spawnDelay * diffOf(map).spawn   -- attribut de test
	local t0 = os.clock()
	local tc
	while map.Parent and os.clock() - t0 < limit and (map:GetAttribute("Tapes") or 0) < 1 do
		if map:GetAttribute("Collapsed") then tc = tc or os.clock(); if os.clock() - tc > 45 * diffOf(map).spawn then break end end
		task.wait(0.5)
	end
	if not map.Parent then return end
	-- presages : hurlement lointain, grondement, lampes qui faiblissent, puis il arrive
	for _, p in ipairs(Players:GetPlayers()) do
		if tostring(p:GetAttribute("InMap")) == map.Name:sub(5) then ev:FireClient(p, "Omen") end
	end
	task.wait(9)
	if not map.Parent then return end
	local list = cells(map)
	if #list == 0 then return end
	local mons = {}
	-- grosse equipe (6 joueurs ou plus) : un deuxieme Sans-Visage se reveille plus tard
	if #playersIn(map) >= (workspace:GetAttribute("FacelessSecondAt") or CFG.secondAt) then -- attribut de test
		task.spawn(function()
			local t1 = os.clock()
			while map.Parent and os.clock() - t1 < CFG.secondDelay and (map:GetAttribute("Tapes") or 0) < CFG.secondTapes do task.wait(0.5) end
			if not map.Parent or #playersIn(map) == 0 then return end
			for _, p in ipairs(Players:GetPlayers()) do
				if tostring(p:GetAttribute("InMap")) == map.Name:sub(5) then ev:FireClient(p, "Omen") end
			end
			task.wait(9)
			if map.Parent and #playersIn(map) > 0 then spawnOne(map, list, mons) end
		end)
	end
	spawnOne(map, list, mons)
end

spawnOne = function(map, list, mons)
	-- apparait dans la galerie la plus eloignee des joueurs (et de l'autre monstre)
	local ps = playersIn(map)
	-- pas trop loin (la carte est grande : sinon on ne le croise jamais), pas sous le nez non plus
	local best, bd = list[1], math.huge
	for _, c in ipairs(list) do
		local d = math.huge
		for _, v in ipairs(ps) do d = math.min(d, (v.hrp.Position - c).Magnitude) end
		local other = math.huge
		for _, o in ipairs(mons) do if o.hrp.Parent then other = math.min(other, (o.hrp.Position - c).Magnitude) end end
		local score = math.abs(d - 65) + (other < 60 and 200 or 0) + math.random() * 8
		if d > 45 and score < bd then best, bd = c, score end
	end
	local m = TEMPLATE:Clone()
	-- un peu plus petit et plus etroit : il tient dans les galeries sans que les epaules traversent les murs
	pcall(function() m:ScaleTo(0.8) end)
	m.HumanoidRootPart.Size = Vector3.new(1.8, m.HumanoidRootPart.Size.Y, 1.1)
	-- on place le HumanoidRootPart (pas le pivot du modele) a la bonne hauteur
	local off = m:GetPivot():ToObjectSpace(m.HumanoidRootPart.CFrame)
	local hum0 = m:FindFirstChildOfClass("Humanoid")
	m:PivotTo(CFrame.new(best + Vector3.new(0, hum0.HipHeight + m.HumanoidRootPart.Size.Y / 2 + 0.2, 0)) * off:Inverse())
	-- seules les jambes/le bassin touchent les murs : le buste (bras ecartes) passerait pas dans les galeries de 4 studs
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Monster"
			if p.Name ~= "HumanoidRootPart" then p.CanCollide = false end
		end
	end
	for _, l in ipairs(map:GetDescendants()) do if l:IsA("TrussPart") then l.CollisionGroup = "Ladder" end end
	m.Parent = map
	local mon = { model = m, hum = m:FindFirstChildOfClass("Humanoid"), hrp = m:FindFirstChild("HumanoidRootPart"), state = "wander", lastSeen = 0, list = list, born = os.clock() }
	table.insert(mons, mon)
	if #mons > 1 then m.Name = m.Name .. #mons end
	mon.hrp:SetNetworkOwner(nil)
	-- animations : marche voutee bras le long du corps, attente qui respire, course saccadee
	local animator = mon.hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", mon.hum)
	local function anim(id, prio) local a = Instance.new("Animation"); a.AnimationId = "rbxassetid://" .. id; local t = animator:LoadAnimation(a); t.Looped = true; t.Priority = prio; return t end
	local okW, walkT = pcall(anim, 103494213554220, Enum.AnimationPriority.Movement)
	local okR, runT = pcall(anim, 88041724357136, Enum.AnimationPriority.Movement)
	local okI, idleT = pcall(anim, 104731981708851, Enum.AnimationPriority.Idle)
	if okI then idleT.Name = "Idle"; idleT:Play(); mon.tracks = { idleT } end
	if not okW then walkT = nil end
	if not okR then runT = walkT end
	mon.hum.Running:Connect(function(speed)
		if mon.state == "kill" then return end
		local want = (speed > 13 and runT) or (speed > 0.5 and walkT) or nil
		for _, t in ipairs({ walkT, runT }) do if t and t ~= want and t.IsPlaying then t:Stop(0.3) end end
		if want then
			if not want.IsPlaying then want:Play(0.3) end
			want:AdjustSpeed(want == runT and math.clamp(speed / 18, 0.75, 1.5) or math.clamp(speed / 6, 0.6, 1.6))
		end
	end)
	-- souffle permanent tres bas
	local br = Instance.new("Sound"); br.SoundId = "rbxassetid://" .. SND.breath; br.Looped = true; br.Volume = 0.35; br.PlaybackSpeed = 0.55
	br.RollOffMode = Enum.RollOffMode.InverseTapered; br.RollOffMinDistance = 4; br.RollOffMaxDistance = 40; br.Parent = m:FindFirstChild("Head") or mon.hrp; br:Play()
	local nextGrowl = os.clock() + math.random(8, 20)
	local jerk = 0
	while map.Parent and m.Parent do
		local dt = task.wait(0.15)
		if mon.state ~= "kill" and not workspace:GetAttribute("FacelessBlind") then
			local ps2 = playersIn(map)
			-- plus on avance (cassettes trouvees), plus il est rapide et a l'ecoute
			local k = map:GetAttribute("Tapes") or 0
			local D = diffOf(map)
			local HEAR, CHASE, BURST, WALK = (CFG.hear + k * 4) * D.hear, (CFG.chase + k * 0.8) * D.speed, (CFG.burst + k * 0.8) * D.speed, (CFG.walk + k * 0.4) * D.speed
			local SEE = CFG.see * D.see
			local eye = (m:FindFirstChild("Head") or mon.hrp).Position
			-- premiere apparition : il se montre au bout d'une galerie, fixe le joueur, puis repart dans le noir
			if mon.teaseUntil then
				if os.clock() < mon.teaseUntil then
					mon.hum.WalkSpeed = 0; mon.hum:MoveTo(mon.hrp.Position); continue
				end
				mon.teaseUntil = nil
				local far, fd = nil, -1
				for _, c in ipairs(list) do
					local dm = (c - mon.hrp.Position).Magnitude
					local dp = (c - mon.teaseFrom).Magnitude
					if dm > 30 and dm < 90 and dp > fd then far, fd = c, dp end
				end
				if far then moveTo(mon, far) end
				mon.hum.WalkSpeed = WALK * 1.3
			elseif not mon.teased and mon.state == "wander" and os.clock() - mon.born > 4 then
				for _, v in ipairs(ps2) do
					local d = (v.hrp.Position - mon.hrp.Position).Magnitude
					if d > 16 and d < 55 and not v.c:GetAttribute("Hidden") and los(map, eye, v.hrp.Position + Vector3.new(0, 1.5, 0)) then
						local dir = (mon.hrp.Position - v.hrp.Position) * Vector3.new(1, 0, 1)
						local lv = v.hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
						if dir.Magnitude > 0 and lv.Magnitude > 0 and lv.Unit:Dot(dir.Unit) > 0.75 then
							mon.teased = true; mon.teaseUntil = os.clock() + 2.6; mon.ignoreUntil = os.clock() + 20; mon.teaseFrom = v.hrp.Position
							mon.hum.WalkSpeed = 0; mon.hum:MoveTo(mon.hrp.Position); mon.waypoints = nil
							mon.hrp.CFrame = CFrame.lookAt(mon.hrp.Position, Vector3.new(v.hrp.Position.X, mon.hrp.Position.Y, v.hrp.Position.Z))
							sound(m:FindFirstChild("Head") or mon.hrp, pick(SND.growl), 0.9, 0.6, 80)
							if typeof(v.p) == "Instance" then ev:FireClient(v.p, "Sighting") end
							break
						end
					end
				end
				if mon.teaseUntil then continue end
			end
			local tgt, td = nil, math.huge
			for _, v in ipairs(ps2) do
				if v.c:GetAttribute("Grabbed") then continue end
				if mon.ignoreUntil and os.clock() < mon.ignoreUntil then continue end   -- il vient de se montrer : il repart
				-- cache derriere les planches sans avoir ete vu : il ne sait pas ou tu es
				if v.c:GetAttribute("Hidden") and not v.c:GetAttribute("HideSeen") then continue end
				local d = (v.hrp.Position - mon.hrp.Position).Magnitude
				local spd = Vector3.new(v.hrp.AssemblyLinearVelocity.X, 0, v.hrp.AssemblyLinearVelocity.Z).Magnitude
				local seen = d < SEE and los(map, eye, v.hrp.Position + Vector3.new(0, 1.5, 0))
				local heard = (spd > 13 and d < HEAR) or d < CFG.near or (v.c:GetAttribute("HideSeen") and d < 70)
				if (seen or heard) and d < td then tgt, td = v, d end
			end
			if mon.target and mon.target.c:GetAttribute("Grabbed") then mon.state = "wander"; mon.target = nil end
			if tgt then
				if mon.state ~= "chase" then sound(m:FindFirstChild("Head") or mon.hrp, pick(SND.growl), 1, 0.7, 90) end
				mon.state = "chase"; mon.target = tgt; mon.lastSeen = os.clock(); mon.lastPos = tgt.hrp.Position; mon.lastContact = os.clock()
			elseif mon.state == "chase" and os.clock() - mon.lastSeen > CFG.forget * D.forget then
				mon.state = "wander"; mon.target = nil
			end
			-- deplacement
			if mon.state == "chase" and mon.target then
				local tp = mon.target.hrp.Position
				if (tp - mon.hrp.Position).Magnitude < CFG.killRange and mon.target.hrp.Parent then
					task.spawn(kill, mon, mon.target, map)
				else
					if not mon.repath or os.clock() > mon.repath then moveTo(mon, mon.lastPos or tp); mon.repath = os.clock() + 0.5 end
					-- par a-coups : courtes pauses, puis accelerations brutales
					jerk -= dt
					if jerk <= 0 then
						jerk = math.random(6, 14) / 10
						mon.hum.WalkSpeed = (math.random() < 0.08) and CHASE * 0.45 or ((math.random() < 0.35) and BURST or CHASE)   -- a-coups, sans s'arreter net (ca faisait bugge)
					end
				end
			elseif mon.state == "wander" then
				mon.hum.WalkSpeed = WALK
				-- loin de tout le monde : il presse le pas pour revenir dans le coin
				local nearest = math.huge
				for _, v in ipairs(ps2) do nearest = math.min(nearest, (v.hrp.Position - mon.hrp.Position).Magnitude) end
				if nearest > 70 and nearest < math.huge then mon.hum.WalkSpeed = WALK * 1.7 end
				-- un bruit dans les galeries (bougies d'Aspairt soufflees...) : il va voir
				local nt = map:GetAttribute("NoiseT")
				if nt and nt > (mon.noiseT or 0) then
					mon.noiseT = nt
					local np = map:GetAttribute("NoisePos")
					if np then moveTo(mon, np); mon.hum.WalkSpeed = CHASE end
				end
				if not mon.waypoints or not mon.wi or mon.wi > #mon.waypoints then
					local near = {}
					for _, c in ipairs(list) do if (c - mon.hrp.Position).Magnitude < 70 then near[#near + 1] = c end end
					-- de temps en temps il se rapproche des joueurs sans les avoir reperes
					local ps3 = {}
					for _, v in ipairs(playersIn(map)) do if not v.c:GetAttribute("Hidden") then ps3[#ps3 + 1] = v end end   -- pas ceux qui sont caches
					local since = os.clock() - (mon.lastContact or mon.born or os.clock())
					local pStalk = math.clamp((0.35 + since / 90) * D.stalk, 0.2, 0.95)
					if #ps3 > 0 and math.random() < pStalk then
						-- il fouille AUTOUR du joueur, sans savoir exactement ou il est
						local a = math.random() * math.pi * 2
						moveTo(mon, ps3[math.random(1, #ps3)].hrp.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * math.random(6, 16) / math.sqrt(D.stalk))
					else moveTo(mon, (#near > 0 and near or list)[math.random(1, #(#near > 0 and near or list))]) end
				end
			end
			if mon.waypoints and mon.wi and mon.waypoints[mon.wi] then
				local wp = mon.waypoints[mon.wi].Position
				mon.hum:MoveTo(wp)
				-- coince dans un angle ? on le decale vers le point suivant et on recalcule
				local pos = mon.hrp.Position
				if mon.hum.WalkSpeed > 0 then
					if mon.stuckPos and (pos - mon.stuckPos).Magnitude < 0.4 then
						if os.clock() - mon.stuckT > 1.2 then
							local dir = Vector3.new(wp.X - pos.X, 0, wp.Z - pos.Z)
							if dir.Magnitude > 0.1 then mon.hrp.CFrame = mon.hrp.CFrame + dir.Unit * 1.2 end
							mon.wi += 1; mon.repath = 0; mon.stuckT = os.clock()
						end
					else
						mon.stuckPos = pos; mon.stuckT = os.clock()
					end
				end
				if (Vector3.new(wp.X, 0, wp.Z) - Vector3.new(mon.hrp.Position.X, 0, mon.hrp.Position.Z)).Magnitude < 2.5 then mon.wi += 1 end
			end
			if os.clock() > nextGrowl then
				nextGrowl = os.clock() + math.random(10, 25)
				sound(m:FindFirstChild("Head") or mon.hrp, pick(SND.growl), 0.7, math.random(55, 75) / 100, 70)
			end
		end
	end
end

local seen = {}
local function watch(m)
	if seen[m] or not isCatacomb(m) then return end
	seen[m] = true
	task.spawn(run, m)
end
workspace.DescendantAdded:Connect(function(d) if d:IsA("Model") and d.Name:sub(1, 4) == "Map_" then task.defer(watch, d) end end)
for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("Model") and d.Name:sub(1, 4) == "Map_" then watch(d) end end

-- quand on revient au lobby, on n'est plus mort (et on retrouve un corps entier)
local function hookPlayer(p)
	p:GetAttributeChangedSignal("InMap"):Connect(function()
		if p:GetAttribute("InMap") == nil and p:GetAttribute("Dead") then
			p:SetAttribute("Dead", nil)
			task.defer(function() p:LoadCharacter() end)
		end
	end)
end
Players.PlayerAdded:Connect(hookPlayer)
for _, p in ipairs(Players:GetPlayers()) do hookPlayer(p) end

-- tests : faire tuer un mannequin pour voir la scene depuis l'exterieur
local testEv = game.ServerStorage:FindFirstChild("FacelessTestKill") or Instance.new("BindableEvent")
testEv.Name = "FacelessTestKill"; testEv.Parent = game.ServerStorage
testEv.Event:Connect(function(monModel, dummy, map)
	local mon = { model = monModel, hum = monModel:FindFirstChildOfClass("Humanoid"), hrp = monModel.HumanoidRootPart }
	kill(mon, { p = false, c = dummy, hum = dummy:FindFirstChildOfClass("Humanoid"), hrp = dummy.HumanoidRootPart }, map)
end)
