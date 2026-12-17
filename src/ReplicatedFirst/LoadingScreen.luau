-- LoadingScreen : ecran de chargement facon cassette VHS retrouvee (entree dans une map)
-- show(info) / hide() / setProgress(0..1) ; info = { lang = "fr"/"en", mapName = "...", tape = n }
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local L = {}
local gui, conn, state = nil, nil, nil

local TXT = {
	fr = {
		found = "BANDE RETROUVÉE LE 04 NOV. 1998", rewind = "REMBOBINAGE", play = "LECTURE", evidence = "PIÈCE À CONVICTION N°",
		tips = {
			"Ils entendent vos pas. Marchez doucement.",
			"La lampe torche se coupe avec [F]. Parfois, le noir est plus sûr.",
			"Utilisez la molette pour zoomer comme avec un vrai caméscope.",
			"Si la lumière clignote, ne restez pas dessous.",
			"Personne n'est jamais ressorti du sous-sol.",
			"La caméra voit ce que vos yeux refusent de voir.",
			"Restez groupés. Ce qui vous suit préfère les retardataires.",
		},
	},
	en = {
		found = "TAPE RECOVERED NOV 04 1998", rewind = "REWINDING", play = "PLAY", evidence = "EVIDENCE NO.",
		tips = {
			"They can hear your footsteps. Walk softly.",
			"Toggle the flashlight with [F]. Sometimes the dark is safer.",
			"Use the mouse wheel to zoom like a real camcorder.",
			"If the lights start flickering, don't stay under them.",
			"Nobody ever came back up from the basement.",
			"The camera sees what your eyes refuse to.",
			"Stay together. Whatever follows you prefers stragglers.",
		},
	},
}

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function build(info)
	local lang = (info and info.lang == "fr") and "fr" or "en"
	local T = TXT[lang]
	local mono = Enum.Font.Code
	local g = make("ScreenGui", { Name = "MapLoading", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local root = make("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(4, 5, 6), BorderSizePixel = 0 }, g)
	-- fond : neige VHS + vignette + lignes de balayage
	local snow = make("ImageLabel", { Name = "Snow", BackgroundTransparency = 1, Size = UDim2.new(1, 256, 1, 256), Image = "rbxassetid://137988130041364",
		ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(260, 260), ImageTransparency = 0.78, ZIndex = 1 }, root)
	make("ImageLabel", { Name = "Vignette", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Image = "rbxassetid://114686873701197", ImageTransparency = 0, ZIndex = 2 }, root)
	local band = make("Frame", { Name = "Tracking", BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.9, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 26), ZIndex = 3 }, root)
	make("UIGradient", { Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) }), Rotation = 90 }, band)
	-- incrustation magnetoscope
	local white = Color3.fromRGB(232, 232, 226)
	local mode = make("TextLabel", { Name = "Mode", BackgroundTransparency = 1, Position = UDim2.fromOffset(48, 40), Size = UDim2.fromOffset(420, 34), Font = mono, TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = white, Text = "◀◀ " .. T.rewind, ZIndex = 5, TextStrokeTransparency = 0.7 }, root)
	local counter = make("TextLabel", { Name = "Counter", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -48, 0, 40), Size = UDim2.fromOffset(300, 34), Font = mono, TextSize = 30,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = white, Text = "-0:00:00", ZIndex = 5, TextStrokeTransparency = 0.7 }, root)
	make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -48, 0, 78), Size = UDim2.fromOffset(300, 22), Font = mono, TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(170, 170, 165), Text = "SP  CH 03", ZIndex = 5 }, root)
	-- titre central
	local center = make("Frame", { Name = "Center", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.44), Size = UDim2.fromOffset(900, 220), ZIndex = 5 }, root)
	local label = make("Frame", { Name = "Label", BackgroundColor3 = Color3.fromRGB(214, 208, 190), BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(560, 120), ZIndex = 5, Rotation = -1.2 }, center)
	make("UIStroke", { Color = Color3.fromRGB(30, 28, 24), Thickness = 2, Transparency = 0.3 }, label)
	make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 10), Size = UDim2.new(1, -36, 0, 20), Font = Enum.Font.SpecialElite, TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(150, 30, 26), Text = T.evidence .. string.format("%04d", (info and info.tape) or math.random(100, 9999)), ZIndex = 6 }, label)
	local title = make("TextLabel", { Name = "Title", BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 34), Size = UDim2.new(1, -36, 0, 54), Font = Enum.Font.PermanentMarker, TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(28, 26, 30), Text = "", ZIndex = 6 }, label)
	make("Frame", { BackgroundColor3 = Color3.fromRGB(60, 58, 52), BorderSizePixel = 0, Position = UDim2.new(0, 18, 1, -24), Size = UDim2.new(1, -36, 0, 1), ZIndex = 6 }, label)
	make("TextLabel", { BackgroundTransparency = 1, Position = UDim2.new(0, 18, 1, -22), Size = UDim2.new(1, -36, 0, 18), Font = mono, TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(70, 66, 58), Text = T.found, ZIndex = 6 }, label)
	-- barre de rembobinage
	local barBack = make("Frame", { Name = "Bar", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 168), Size = UDim2.fromOffset(560, 18), ZIndex = 5 }, center)
	make("UIStroke", { Color = white, Thickness = 2, Transparency = 0.2 }, barBack)
	local fill = make("Frame", { Name = "Fill", BackgroundColor3 = white, BorderSizePixel = 0, Position = UDim2.fromOffset(3, 3), Size = UDim2.new(0, 0, 1, -6), ZIndex = 6 }, barBack)
	local pct = make("TextLabel", { Name = "Pct", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(200, 20), Font = mono, TextSize = 18,
		TextColor3 = Color3.fromRGB(190, 190, 185), Text = "0%", ZIndex = 5 }, barBack)
	-- astuce en bas
	local tip = make("TextLabel", { Name = "Tip", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -54), Size = UDim2.new(0.8, 0, 0, 26), Font = mono, TextSize = 20,
		TextColor3 = Color3.fromRGB(200, 200, 194), Text = "", ZIndex = 5, TextWrapped = true }, root)
	local fade = make("Frame", { Name = "Fade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, root)
	return g, { root = root, snow = snow, band = band, mode = mode, counter = counter, title = title, fill = fill, pct = pct, tip = tip, fade = fade, label = label, T = T }, info and info.mapName or ""
end

function L.get() return gui end

function L.show(info, existing)
	if gui then return gui end
	local p, name
	if existing then
		gui = existing
		p = state and state.p
	end
	if not p then
		gui, p, name = build(info)
	end
	state = { p = p, t0 = os.clock(), progress = 0, shown = 0, name = name or "", tipT = 0, tipI = math.random(1, #p.T.tips), closing = false }
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	if conn then conn:Disconnect() end
	conn = RunService.RenderStepped:Connect(function(dt)
		local s = state
		if not s or not gui or not gui.Parent then return end
		local q = s.p
		local t = os.clock() - s.t0
		q.snow.Position = UDim2.fromOffset(-math.random(0, 255), -math.random(0, 255))
		q.snow.ImageTransparency = 0.74 + math.random() * 0.08
		local vh = gui.AbsoluteSize.Y
		q.band.Position = UDim2.fromOffset(0, (t * 140) % (vh + 60) - 30)
		-- titre tape a la machine
		local len = utf8.len(s.name) or #s.name
		local n = math.clamp(math.floor((t - 0.4) * 18), 0, len)
		local cut = (utf8.offset(s.name, n + 1) or (#s.name + 1)) - 1
		q.title.Text = string.sub(s.name, 1, cut) .. ((n < len and math.floor(t * 4) % 2 == 0) and "_" or "")
		-- progression lissee
		s.shown += (s.progress - s.shown) * math.clamp(dt * 3, 0, 1)
		q.fill.Size = UDim2.new(math.clamp(s.shown, 0, 1), -6, 1, -6)
		q.pct.Text = math.floor(s.shown * 100 + 0.5) .. "%"
		local rem = (1 - s.shown) * 5400
		q.counter.Text = string.format("-%d:%02d:%02d", math.floor(rem / 3600), math.floor(rem / 60) % 60, math.floor(rem) % 60)
		if not s.closing then
			q.mode.TextTransparency = (math.floor(t * 2.2) % 2 == 0) and 0 or 0.35
		end
		-- petit sautillement de l'etiquette (image instable)
		local jit = (math.random() < 0.04) and math.random(-6, 6) or 0
		q.label.Position = UDim2.new(0.5, jit, 0, 0)
		-- astuces
		s.tipT -= dt
		if s.tipT <= 0 then
			s.tipT = 5.5
			s.tipI = (s.tipI % #q.T.tips) + 1
			q.tip.Text = q.T.tips[s.tipI]
		end
	end)
	return gui
end

function L.setProgress(v)
	if state then state.progress = math.max(state.progress, math.clamp(v, 0, 1)) end
end

function L.setName(name)
	if state and name and name ~= "" then state.name = string.upper(name) end
end

-- fin : la bande passe en LECTURE, coupure "glitch" puis fondu
function L.hide()
	if not state or state.closing then return end
	local s = state
	s.closing = true
	s.progress = 1
	task.wait(0.5)
	if not gui then return end
	s.p.mode.Text = "▶ " .. s.p.T.play
	s.p.mode.TextTransparency = 0
	task.wait(0.7)
	for _ = 1, 6 do
		if not gui then return end
		s.p.root.Position = UDim2.fromOffset(math.random(-30, 30), math.random(-4, 4))
		s.p.snow.ImageTransparency = 0.3
		task.wait(0.04)
	end
	s.p.root.Position = UDim2.fromOffset(0, 0)
	local tw = TweenService:Create(s.p.root, TweenInfo.new(0.6), { BackgroundTransparency = 1 })
	for _, d in ipairs(s.p.root:GetDescendants()) do
		if d:IsA("TextLabel") then TweenService:Create(d, TweenInfo.new(0.5), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		elseif d:IsA("ImageLabel") then TweenService:Create(d, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()
		elseif d:IsA("Frame") and d.Name ~= "Fade" then TweenService:Create(d, TweenInfo.new(0.6), { BackgroundTransparency = 1 }):Play()
		elseif d:IsA("UIStroke") then TweenService:Create(d, TweenInfo.new(0.5), { Transparency = 1 }):Play() end
	end
	tw:Play()
	tw.Completed:Wait()
	if conn then conn:Disconnect(); conn = nil end
	if gui then gui:Destroy() end
	gui, state = nil, nil
end

-- attend que le joueur soit dans la map et que les textures principales soient chargees, puis ferme
function L.finish(minTime)
	if not state or state.finishing then return end
	local s = state
	s.finishing = true
	local player = Players.LocalPlayer
	local CP = game:GetService("ContentProvider")
	local deadline = os.clock() + 25
	if not game:IsLoaded() then
		while not game:IsLoaded() and os.clock() < deadline do
			L.setProgress(0.25 * (1 - math.clamp(CP.RequestQueueSize / 200, 0, 1)))
			task.wait(0.1)
		end
	end
	L.setProgress(0.25)
	while player:GetAttribute("InMap") == nil and os.clock() < deadline do task.wait(0.1) end
	while not (player.Character and player.Character:FindFirstChild("HumanoidRootPart")) and os.clock() < deadline do task.wait(0.1) end
	L.setProgress(0.4)
	-- nom de la map
	pcall(function()
		local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared", 5)
		local MapConfig = require(Shared:WaitForChild("MapConfig"))
		local am = workspace:FindFirstChild("ActiveMaps")
		local id = player:GetAttribute("PendingMap") or MapConfig.Default
		local map = MapConfig.get(id)
		if map then
			local lang = player:GetAttribute("Lang") or ((string.sub(player.LocaleId, 1, 2) == "fr") and "fr" or "en")
			L.setName((map.names and map.names[lang]) or map.name)
		end
	end)
	-- streaming autour du joueur
	pcall(function()
		if workspace.StreamingEnabled then player:RequestStreamAroundAsync(player.Character.HumanoidRootPart.Position, 8) end
	end)
	L.setProgress(0.5)
	-- textures et sons
	local list, seen = {}, {}
	local function addI(i) if i and not seen[i] then seen[i] = true; list[#list + 1] = i end end
	for _, mv in ipairs(game:GetService("MaterialService"):GetDescendants()) do
		if mv:IsA("MaterialVariant") and string.sub(mv.Name, 1, 4) == "COC_" then addI(mv) end
	end
	local am = workspace:FindFirstChild("ActiveMaps")
	local tex = {}
	if am then
		for _, d in ipairs(am:GetDescendants()) do
			if d:IsA("Decal") and not tex[d.Texture] then tex[d.Texture] = true; addI(d) end
		end
	end
	local snd = game:GetService("SoundService"):FindFirstChild("MapFootsteps")
	if snd then addI(snd) end
	local total, done = math.max(#list, 1), 0
	local co = coroutine.wrap(function()
		pcall(function()
			CP:PreloadAsync(list, function() done += 1; L.setProgress(0.5 + 0.45 * done / total) end)
		end)
		done = total
	end)
	co()
	while done < total and os.clock() < deadline do task.wait(0.1) end
	while os.clock() - s.t0 < (minTime or 4) do task.wait(0.1) end
	L.setProgress(1)
	task.wait(0.6)
	L.hide()
end

return L