-- Intro de l'episode 1 (Catacombes) : nuit du 2 au 3 novembre 1998, dans ta chambre.
-- Un SMS, puis un appel d'un pote (voix de synthese filtree comme un haut-parleur de portable),
-- tu prends le camescope... et le camescope s'allume dans le tunnel de la Petite Ceinture.
-- La chambre (ReplicatedStorage.Intro.Bedroom, faite dans Blender) est clonee localement, loin de la map.
-- Pendant l'intro : attribut local "Intro" = true (les autres scripts attendent qu'il retombe).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")
local RS = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local ORIGIN = Vector3.new(0, 1500, -3000)           -- ou on pose la chambre (hors de toute map)
local FRIEND_FALLBACK = "Karim"

local function fr()
	local l = player:GetAttribute("Lang") or (string.sub(player.LocaleId, 1, 2) == "fr" and "fr" or "en")
	return l == "fr"
end

local TXT = {
	fr = {
		where = "Paris 14e — nuit du 2 au 3 novembre 1998",
		sms = "T'ES REVEILLE ?\nRAPPELLE MOI\nC URGENT",
		call = "APPEL\n%s",
		lines = {
			{ "Allô ? … Ouais, ouais, c'est moi. Désolé, je sais quelle heure il est.", 0.0 },
			{ "Écoute. Léa a trouvé l'entrée. Le trou dans le tunnel de la Petite Ceinture, celui dont tout le monde parle.", 4.7 },
			{ "Il paraît qu'ils vont le murer la semaine prochaine. Si on y va pas cette nuit, c'est fini.", 10.45 },
			{ "Prends le caméscope. Et des piles. On se retrouve au pont, rue d'Alésia, à une heure et demie.", 14.5 },
			{ "… Et dis rien à personne, d'accord ?", 19.15 },
		},
		callId = "CALL_FR", callLen = 21.0,
		place = "Ancienne voie de la Petite Ceinture — 02:47",
		skip = "Maintenir pour passer", storyName = "Histoire I : Les Catacombes", tunnelName = "Petite Ceinture, 02h47",
	},
	en = {
		where = "Paris, 14th arrondissement — night of November 2, 1998",
		sms = "U AWAKE?\nCALL ME BACK\nITS URGENT",
		call = "CALLING\n%s",
		lines = {
			{ "Hello? … Yeah, yeah, it's me. Sorry, I know what time it is.", 0.0 },
			{ "Listen. Léa found the way in. The hole in the old railway tunnel, the one everybody's talking about.", 5.4 },
			{ "They're bricking it up next week. If we don't go tonight, it's over.", 12.15 },
			{ "Bring the camcorder. And batteries. Meet us at the bridge on Rue d'Alésia, half past one.", 16.55 },
			{ "… And don't tell anyone, okay?", 22.15 },
		},
		callId = "CALL_EN", callLen = 24.5,
		place = "Old Petite Ceinture railway — 2:47 AM",
		skip = "Hold to skip", storyName = "Story I: The Catacombs", tunnelName = "Petite Ceinture, 2:47 AM",
	},
}
local function T(k) return TXT[fr() and "fr" or "en"][k] end

local SND = {
	rain = 9112857056, tick = 8966275754, buzz = 121031853982816, beep = 9113941308,
	door = 9114748697, motor = 9114216526,
}

---------------------------------------------------------------- outils
local function snd(id, vol, looped, speed)
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = vol or 0.5; s.Looped = looped or false
	s.PlaybackSpeed = speed or 1; s.Parent = SoundService; s:Play(); return s
end
local function fade(s, t, v)
	local tw = TweenService:Create(s, TweenInfo.new(t), { Volume = v or 0 }); tw:Play()
	if (v or 0) == 0 then tw.Completed:Once(function() s:Destroy() end) end
end
local function ease(a, b, t) t = math.clamp(t, 0, 1); t = t * t * (3 - 2 * t); return a:Lerp(b, t) end

