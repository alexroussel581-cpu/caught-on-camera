-- DoorClient : portes physiques facon Amnesia
-- Clic gauche maintenu sur un battant = on pose la main (le bras du personnage se tend vers la porte),
-- puis on pousse / tire la souris : la porte suit, on peut l'entrouvrir ou l'ouvrir en grand.
-- En relachant, elle garde un peu d'elan puis s'arrete. Toutes les portes sont animees en douceur cote client.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local CAS = game:GetService("ContextActionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local DoorDrag = Remotes:WaitForChild("DoorDrag")

local MAX_ANGLE = math.rad(95)
local REACH = 7.5
local SND = {
	creak = { "9116604192", "9116604303", "9116604318" },
	latch = { "9114142431", "9114142587", "9114142429" },
	slam = { "9114433571" },
	locked = { "9114142417" },
}

local leaves = {}     -- leaf -> state
local grabbed = nil   -- state saisi
local hover = nil

local function lang()
	local l = player:GetAttribute("Lang") or player.LocaleId
	return (string.sub(l, 1, 2) == "fr") and "fr" or "en"
end

local function playOn(part, list, vol, speed)
	if not part then return nil end
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. list[math.random(1, #list)]
	s.Volume = vol or 0.6
	s.PlaybackSpeed = speed or (0.92 + math.random() * 0.16)
	s.RollOffMinDistance = 6; s.RollOffMaxDistance = 70
	s.Parent = part
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(12, function() if s.Parent then s:Destroy() end end)
	return s
end

local function register(leaf)
	if leaves[leaf] then return end
	local closed = leaf:GetAttribute("ClosedPivot")
	if not closed then return end
	local open = leaf:GetAttribute("Open") or 0
	local st = { leaf = leaf, closed = closed, sign = leaf:GetAttribute("Sign") or -1, theta = open * MAX_ANGLE, target = open * MAX_ANGLE, vel = 0, creak = nil, latched = open < 0.01 }
	leaves[leaf] = st
	leaf:GetAttributeChangedSignal("Open"):Connect(function()
		if grabbed == st or st.ownerFree then return end
		st.target = (leaf:GetAttribute("Open") or 0) * MAX_ANGLE
	end)
	leaf.AncestryChanged:Connect(function() if not leaf:IsDescendantOf(workspace) then leaves[leaf] = nil end end)
	-- PC : pas de bulle "E" (on utilise la main) ; tactile : on garde la bulle
	local prompt = leaf:FindFirstChild("DoorPrompt", true)
	if prompt and UIS.MouseEnabled then prompt.Enabled = false end
end

local function scan(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("Model") and d.Name == "Leaf" then register(d) end
	end
end

task.spawn(function()
	local am = workspace:WaitForChild("ActiveMaps")
	scan(am)
	am.DescendantAdded:Connect(function(d)
		if d:IsA("Model") and d.Name == "Leaf" then task.defer(function() register(d) end) end
	end)
end)

local function leafOf(inst)
	local m = inst
	while m and m ~= workspace do
		if m:IsA("Model") and m.Name == "Leaf" then return m end
		m = m.Parent
	end
	return nil
end

local function isLocked(st) return st.leaf.Parent and st.leaf.Parent:GetAttribute("Locked") == true end

---------------------------------------------------------------------
-- curseur discret (point) + texte "verrouillee"
---------------------------------------------------------------------
local gui = Instance.new("ScreenGui"); gui.Name = "DoorCursor"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 16
local dot = Instance.new("Frame"); dot.AnchorPoint = Vector2.new(0.5, 0.5); dot.Position = UDim2.fromScale(0.5, 0.5); dot.Size = UDim2.fromOffset(6, 6)
dot.BackgroundColor3 = Color3.new(1, 1, 1); dot.BackgroundTransparency = 0.5; dot.BorderSizePixel = 0; dot.Visible = false; dot.Parent = gui
Instance.new("UICorner", dot).CornerRadius = UDim.new(1, 0)
local ring = Instance.new("UIStroke"); ring.Color = Color3.new(1, 1, 1); ring.Thickness = 1.5; ring.Transparency = 0.4; ring.Parent = dot
local msg = Instance.new("TextLabel"); msg.AnchorPoint = Vector2.new(0.5, 0); msg.Position = UDim2.new(0.5, 0, 0.5, 26); msg.Size = UDim2.fromOffset(300, 24)
msg.BackgroundTransparency = 1; msg.Font = Enum.Font.Code; msg.TextSize = 18; msg.TextColor3 = Color3.fromRGB(230, 230, 225); msg.TextTransparency = 1; msg.Text = ""; msg.Parent = gui
gui.Parent = player:WaitForChild("PlayerGui")
local msgUntil = 0

---------------------------------------------------------------------
-- bras du personnage qui se tend vers la porte (IK)
---------------------------------------------------------------------
local ik, ikTarget, armWeight = nil, nil, 0
local ARM = { "RightUpperArm", "RightLowerArm", "RightHand" }
local function setupArm()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.RigType ~= Enum.HumanoidRigType.R15 then return false end
	if not ikTarget then
		ikTarget = Instance.new("Part"); ikTarget.Name = "DoorHandTarget"; ikTarget.Anchored = true; ikTarget.CanCollide = false
		ikTarget.CanQuery = false; ikTarget.CanTouch = false; ikTarget.Transparency = 1; ikTarget.Size = Vector3.new(0.2, 0.2, 0.2)
		ikTarget.Parent = workspace.CurrentCamera
	end
	if not ik or ik.Parent ~= hum then
		if ik then ik:Destroy() end
		ik = Instance.new("IKControl"); ik.Name = "DoorReach"; ik.Type = Enum.IKControlType.Position
		ik.ChainRoot = char:FindFirstChild("RightUpperArm"); ik.EndEffector = char:FindFirstChild("RightHand")
		ik.Target = ikTarget; ik.Weight = 0; ik.SmoothTime = 0.06
		ik.Parent = hum
	end
	return true
end

---------------------------------------------------------------------
-- saisie
---------------------------------------------------------------------
local mouseAcc = Vector2.zero
local sendT = 0
local function sinkLook(_, state, input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		mouseAcc += Vector2.new(input.Delta.X, input.Delta.Y)
	end
	return Enum.ContextActionResult.Sink
end

-- test automatique (Studio uniquement)
if RunService:IsStudio() then
	local b = Instance.new("BindableFunction"); b.Name = "DoorTest"; b.Parent = script
	b.OnInvoke = function(cmd, v)
		if cmd == "delta" then mouseAcc += v; return true end
		if cmd == "state" then return grabbed ~= nil, grabbed and grabbed.theta or -1, hover ~= nil end
	end
end

local function release()
	if not grabbed then return end
	local st = grabbed
	grabbed = nil
	CAS:UnbindAction("DoorDragLook")
	st.ownerFree = true          -- elan local, on continue d'envoyer au serveur
	st.vel = math.clamp(st.vel, -4, 4)
	dot.Size = UDim2.fromOffset(6, 6)
end

local function grab(st, hitPos)
	if grabbed then release() end
	grabbed = st
	st.ownerFree = false
	local pivot = st.leaf:GetPivot()
	st.grabLocal = pivot:PointToObjectSpace(hitPos)
	st.target = st.theta
	st.vel = 0
	mouseAcc = Vector2.zero
	CAS:BindActionAtPriority("DoorDragLook", sinkLook, false, Enum.ContextActionPriority.High.Value + 50, Enum.UserInputType.MouseMovement)
	dot.Size = UDim2.fromOffset(10, 10)
	setupArm()
	if isLocked(st) then
		playOn(st.leaf.PrimaryPart, SND.locked, 0.7)
		task.delay(0.18, function() playOn(st.leaf.PrimaryPart, SND.locked, 0.55, 1.15) end)
		msg.Text = (lang() == "fr") and "Verrouillée." or "Locked."
		msgUntil = os.clock() + 1.6
	end
end

UIS.InputBegan:Connect(function(input, gp)
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
	if player:GetAttribute("InMap") == nil then return end
	if hover then grab(hover.st, hover.pos) end
end)
UIS.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then release() end
end)

---------------------------------------------------------------------
-- boucle
---------------------------------------------------------------------
local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude

RunService:BindToRenderStep("DoorClient", Enum.RenderPriority.Camera.Value + 3, function(dt)
	dt = math.min(dt, 1 / 20)
	local cam = workspace.CurrentCamera
	local char = player.Character
	local inMap = player:GetAttribute("InMap") ~= nil

	-- survol
	hover = nil
	if inMap and not grabbed and char then
		rp.FilterDescendantsInstances = { char, cam }; rp.CollisionGroup = "CamRay"
		local r = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * REACH, rp)
		if r then
			local lf = leafOf(r.Instance)
			if lf and leaves[lf] then hover = { st = leaves[lf], pos = r.Position } end
		end
	end
	dot.Visible = inMap and (hover ~= nil or grabbed ~= nil)
	msg.TextTransparency = (os.clock() < msgUntil) and 0.1 or 1

	-- saisie : la souris pousse / tire le battant
	if grabbed then
		local st = grabbed
		local pivotNow = st.leaf:GetPivot()
		local handPos = pivotNow:PointToWorldSpace(st.grabLocal)
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if not root or (root.Position - handPos).Magnitude > REACH + 3 or not inMap or not st.leaf.Parent then
			release()
		else
			local look = cam.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			flat = flat.Magnitude > 0.01 and flat.Unit or Vector3.new(0, 0, -1)
			local right = Vector3.new(cam.CFrame.RightVector.X, 0, cam.CFrame.RightVector.Z)
			local move = (right * mouseAcc.X + flat * (-mouseAcc.Y)) * 0.016
			mouseAcc = Vector2.zero
			local hinge = pivotNow.Position
			local r = Vector3.new(handPos.X - hinge.X, 0, handPos.Z - hinge.Z)
			local r2 = math.max(r.Magnitude ^ 2, 1)
			local tang = Vector3.yAxis:Cross(r) * st.sign
			local dTheta = move:Dot(tang) / r2
			if isLocked(st) then
				st.target = math.clamp(st.target + dTheta * 0.15, -0.012, 0.012)
			else
				st.target = math.clamp(st.target + dTheta, 0, MAX_ANGLE)
			end
		end
	end

	-- bras
	if ik then
		local want = (grabbed ~= nil) and 1 or 0
		armWeight += (want - armWeight) * math.clamp(dt * 10, 0, 1)
		ik.Weight = armWeight
		if grabbed and ikTarget then
			ikTarget.CFrame = CFrame.new(grabbed.leaf:GetPivot():PointToWorldSpace(grabbed.grabLocal))
		end
		if char and armWeight > 0.02 then
			for _, n in ipairs(ARM) do
				local p = char:FindFirstChild(n)
				if p then p.LocalTransparencyModifier = 0 end
			end
		end
	end

	-- animation de tous les battants
	sendT -= dt
	for leaf, st in pairs(leaves) do
		local prev = st.theta
		if grabbed == st then
			-- ressort rapide vers la position voulue (mouvement fluide, sans a-coups)
			local k = 1 - math.exp(-dt * 16)
			st.theta += (st.target - st.theta) * k
			st.vel = st.vel * 0.6 + ((st.theta - prev) / dt) * 0.4
		elseif st.ownerFree then
			-- elan apres avoir lache la porte
			st.theta += st.vel * dt
			st.vel *= math.exp(-dt * 2.6)
			if st.theta <= 0 then
				if st.vel < -1.6 then playOn(leaf.PrimaryPart, SND.slam, math.clamp(-st.vel * 0.25, 0.4, 1)) end
				st.theta = 0; st.vel = -st.vel * 0.15
			elseif st.theta >= MAX_ANGLE then
				st.theta = MAX_ANGLE; st.vel = -st.vel * 0.25
			end
			st.target = st.theta
			if math.abs(st.vel) < 0.03 then st.ownerFree = false; DoorDrag:FireServer(leaf, st.theta / MAX_ANGLE) end
		else
			-- porte bougee par un autre joueur / le serveur : on suit en douceur
			local k = 1 - math.exp(-dt * 9)
			st.theta += (st.target - st.theta) * k
			if math.abs(st.target - st.theta) < 0.0005 then st.theta = st.target end
		end
		local dTh = st.theta - prev
		if dTh ~= 0 or st.dirty then
			st.dirty = false
			leaf:PivotTo(st.closed * CFrame.Angles(0, st.sign * st.theta, 0))
			-- sons : grincement selon la vitesse, loquet
			local w = math.abs(dTh) / dt
			if w > 0.55 and (not st.creak or not st.creak.IsPlaying) and (os.clock() - (st.lastCreak or 0)) > 0.35 then
				st.creak = playOn(leaf.PrimaryPart, SND.creak, math.clamp(w * 0.22, 0.12, 0.6), 0.85 + math.random() * 0.25)
				st.lastCreak = os.clock()
			elseif st.creak and st.creak.IsPlaying and w < 0.15 then
				st.creak.Volume = st.creak.Volume * 0.85
			end
			if st.latched and st.theta > 0.03 then st.latched = false; playOn(leaf.PrimaryPart, SND.latch, 0.5)
			elseif not st.latched and st.theta < 0.008 and prev >= 0.008 then st.latched = true; playOn(leaf.PrimaryPart, SND.latch, 0.6) end
		end
		if (grabbed == st or st.ownerFree) and sendT <= 0 and not isLocked(st) then
			DoorDrag:FireServer(leaf, st.theta / MAX_ANGLE)
			st.sent = true
		end
	end
	if sendT <= 0 then sendT = 1 / 15 end
end)

player:GetAttributeChangedSignal("InMap"):Connect(function()
	if player:GetAttribute("InMap") == nil then release() end
end)
