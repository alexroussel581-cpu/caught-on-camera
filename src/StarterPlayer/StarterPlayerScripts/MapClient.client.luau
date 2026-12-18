-- MapClient : ce qui change côté joueur quand il entre dans une map
-- caméra à la première personne, ambiance sombre, lampe torche (F), retour au lobby (X, 2 fois pour confirmer)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Locale = require(Shared:WaitForChild("Locale"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local ServerMode = require(Shared:WaitForChild("ServerMode"))
local SoundService = game:GetService("SoundService")
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local MapEvent = Remotes:WaitForChild("MapEvent")
local MapAction = Remotes:WaitForChild("MapAction")
local CameraFX = require(Shared:WaitForChild("CameraFX"))

local function lang()
	return player:GetAttribute("Lang") or Locale.detect(player.LocaleId)
end
local function T(key, ...)
	return Locale.t(lang(), key, ...)
end
local function tween(obj, time, props)
	local tw = TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local inMap = false
local saved = nil
local hud = nil
local flashPart, flashLight = nil, nil
local flashFactor = 1
local flashExtra = {}
local flashOn = true
local exitArmedUntil = 0

-- ===== course + endurance =====
local RUN_SPEED = 24
local stamina, sprintHeld, exhausted, lastSprint = 1, false, false, 0
local baseSpeed = nil
local stamGui = nil
local function onSprint(_, state)
	if state == Enum.UserInputState.Begin then sprintHeld = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then sprintHeld = false end
	return Enum.ContextActionResult.Pass
end
if RunService:IsStudio() then
	local b = Instance.new("BindableFunction"); b.Name = "SprintTest"; b.Parent = script
	b.OnInvoke = function(on) onSprint(nil, on and Enum.UserInputState.Begin or Enum.UserInputState.End); return string.format("held=%s exh=%s base=%s stam=%.2f", tostring(sprintHeld), tostring(exhausted), tostring(baseSpeed), stamina) end
end
local function buildStamina()
	if not hud then return end
	local f = Instance.new("Frame"); f.Name = "Stamina"; f.AnchorPoint = Vector2.new(0.5, 1); f.Position = UDim2.new(0.5, 0, 1, -26)
	f.Size = UDim2.fromOffset(240, 4); f.BackgroundColor3 = Color3.fromRGB(235, 235, 230); f.BackgroundTransparency = 0.8; f.BorderSizePixel = 0; f.Parent = hud
	local fill = Instance.new("Frame"); fill.Name = "Fill"; fill.Size = UDim2.fromScale(1, 1); fill.BackgroundColor3 = Color3.fromRGB(235, 235, 230); fill.BorderSizePixel = 0; fill.Parent = f
	local lbl = Instance.new("TextLabel"); lbl.Name = "Lbl"; lbl.BackgroundTransparency = 1; lbl.AnchorPoint = Vector2.new(0.5, 1); lbl.Position = UDim2.new(0.5, 0, 0, -3)
	lbl.Size = UDim2.fromOffset(240, 16); lbl.Font = Enum.Font.Code; lbl.TextSize = 13; lbl.TextColor3 = Color3.fromRGB(235, 235, 230); lbl.Text = "STAMINA"; lbl.Parent = f
	stamGui = { frame = f, fill = fill, lbl = lbl, alpha = 1 }
end
-- respiration essoufflee quand l'endurance s'epuise (sons Pro Sound Effects)
local BREATH_IDS = { "9125572110", "9125572989", "9125572714", "9125573366", "9125572702", "9125572435", "9125572701", "9125572523" }
local breathSnd, breathFolder, breathLevel, lastBreathId = nil, nil, 0, nil
local function breathStep(dt, sprinting)
	-- niveau d'essoufflement : monte quand la barre passe sous 40 %, max quand elle est vide
	local want = exhausted and 1 or math.clamp((0.4 - stamina) / 0.4, 0, 1)
	if not sprinting and not exhausted then want = want * 0.85 end
	breathLevel += (want - breathLevel) * math.clamp(dt * (want > breathLevel and 2.5 or 0.6), 0, 1)
	if not breathFolder or not breathFolder.Parent then
		breathFolder = Instance.new("Folder"); breathFolder.Name = "MapBreath"; breathFolder.Parent = SoundService
	end
	if breathLevel > 0.08 then
		if not breathSnd or not breathSnd.IsPlaying then
			if breathSnd then breathSnd:Destroy() end
			local id
			repeat id = BREATH_IDS[math.random(1, #BREATH_IDS)] until id ~= lastBreathId
			lastBreathId = id
			breathSnd = Instance.new("Sound"); breathSnd.SoundId = "rbxassetid://" .. id
			breathSnd.PlaybackSpeed = 0.96 + math.random() * 0.08
			local eq = Instance.new("EqualizerSoundEffect"); eq.HighGain = -4; eq.MidGain = 0; eq.LowGain = 1; eq.Parent = breathSnd
			breathSnd.Parent = breathFolder
			breathSnd:Play()
		end
		breathSnd.Volume = 0.12 + 0.6 * breathLevel
	elseif breathSnd then
		breathSnd.Volume = breathSnd.Volume * (1 - math.clamp(dt * 2, 0, 1))
		if breathSnd.Volume < 0.02 then breathSnd:Destroy(); breathSnd = nil end
	end
end

-- ===== ambiance sonore (sons Pro Sound Effects, bibliotheque officielle Roblox) =====
local AMB = {
	drone = "9125446564",   -- bourdonnement grave de ventilation / batiment
	air = "9119643864",     -- souffle d'air dans les conduits
	drip = "9120526794",    -- gouttes (sous-sol)
	far = { "9116506130", "9116506527", "9116506829", "9118602142", "9118601905", "9114495280", "9114494370", "9116604192", "9116604303", "9114433571", "9114433984" },
	calm = { "9113586280", "9113586144", "9113585957" },
}
local ambFolder, ambLoops, ambRunning, savedReverb = nil, {}, false, nil
local function loopSound(id, vol, speed)
	local snd = Instance.new("Sound"); snd.SoundId = "rbxassetid://" .. id; snd.Looped = true; snd.Volume = 0
	snd.PlaybackSpeed = speed or 1; snd.Parent = ambFolder; snd:Play()
	tween(snd, 4, { Volume = vol })
	return snd
end
local function startAmbience()
	if ambRunning then return end
	ambRunning = true
	savedReverb = SoundService.AmbientReverb
	SoundService.AmbientReverb = Enum.ReverbType.Hallway
	ambFolder = Instance.new("Folder"); ambFolder.Name = "MapAmbience"; ambFolder.Parent = SoundService
	ambLoops.drone = loopSound(AMB.drone, 0.3, 0.9)
	ambLoops.air = loopSound(AMB.air, 0.12, 0.8)
	local eq = Instance.new("EqualizerSoundEffect"); eq.HighGain = -10; eq.MidGain = -2; eq.LowGain = 2; eq.Parent = ambLoops.air
	ambLoops.drip = loopSound(AMB.drip, 0, 0.9)
	local rv = Instance.new("ReverbSoundEffect"); rv.DecayTime = 2.5; rv.WetLevel = -6; rv.DryLevel = -4; rv.Parent = ambLoops.drip
	-- bruits lointains au hasard : tuyaux qui cognent, craquements, porte qui claque au loin...
	task.spawn(function()
		while ambRunning do
			task.wait(9 + math.random() * 22)
			if not ambRunning then break end
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if root then
				local a = math.random() * math.pi * 2
				local pos = root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * (25 + math.random() * 30) + Vector3.new(0, 4, 0)
				local p = Instance.new("Part"); p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
				p.Transparency = 1; p.Size = Vector3.new(0.2, 0.2, 0.2); p.Position = pos; p.Parent = workspace.CurrentCamera
				local snd = Instance.new("Sound"); snd.SoundId = "rbxassetid://" .. AMB.far[math.random(1, #AMB.far)]
				snd.Volume = 0.35 + math.random() * 0.35; snd.PlaybackSpeed = 0.8 + math.random() * 0.25
				snd.RollOffMode = Enum.RollOffMode.InverseTapered; snd.RollOffMinDistance = 12; snd.RollOffMaxDistance = 140
				local r2 = Instance.new("ReverbSoundEffect"); r2.DecayTime = 3; r2.WetLevel = -3; r2.DryLevel = -8; r2.Parent = snd
				local e2 = Instance.new("EqualizerSoundEffect"); e2.HighGain = -12; e2.MidGain = -3; e2.LowGain = 0; e2.Parent = snd
				snd.Parent = p; snd:Play()
				task.delay(15, function() p:Destroy() end)
			end
		end
	end)
	-- respiration normale du personnage : inspiration / expiration douces en continu
	ambLoops.calm = loopSound("8258601891", 0.13, 1)
	local e3 = Instance.new("EqualizerSoundEffect"); e3.HighGain = -2; e3.MidGain = 0; e3.LowGain = 0; e3.Parent = ambLoops.calm
end
local function stopAmbience()
	if not ambRunning then return end
	ambRunning = false
	if savedReverb then SoundService.AmbientReverb = savedReverb end
	if ambFolder then ambFolder:Destroy(); ambFolder = nil end
	ambLoops = {}
end
local function ambienceStep(dt)
	if not ambRunning then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if ambLoops.calm then
		local want = 0.13 * (1 - math.clamp(breathLevel * 3, 0, 1))
		ambLoops.calm.Volume += (want - ambLoops.calm.Volume) * math.clamp(dt * 1.5, 0, 1)
	end
	if root and ambLoops.drip and ambLoops.drone then
		local basement = root.Position.Y < -5
		ambLoops.drip.Volume += ((basement and 0.22 or 0) - ambLoops.drip.Volume) * math.clamp(dt * 0.8, 0, 1)
		ambLoops.drone.PlaybackSpeed += ((basement and 0.8 or 0.9) - ambLoops.drone.PlaybackSpeed) * math.clamp(dt * 0.5, 0, 1)
	end
end

local function sprintStep(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if hum.WalkSpeed > 0 and hum.WalkSpeed ~= RUN_SPEED then baseSpeed = hum.WalkSpeed end
	local hv = hum.RootPart and Vector3.new(hum.RootPart.AssemblyLinearVelocity.X, 0, hum.RootPart.AssemblyLinearVelocity.Z).Magnitude or 0
	local moving = hum.MoveDirection.Magnitude > 0.1 or hv > 4
	local sprinting = sprintHeld and moving and not exhausted and stamina > 0 and baseSpeed ~= nil and hum.WalkSpeed > 0
	if sprinting then
		hum.WalkSpeed = RUN_SPEED
		stamina = math.max(0, stamina - dt / 6)
		lastSprint = os.clock()
		if stamina <= 0 then exhausted = true end
	else
		if baseSpeed and hum.WalkSpeed == RUN_SPEED then hum.WalkSpeed = baseSpeed end
		if os.clock() - lastSprint > 1.2 then stamina = math.min(1, stamina + dt / (moving and 8 or 5)) end
		if exhausted and stamina > 0.35 then exhausted = false end
	end
	player:SetAttribute("Sprinting", sprinting)
	breathStep(dt, sprinting)
	ambienceStep(dt)
	if stamGui then
		stamGui.fill.Size = UDim2.fromScale(stamina, 1)
		local col = exhausted and Color3.fromRGB(210, 60, 50) or Color3.fromRGB(235, 235, 230)
		stamGui.fill.BackgroundColor3 = col; stamGui.lbl.TextColor3 = col
		local want = (stamina < 0.999 or sprinting) and 0 or 1
		stamGui.alpha += (want - stamGui.alpha) * math.clamp(dt * 3, 0, 1)
		stamGui.frame.BackgroundTransparency = 0.8 + 0.2 * stamGui.alpha
		stamGui.fill.BackgroundTransparency = 0.15 + 0.85 * stamGui.alpha
		stamGui.lbl.TextTransparency = 0.3 + 0.7 * stamGui.alpha
	end
end

-- petit message à l'écran
local function showMessage(text)
	if not hud then return end
	local l = Instance.new("TextLabel")
	l.AnchorPoint = Vector2.new(0.5, 1)
	l.Position = UDim2.new(0.5, 0, 1, -90)
	l.Size = UDim2.fromOffset(0, 36)
	l.AutomaticSize = Enum.AutomaticSize.X
	l.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
	l.BackgroundTransparency = 1
	l.TextTransparency = 1
	l.Text = text
	l.Font = Enum.Font.GothamMedium
	l.TextSize = 16
	l.TextColor3 = Color3.fromRGB(236, 236, 236)
	l.Parent = hud
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 16)
	pad.PaddingRight = UDim.new(0, 16)
	pad.Parent = l
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = l
	tween(l, 0.2, { BackgroundTransparency = 0.2, TextTransparency = 0 })
	task.delay(2.4, function()
		if l.Parent then
			tween(l, 0.4, { BackgroundTransparency = 1, TextTransparency = 1 })
			task.wait(0.45)
			l:Destroy()
		end
	end)
end

local function buildHud(mapId)
	if hud then hud:Destroy() end
	hud = Instance.new("ScreenGui")
	hud.Name = "MapHud"
	hud.ResetOnSpawn = false
	hud.IgnoreGuiInset = true
	hud.DisplayOrder = 20
	hud.Parent = playerGui

	-- aide en bas à gauche
	local hint = Instance.new("TextLabel")
	hint.AnchorPoint = Vector2.new(0, 1)
	hint.Position = UDim2.new(0, 18, 1, -18)
	hint.Size = UDim2.fromOffset(300, 90)
	hint.BackgroundTransparency = 1
	hint.Font = Enum.Font.GothamMedium
	hint.TextSize = 14
	hint.TextXAlignment = Enum.TextXAlignment.Left
	hint.TextYAlignment = Enum.TextYAlignment.Bottom
	hint.TextColor3 = Color3.fromRGB(190, 190, 195)
	hint.TextTransparency = 0.25
	hint.Text = T("map_flashlight") .. "\n" .. T("map_run") .. "\n" .. T("map_zoom") .. "\n" .. T("map_exit_hint")
	-- telephone : les touches clavier ne servent a rien, il y a des boutons a l'ecran
	local UIS_ = game:GetService("UserInputService")
	hint.Visible = not (UIS_.TouchEnabled and not UIS_.KeyboardEnabled)
	hint.Parent = hud

	-- titre de la map (apparaît puis disparaît)
	local map = MapConfig.get(mapId)
	local name = map and ((map.names and map.names[lang()]) or map.name) or ""
	local title = Instance.new("TextLabel")
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.fromScale(0.5, 0.2)
	title.Size = UDim2.fromOffset(700, 80)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.Creepster
	title.TextSize = 58
	title.TextColor3 = Color3.fromRGB(205, 35, 35)
	title.TextStrokeTransparency = 0.6
	title.TextTransparency = 1
	title.Text = string.upper(name)
	title.Parent = hud
	tween(title, 1.5, { TextTransparency = 0 })
	task.delay(4.5, function()
		if title.Parent then
			tween(title, 2, { TextTransparency = 1, TextStrokeTransparency = 1 })
		end
	end)
end

-- lampe torche : un SpotLight local qui suit la caméra
local function setupFlashlight()
	local cam = workspace.CurrentCamera
	flashPart = Instance.new("Part")
	flashPart.Name = "Flashlight"
	flashPart.Anchored = true
	flashPart.CanCollide = false
	flashPart.CanQuery = false
	flashPart.CanTouch = false
	flashPart.Transparency = 1
	flashPart.Size = Vector3.new(0.4, 0.4, 0.4)
	flashPart.Parent = cam
	-- faisceau principal (ombres) + halos de plus en plus larges et faibles = bord degrade comme une vraie lampe
	flashLight = Instance.new("SpotLight")
	flashLight.Face = Enum.NormalId.Front
	flashLight.Angle = 42
	flashLight.Range = 70
	flashLight.Brightness = 1.2
	flashLight.Color = Color3.fromRGB(255, 242, 222)
	flashLight.Shadows = player:GetAttribute("Quality") ~= "low"
	flashLight.Enabled = flashOn
	flashLight.Parent = flashPart
	flashExtra = {}
	for i, cfg in ipairs({ { 62, 60, 0.4, true }, { 85, 48, 0.3, false }, { 115, 36, 0.2, false }, { 150, 26, 0.12, false } }) do
		local sl = Instance.new("SpotLight")
		sl.Name = "Spill" .. i
		sl.Face = Enum.NormalId.Front
		sl.Angle = cfg[1]; sl.Range = cfg[2]; sl.Brightness = cfg[3]
		sl.Shadows = cfg[4] and flashLight.Shadows or false
		sl.Color = Color3.fromRGB(255, 236, 210)
		sl.Enabled = flashOn
		sl.Parent = flashPart
		flashExtra[#flashExtra + 1] = sl
	end
	-- lumiere renvoyee par les murs autour du joueur
	local bounce = Instance.new("PointLight")
	bounce.Name = "Bounce"; bounce.Range = 12; bounce.Brightness = 0.22; bounce.Shadows = false
	bounce.Color = Color3.fromRGB(220, 215, 205); bounce.Enabled = flashOn
	bounce.Parent = flashPart
	flashExtra[#flashExtra + 1] = bounce
	RunService:BindToRenderStep("MapFlashlight", Enum.RenderPriority.Camera.Value + 2, function()
		local c = workspace.CurrentCamera
		if c and flashPart then
			flashPart.CFrame = c.CFrame * CFrame.new(0.5, -0.4, -0.6)
			-- pres d'un mur, la lampe se "dilue" (comme une vraie torche) : plus d'eblouissement
			local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { player.Character, c }; rp.CollisionGroup = "CamRay"
			local hit = workspace:Raycast(c.CFrame.Position, c.CFrame.LookVector * 30, rp)
			local d = hit and (hit.Position - c.CFrame.Position).Magnitude or 30
			local f = math.clamp((d - 2) / 16, 0.15, 1)
			flashFactor = flashFactor + (f - flashFactor) * 0.2
			local mul = player:GetAttribute("FlashMul") or 1   -- presages du monstre : la lampe faiblit
			-- difficulte : la lampe porte moins loin et eclaire moins
			local vis = ({ easy = { 1.15, 1.1 }, normal = { 1, 1 }, hard = { 0.75, 0.75 }, nightmare = { 0.5, 0.48 } })[player:GetAttribute("Difficulty") or "normal"] or { 1, 1 }
			mul = mul * vis[1]
			if flashLight then flashLight.Range = 70 * vis[2] end
			if flashLight then flashLight.Brightness = 0.85 * flashFactor * mul end
			for _, l in ipairs(flashExtra) do
				local base = l:GetAttribute("Base")
				if not base then base = l.Brightness; l:SetAttribute("Base", base) end
				l.Brightness = base * (0.45 + 0.55 * flashFactor) * mul
			end
		end
	end)
end

local function onFlash(_, state)
	if state ~= Enum.UserInputState.Begin then return end
	flashOn = not flashOn
	if flashLight then flashLight.Enabled = flashOn end
	for _, l in ipairs(flashExtra) do l.Enabled = flashOn end
end

local function onExit(_, state)
	if state ~= Enum.UserInputState.Begin then return end
	local now = os.clock()
	if now < exitArmedUntil then
		exitArmedUntil = 0
		MapAction:FireServer("Exit")
	else
		exitArmedUntil = now + 2.5
		showMessage(T("map_exit_confirm"))
	end
end

local function enterMap(mapId)
	if inMap then return end
	inMap = true
	flashOn = true

	-- ambiance sombre (on garde les effets du lobby sauf le flou de profondeur)
	local dof = Lighting:FindFirstChild("LobbyDOF")
	saved = {
		Ambient = Lighting.Ambient,
		OutdoorAmbient = Lighting.OutdoorAmbient,
		Brightness = Lighting.Brightness,
		ExposureCompensation = Lighting.ExposureCompensation,
		dof = dof and dof.Enabled,
	}
	Lighting.Ambient = Color3.fromRGB(15, 17, 21)
	Lighting.OutdoorAmbient = Color3.fromRGB(12, 14, 18)
	Lighting.Brightness = 0
	Lighting.ExposureCompensation = 0.25
	if dof then dof.Enabled = false end

	-- caméra première personne
	local cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Custom
	cam.FieldOfView = 75
	player.CameraMode = Enum.CameraMode.LockFirstPerson
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then cam.CameraSubject = hum end

	-- dans un serveur de partie le lobby (et sa musique) n'existe pas : on lance l'ambiance ici
	-- pas de musique du lobby pendant la partie
	local music = SoundService:FindFirstChild("LobbyMusic")
	if music then
		local tw = tween(music, 1.5, { Volume = 0 })
		tw.Completed:Connect(function() if inMap then music:Pause() end end)
	end

	buildHud(mapId)
	setupFlashlight()
	CameraFX.start()

	ContextActionService:BindAction("ToggleFlashlight", onFlash, true, Enum.KeyCode.F)
	ContextActionService:SetTitle("ToggleFlashlight", "Light")
	ContextActionService:BindAction("ExitMap", onExit, true, Enum.KeyCode.X)
	stamina, exhausted, sprintHeld = 1, false, false
	buildStamina()
	ContextActionService:BindAction("Sprint", onSprint, true, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL3)
	ContextActionService:SetTitle("Sprint", "Run")
	RunService:BindToRenderStep("MapSprint", Enum.RenderPriority.Input.Value + 1, sprintStep)
	startAmbience()
	ContextActionService:SetTitle("ExitMap", "Exit")
	-- boutons tactiles : ranges au-dessus du saut, sans se chevaucher
	pcall(function()
		ContextActionService:SetPosition("Sprint", UDim2.new(1, -170, 1, -165))
		ContextActionService:SetPosition("ToggleFlashlight", UDim2.new(1, -95, 1, -225))
		ContextActionService:SetPosition("ExitMap", UDim2.new(1, -70, 0, 70))
	end)
end

local function exitMap()
	if not inMap then return end
	inMap = false
	ContextActionService:UnbindAction("ToggleFlashlight")
	ContextActionService:UnbindAction("ExitMap")
	ContextActionService:UnbindAction("Sprint")
	pcall(function() RunService:UnbindFromRenderStep("MapSprint") end)
	sprintHeld = false
	local hh = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hh and baseSpeed and hh.WalkSpeed == RUN_SPEED then hh.WalkSpeed = baseSpeed end
	stamGui = nil
	stopAmbience()
	if breathSnd then breathSnd:Destroy(); breathSnd = nil end
	breathLevel = 0
	pcall(function() RunService:UnbindFromRenderStep("MapFlashlight") end)
	if flashPart then flashPart:Destroy() flashPart = nil flashLight = nil end
	flashExtra = {}
	if hud then hud:Destroy() hud = nil end
	CameraFX.stop()

	if saved then
		Lighting.Ambient = saved.Ambient
		Lighting.OutdoorAmbient = saved.OutdoorAmbient
		Lighting.Brightness = saved.Brightness
		Lighting.ExposureCompensation = saved.ExposureCompensation
		local dof = Lighting:FindFirstChild("LobbyDOF")
		if dof and saved.dof ~= nil then dof.Enabled = saved.dof end
		saved = nil
	end
	player.CameraMode = Enum.CameraMode.Classic
	local music = SoundService:FindFirstChild("LobbyMusic")
	if music and not ServerMode.isMatch() then
		if not music.IsPlaying then music:Resume() end

	end
end

MapEvent.OnClientEvent:Connect(function(action, mapId)
	if action == "Enter" then
		enterMap(mapId)
	elseif action == "Exit" then
		exitMap()
	end
end)

-- sécurité : si l'attribut disparaît sans message, on remet tout en ordre
player:GetAttributeChangedSignal("InMap"):Connect(function()
	if player:GetAttribute("InMap") == nil and inMap then
		exitMap()
	end
end)

-- ===== ecran de chargement (cassette VHS) quand on rejoint une map =====
local LoadingScreen = require(game:GetService("ReplicatedFirst"):WaitForChild("LoadingScreen"))
local function loadingInfo()
	local id = player:GetAttribute("PendingMap") or MapConfig.Default
	local map = MapConfig.get(id)
	local l = lang()
	return { lang = l, mapName = map and string.upper((map.names and map.names[l]) or map.name or "") or "" }
end
player:GetAttributeChangedSignal("InMap"):Connect(function()
	if player:GetAttribute("InMap") ~= nil and not LoadingScreen.get() then
		LoadingScreen.show(loadingInfo())
		task.spawn(LoadingScreen.finish, 4)
	end
end)
local Notify = Remotes:FindFirstChild("Notify")
if Notify then
	Notify.OnClientEvent:Connect(function(_, key)
		if key == "n_teleporting" then
			local g = LoadingScreen.show(loadingInfo())
			pcall(function() game:GetService("TeleportService"):SetTeleportGui(g) end)
		elseif key == "n_map_error" and LoadingScreen.get() and player:GetAttribute("InMap") == nil then
			task.spawn(LoadingScreen.hide)
		end
	end)
end