---------------------------------------------------------------- etat
local gui, black, caption, sub, skipLbl, skipBar
local room, cam, playing, skipped = nil, nil, false, false
local shot = CFrame.new()                 -- plan courant (la camera le suit, avec un leger souffle)
local hidden = {}
local savedExposure
local phoneGui, phoneTxt, phoneLight

local function hideOthers()
	for _, g in ipairs(player.PlayerGui:GetChildren()) do
		if g:IsA("ScreenGui") and g ~= gui and g.Enabled then hidden[g] = true; g.Enabled = false end
	end
end

local function buildGui()
	gui = Instance.new("ScreenGui"); gui.Name = "IntroCinematic"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 300
	black = Instance.new("Frame"); black.Size = UDim2.fromScale(1, 1); black.BackgroundColor3 = Color3.new(0, 0, 0); black.BorderSizePixel = 0; black.Parent = gui
	-- bandes cinema
	for _, y in ipairs({ 0, 1 }) do
		local b = Instance.new("Frame"); b.AnchorPoint = Vector2.new(0, y); b.Position = UDim2.fromScale(0, y); b.Size = UDim2.new(1, 0, 0.1, 0)
		b.BackgroundColor3 = Color3.new(0, 0, 0); b.BorderSizePixel = 0; b.ZIndex = 2; b.Parent = gui
	end
	caption = Instance.new("TextLabel"); caption.BackgroundTransparency = 1; caption.Position = UDim2.new(0, 60, 0.9, -70); caption.Size = UDim2.new(1, -120, 0, 40)
	caption.TextXAlignment = Enum.TextXAlignment.Left; caption.Font = Enum.Font.Code; caption.TextSize = 22; caption.TextColor3 = Color3.fromRGB(225, 222, 210)
	caption.Text = ""; caption.ZIndex = 5; caption.Parent = gui
	sub = Instance.new("TextLabel"); sub.BackgroundTransparency = 1; sub.AnchorPoint = Vector2.new(0.5, 1); sub.Position = UDim2.new(0.5, 0, 0.9, -12); sub.Size = UDim2.new(0.8, 0, 0, 60)
	sub.Font = Enum.Font.SourceSans; sub.TextSize = 26; sub.TextWrapped = true; sub.TextColor3 = Color3.fromRGB(240, 238, 230); sub.TextStrokeTransparency = 0.5
	sub.Text = ""; sub.ZIndex = 5; sub.Parent = gui
	skipLbl = Instance.new("TextLabel"); skipLbl.BackgroundTransparency = 1; skipLbl.AnchorPoint = Vector2.new(1, 0); skipLbl.Position = UDim2.new(1, -30, 0.1, 14)
	skipLbl.Size = UDim2.fromOffset(260, 22); skipLbl.TextXAlignment = Enum.TextXAlignment.Right; skipLbl.Font = Enum.Font.Code; skipLbl.TextSize = 16
	skipLbl.TextColor3 = Color3.fromRGB(200, 200, 200); skipLbl.TextTransparency = 0.4; skipLbl.Text = T("skip") .. "  [ESPACE]"; skipLbl.ZIndex = 6; skipLbl.Parent = gui
	if not fr() then skipLbl.Text = T("skip") .. "  [SPACE]" end
	if UIS.TouchEnabled then skipLbl.Text = T("skip") end
	skipBar = Instance.new("Frame"); skipBar.AnchorPoint = Vector2.new(1, 0); skipBar.Position = UDim2.new(1, -30, 0.1, 38); skipBar.Size = UDim2.fromOffset(0, 2)
	skipBar.BackgroundColor3 = Color3.fromRGB(230, 230, 230); skipBar.BorderSizePixel = 0; skipBar.ZIndex = 6; skipBar.Parent = gui
	gui.Parent = player.PlayerGui
end

local function typeText(lbl, text, speed)
	lbl.Text = text; lbl.MaxVisibleGraphemes = 0; lbl.TextTransparency = 0
	for i = 1, utf8.len(text) or #text do
		if skipped then lbl.MaxVisibleGraphemes = -1 return end
		lbl.MaxVisibleGraphemes = i; task.wait(speed or 0.035)
	end
end
local touches = 0
UIS.TouchStarted:Connect(function() touches += 1 end)
UIS.TouchEnded:Connect(function() touches = math.max(0, touches - 1) end)
local function W(t) local t0 = os.clock(); while os.clock() - t0 < t and not skipped do task.wait() end end
local function blackTo(a, t) TweenService:Create(black, TweenInfo.new(t), { BackgroundTransparency = a }):Play() end

---------------------------------------------------------------- la chambre
local function P(name) return room:GetAttribute(name) + ORIGIN end
local function camAt(name, back)
	local p, t = P(name), P(name .. "_T")
	if back then p = p + (p - t).Unit * back end
	return CFrame.lookAt(p, t)
end

local function screenGui(part, face, ppS)
	local g = Instance.new("SurfaceGui"); g.Face = face; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = ppS
	g.LightInfluence = 0; g.Brightness = 1.4; g.Parent = part
	return g
end

local function buildRoom()
	room = RS.Intro.Bedroom:Clone()
	room:PivotTo(room:GetPivot() + ORIGIN)
	for _, p in ipairs(room:GetDescendants()) do if p:IsA("BasePart") then p.CastShadow = true; p.CanQuery = true end end -- CanQuery : la mise au point du camescope accroche le decor
	-- ecran cathodique : economiseur d'ecran (etoiles), lumiere bleutee sur le bureau
	local crt = room.SCR_CRT; crt.Transparency = 0; crt.Color = Color3.new(0, 0, 0); crt.Material = Enum.Material.SmoothPlastic
	local g = screenGui(crt, Enum.NormalId.Front, 300)
	local bg = Instance.new("Frame"); bg.Size = UDim2.fromScale(1, 1); bg.BackgroundColor3 = Color3.fromRGB(4, 6, 14); bg.BorderSizePixel = 0; bg.Parent = g
	local stars = {}
	for i = 1, 70 do
		local s = Instance.new("Frame"); s.BorderSizePixel = 0; s.BackgroundColor3 = Color3.fromRGB(230, 235, 255); s.AnchorPoint = Vector2.new(0.5, 0.5); s.Parent = bg
		stars[i] = { f = s, a = math.random() * math.pi * 2, r = math.random() }
	end
	local scan = Instance.new("UIGradient"); scan.Rotation = 90; scan.Parent = bg
	local pl = Instance.new("SurfaceLight"); pl.Face = Enum.NormalId.Front; pl.Color = Color3.fromRGB(140, 160, 255); pl.Brightness = 0.6; pl.Range = 7; pl.Angle = 80; pl.Parent = crt
	-- radio-reveil
	local clk = room.SCR_CLOCK; clk.Transparency = 1
	local cg = screenGui(clk, Enum.NormalId.Front, 400)
	local ct = Instance.new("TextLabel"); ct.Size = UDim2.fromScale(1, 1); ct.BackgroundTransparency = 1; ct.Font = Enum.Font.Code; ct.TextScaled = true
	ct.TextColor3 = Color3.fromRGB(255, 40, 25); ct.Text = "01:08"; ct.Parent = cg
	local cl = Instance.new("PointLight"); cl.Color = Color3.fromRGB(255, 40, 20); cl.Brightness = 0.25; cl.Range = 2.5; cl.Parent = clk
	-- telephone : ecran LCD vert (eteint au debut)
	local ph = room.SCR_PHONE; ph.Transparency = 1
	ph.Size = Vector3.new(0.104, 0.001, 0.09)
	ph.CFrame = CFrame.new(ph.Position) * CFrame.Angles(0, math.rad(room:GetAttribute("PhoneYaw") or 14), 0)
	phoneGui = screenGui(ph, Enum.NormalId.Top, 2000); phoneGui.Brightness = 0.9
	local lcd = Instance.new("Frame"); lcd.Size = UDim2.fromScale(1, 1); lcd.BackgroundColor3 = Color3.fromRGB(60, 74, 50); lcd.BorderSizePixel = 0; lcd.Parent = phoneGui
	phoneTxt = Instance.new("TextLabel"); phoneTxt.Size = UDim2.new(1, -12, 1, -10); phoneTxt.Position = UDim2.fromOffset(6, 5); phoneTxt.BackgroundTransparency = 1
	phoneTxt.FontFace = Font.new("rbxasset://fonts/families/PressStart2P.json"); phoneTxt.TextSize = 13; phoneTxt.TextWrapped = true
	phoneTxt.TextXAlignment = Enum.TextXAlignment.Left; phoneTxt.TextYAlignment = Enum.TextYAlignment.Top; phoneTxt.TextColor3 = Color3.fromRGB(16, 22, 12); phoneTxt.Text = ""
	phoneTxt.Parent = lcd
	phoneLight = Instance.new("PointLight"); phoneLight.Color = Color3.fromRGB(140, 255, 120); phoneLight.Brightness = 0; phoneLight.Range = 1.6; phoneLight.Parent = ph
	-- lampe de bureau
	local lamp = Instance.new("Part"); lamp.Anchored = true; lamp.CanCollide = false; lamp.CanQuery = false; lamp.Transparency = 1; lamp.Size = Vector3.one * 0.1
	lamp.CFrame = CFrame.lookAt(P("LGT_LAMP"), ORIGIN + Vector3.new(0.2, 2.7, 3.0)); lamp.Parent = room
	local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Color = Color3.fromRGB(255, 196, 140); sl.Brightness = 5; sl.Range = 16; sl.Angle = 110; sl.Shadows = true; sl.Parent = lamp
	local fill = Instance.new("PointLight"); fill.Color = Color3.fromRGB(255, 190, 140); fill.Brightness = 0.7; fill.Range = 20; fill.Shadows = false; fill.Parent = lamp
	-- reverbere dehors (sodium) + pluie qui tombe dans sa lumiere
	local st = Instance.new("Part"); st.Anchored = true; st.CanCollide = false; st.CanQuery = false; st.Transparency = 1; st.Size = Vector3.new(4, 0.2, 2)
	st.CFrame = CFrame.lookAt(P("LGT_STREET"), P("CAM_A")); st.Parent = room
	local sp = Instance.new("SpotLight"); sp.Face = Enum.NormalId.Front; sp.Color = Color3.fromRGB(255, 150, 60); sp.Brightness = 1.6; sp.Range = 22; sp.Angle = 40; sp.Shadows = true; sp.Parent = st
	local rain = Instance.new("ParticleEmitter"); rain.Texture = "rbxasset://textures/particles/sparkles_main.dds"; rain.Rate = 160
	rain.Lifetime = NumberRange.new(0.5, 0.8); rain.Speed = NumberRange.new(30, 38); rain.EmissionDirection = Enum.NormalId.Bottom; rain.SpreadAngle = Vector2.new(3, 3)
	rain.Size = NumberSequence.new(0.05); rain.Transparency = NumberSequence.new(0.55); rain.LightEmission = 0.4; rain.Color = ColorSequence.new(Color3.fromRGB(255, 190, 130))
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel; rain.Squash = NumberSequence.new(-3)
	local rp = Instance.new("Part"); rp.Anchored = true; rp.CanCollide = false; rp.CanQuery = false; rp.Transparency = 1; rp.Size = Vector3.new(6, 0.2, 3)
	rp.Position = P("LGT_STREET") + Vector3.new(0, 2, -2.5); rp.Parent = room; rain.Parent = rp
	room.Parent = workspace
	-- animation de l'economiseur
	RunService:BindToRenderStep("IntroCRT", Enum.RenderPriority.Last.Value, function(dt)
		for _, s in ipairs(stars) do
			s.r += dt * (0.12 + s.r * 0.9)
			if s.r > 1.2 then s.r = 0.02; s.a = math.random() * math.pi * 2 end
			s.f.Position = UDim2.fromScale(0.5 + math.cos(s.a) * s.r * 0.55, 0.5 + math.sin(s.a) * s.r * 0.55)
			local px = 1 + s.r * 4; s.f.Size = UDim2.fromOffset(px, px); s.f.BackgroundTransparency = math.clamp(1 - s.r * 2, 0, 0.9)
		end
	end)
end

---------------------------------------------------------------- voix : enregistrements ElevenLabs (deja filtres comme un haut-parleur de portable)
local CALL = { CALL_FR = 70606291523377, CALL_EN = 108152439396657 }

---------------------------------------------------------------- ecrans de chargement (cassette VHS) : avant l'histoire, puis avant le tunnel
local LS = require(game:GetService("ReplicatedFirst"):WaitForChild("LoadingScreen"))
local CP = game:GetService("ContentProvider")
local function loading(name, preload, minT, streamAt)
	-- une cassette deja a l'ecran (arrivee par teleportation) : on attend qu'elle se ferme
	if LS.get() then
		local t = os.clock()
		while LS.get() and os.clock() - t < 30 do task.wait(0.1) end
		return
	end
	local lang = (string.sub(player.LocaleId, 1, 2) == "fr") and "fr" or "en"
	LS.show({ lang = lang, mapName = name }); LS.setName(name)
	local t0 = os.clock()
	local done = false
	task.spawn(function()
		if streamAt then pcall(function() player:RequestStreamAroundAsync(streamAt, 8) end) end
		if preload and #preload > 0 then pcall(function() CP:PreloadAsync(preload) end) end
		done = true
	end)
	while (not done or os.clock() - t0 < minT) and os.clock() - t0 < 20 do
		LS.setProgress(math.min(0.95, (os.clock() - t0) / minT * (done and 1 or 0.85)))
		task.wait(0.1)
	end
	LS.setProgress(1)
	LS.hide()
end

---------------------------------------------------------------- fin / nettoyage
local function finish()
	if not playing then return end
	playing = false
	pcall(function() RunService:UnbindFromRenderStep("IntroCam") end)
	pcall(function() RunService:UnbindFromRenderStep("IntroCRT") end)
	pcall(function() RunService:UnbindFromRenderStep("IntroSkip") end)
	for _, s in ipairs(SoundService:GetChildren()) do if s:GetAttribute("Intro") then s:Destroy() end end
	if room then room:Destroy(); room = nil end
	local c = player.Character; local hrp = c and c:FindFirstChild("HumanoidRootPart")
	if hrp then hrp.Anchored = false end
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	local hum = c and c:FindFirstChildOfClass("Humanoid"); if hum then camera.CameraSubject = hum end
	for g in pairs(hidden) do if g.Parent then g.Enabled = true end end
	hidden = {}
	if savedExposure then game.Lighting.ExposureCompensation = savedExposure; savedExposure = nil end
	-- chargement avant d'apparaitre dans le tunnel (on reste dans le noir pendant ce temps)
	local mapNow = player:GetAttribute("InMap")
	if mapNow ~= nil and hrp then
		local f = workspace:FindFirstChild("ActiveMaps")
		local map = f and f:FindFirstChild("Map_" .. tostring(mapNow))
		local tun = map and map:FindFirstChild("Tunnel")
		pcall(loading, T("tunnelName"), tun and { tun } or {}, 3, hrp.Position)
	end
	player:SetAttribute("Intro", nil)
	-- le camescope s'allume : neige puis image
	if gui then
		black.BackgroundTransparency = 0; sub.Text = ""; caption.Text = ""; skipLbl.Visible = false; skipBar.Visible = false
		local s = snd(SND.motor, 0.6); s:SetAttribute("Intro", true)
		for i = 1, 10 do black.BackgroundColor3 = Color3.fromHSV(0, 0, math.random() * 0.35); task.wait(0.04) end
		black.BackgroundColor3 = Color3.new(0, 0, 0)
		local tw = TweenService:Create(black, TweenInfo.new(0.6), { BackgroundTransparency = 1 }); tw:Play(); tw.Completed:Wait()
		gui:Destroy(); gui = nil
	end
end

---------------------------------------------------------------- la scene
local function friendName()
	local mine = player:GetAttribute("InMap")
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p:GetAttribute("InMap") == mine then return string.upper(p.DisplayName) end
	end
	return string.upper(FRIEND_FALLBACK)
end

local function run()
	playing = true; skipped = false
	player:SetAttribute("Intro", true)
	buildGui(); hideOthers()
	local c = player.Character or player.CharacterAdded:Wait()
	local hrp = c:WaitForChild("HumanoidRootPart"); hrp.Anchored = true
	buildRoom()
	cam = workspace.CurrentCamera
	cam.CameraType = Enum.CameraType.Scriptable
	shot = camAt("CAM_A", 0.6)
	local t0 = os.clock()
	RunService:BindToRenderStep("IntroCam", Enum.RenderPriority.Camera.Value, function()
		local t = os.clock() - t0
		local br = CFrame.Angles(math.noise(t * 0.3, 1) * 0.012, math.noise(t * 0.25, 7) * 0.016, 0) -- respiration, camera tenue
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = shot * br
		-- les autres interfaces (cassettes, etc.) restent cachees pendant l'intro
		for _, g in ipairs(player.PlayerGui:GetChildren()) do
			if g:IsA("ScreenGui") and g ~= gui and g.Enabled then hidden[g] = true; g.Enabled = false end
		end
	end)
	-- passer : maintenir espace / toucher l'ecran 1 s
	local hold = 0
	RunService:BindToRenderStep("IntroSkip", Enum.RenderPriority.Input.Value, function(dt)
		local down = UIS:IsKeyDown(Enum.KeyCode.Space) or UIS:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA) or touches > 0
		hold = down and hold + dt or math.max(0, hold - dt * 2)
		skipBar.Size = UDim2.fromOffset(260 * math.clamp(hold, 0, 1), 2)
		if hold >= 1 then skipped = true end
	end)

	SoundService.AmbientReverb = Enum.ReverbType.Room
	savedExposure = game.Lighting.ExposureCompensation; game.Lighting.ExposureCompensation = 0.7
	local rain = snd(SND.rain, 0, true); rain:SetAttribute("Intro", true); fade(rain, 3, 0.45)
	local tick = snd(SND.tick, 0.12, true); tick:SetAttribute("Intro", true)
	W(1)
	typeText(caption, T("where"), 0.04)
	W(1.5)
	-- 1. la chambre : lent travelling vers le bureau
	blackTo(1, 2.5)
	local a0, a1 = camAt("CAM_A", 0.6), camAt("CAM_A", -0.4)
	local t1 = os.clock()
	task.spawn(function() while playing and os.clock() - t1 < 7 do shot = ease(a0, a1, (os.clock() - t1) / 7); task.wait() end end)
	W(2.5); TweenService:Create(caption, TweenInfo.new(1.5), { TextTransparency = 1 }):Play()
	W(2)
	-- 2. le portable vibre
	local function buzz(n)
		for i = 1, n do
			local b = snd(SND.buzz, 0.7); b:SetAttribute("Intro", true)
			local ph = room and room:FindFirstChild("BR_Phone")
			for k = 1, 8 do if ph then ph.CFrame = ph.CFrame * CFrame.Angles(0, (k % 2 == 0) and 0.02 or -0.02, 0) end task.wait(0.05) end
			W(0.5)
		end
	end
	phoneLight.Brightness = 0.7; phoneGui.Brightness = 1.6
	phoneTxt.Text = fr() and "1 MESSAGE\nRECU" or "1 MESSAGE\nRECEIVED"
	task.spawn(buzz, 2)
	W(1.2)
	local b0, b1 = shot, camAt("CAM_B", 0.15)
	local t2 = os.clock()
	while not skipped and os.clock() - t2 < 1.6 do shot = ease(b0, b1, (os.clock() - t2) / 1.6); task.wait() end
	W(0.8)
	local who = friendName()
	phoneTxt.Text = who .. ":\n"
	local msg = T("sms")
	for i = 1, utf8.len(msg) do
		if skipped then break end
		phoneTxt.Text = who .. ":\n" .. msg:sub(1, utf8.offset(msg, i + 1) - 1)
		if i % 2 == 0 then local k = snd(SND.beep, 0.08, false, 1.4); k:SetAttribute("Intro", true) end
		task.wait(0.06)
	end
	W(2.2)
	-- 3. il appelle
	phoneTxt.Text = string.format(T("call"), who)
	task.spawn(buzz, 3)
	W(2.6)
	local click = snd(SND.beep, 0.25, false, 0.8); click:SetAttribute("Intro", true)
	-- on decroche : regard vers la fenetre sous la pluie pendant l'appel
	local c0, c1 = shot, camAt("CAM_D", 0.5)
	local t3 = os.clock()
	task.spawn(function() while playing and os.clock() - t3 < 14 do shot = ease(c0, c1, (os.clock() - t3) / 3) * CFrame.new(0, 0, -(os.clock() - t3) * 0.02); task.wait() end end)
	fade(rain, 1.5, 0.25)
	W(0.4)
	local call = snd(CALL[T("callId")], 1.1); call:SetAttribute("Intro", true)
	local tc = os.clock()
	local lines = T("lines")
	for i, line in ipairs(lines) do
		if skipped then break end
		W(line[2] - (os.clock() - tc))
		sub.Text = line[1]; sub.TextTransparency = 0
		local nxt = lines[i + 1] and lines[i + 1][2] or T("callLen")
		W(nxt - 0.25 - (os.clock() - tc))
		TweenService:Create(sub, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
	end
	local hang = snd(SND.beep, 0.3, false, 0.6); hang:SetAttribute("Intro", true)
	W(1)
	-- 4. on prend le camescope
	local d0, d1 = shot, camAt("CAM_C", 0.2)
	local t4 = os.clock()
	while not skipped and os.clock() - t4 < 1.8 do shot = ease(d0, d1, (os.clock() - t4) / 1.8); task.wait() end
	W(1.2)
	local cc = room and room:FindFirstChild("BR_Camcorder"); if cc then cc.Transparency = 1 end
	local zip = snd(SND.door, 0.25, false, 1.6); zip:SetAttribute("Intro", true)
	W(0.6)
	blackTo(0, 0.8); fade(rain, 1.5, 0); fade(tick, 1, 0)
	W(1.2)
	local door = snd(SND.door, 0.6, false, 0.85); door:SetAttribute("Intro", true)
	W(1.6)
	caption.TextTransparency = 0
	typeText(caption, T("place"), 0.04)
	W(2)
	finish()
end

---------------------------------------------------------------- declenchement : une fois par entree dans les Catacombes
local lastParty
local function check()
	local id = player:GetAttribute("InMap")
	if id ~= nil and player:GetAttribute("PendingMap") == "map02" and id ~= lastParty and not playing then
		lastParty = id
		player:SetAttribute("Intro", true)   -- les autres scripts attendent la fin de l'intro
		task.wait(0.5)
		-- chargement avant l'histoire (la chambre)
		pcall(loading, T("storyName"), { RS.Intro.Bedroom }, 3.5)
		local ok, err = pcall(run)
		if not ok then warn("[Intro] " .. tostring(err)); skipped = true; finish() end
	elseif id == nil and playing then
		skipped = true; finish()
	end
end
player:GetAttributeChangedSignal("InMap"):Connect(check)
check()
