-- LobbyUI : interface du lobby de Caught on Camera
-- Langue automatique : français si la langue Roblox du joueur est le français, anglais sinon.
-- Toute l'interface est construite en code (rien à créer dans StarterGui).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TextChatService = game:GetService("TextChatService")
local ContentProvider = game:GetService("ContentProvider")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera

local Shared = ReplicatedStorage:WaitForChild("Shared")
if require(Shared:WaitForChild("ServerMode")).isMatch() then return end -- pas de lobby dans un serveur de partie
local Locale = require(Shared:WaitForChild("Locale"))
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local Graphics = require(Shared:WaitForChild("GraphicsPresets"))

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local PartyRequest = Remotes:WaitForChild("PartyRequest")
local PartyUpdate = Remotes:WaitForChild("PartyUpdate")
local Notify = Remotes:WaitForChild("Notify")
local GetSettings = Remotes:WaitForChild("GetSettings")
local SaveSettings = Remotes:WaitForChild("SaveSettings")

---------------------------------------------------------------------
-- Réglages du joueur
---------------------------------------------------------------------

local settings = {
	lang = Locale.detect(player.LocaleId),
	quality = Graphics.defaultLevel(),
	autoQuality = true,
	sfx = true,
	musicOn = true,
}

local function T(key, ...)
	return Locale.t(settings.lang, key, ...)
end

player:SetAttribute("Lang", settings.lang)
player:SetAttribute("Quality", settings.quality)

local saveQueued = false
local function saveSettings()
	if saveQueued then
		return
	end
	saveQueued = true
	task.delay(1, function()
		saveQueued = false
		SaveSettings:FireServer({
			lang = settings.lang,
			quality = settings.quality,
			autoQuality = settings.autoQuality,
			sfx = settings.sfx,
			musicOn = settings.musicOn,
		})
	end)
end

---------------------------------------------------------------------
-- Style + utilitaires
---------------------------------------------------------------------

local C = {
	panel = Color3.fromRGB(18, 18, 22),
	panel2 = Color3.fromRGB(32, 32, 38),
	red = Color3.fromRGB(185, 28, 28),
	titleRed = Color3.fromRGB(215, 45, 45),
	text = Color3.fromRGB(236, 236, 236),
	dim = Color3.fromRGB(150, 150, 160),
	green = Color3.fromRGB(80, 200, 100),
	gold = Color3.fromRGB(230, 190, 70),
	blue = Color3.fromRGB(100, 165, 255),
	off = Color3.fromRGB(62, 62, 70),
}
local DIFF_COLOR = { easy = C.green, medium = C.gold, hard = Color3.fromRGB(235, 80, 80) }
local VIS_COLOR = { public = C.green, friends = C.blue, private = C.gold }
local VIS_ORDER = { "public", "friends", "private" }

local function tween(obj, time, props, style, dir)
	local tw = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function merge(a, b)
	for k, v in pairs(b or {}) do
		a[k] = v
	end
	return a
end

local function new(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		inst[k] = v
	end
	inst.Parent = parent
	return inst
end

local function corner(parent, radius)
	return new("UICorner", { CornerRadius = UDim.new(0, radius or 8) }, parent)
end

local function label(parent, text, props)
	return new("TextLabel", merge({
		BackgroundTransparency = 1,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 16,
		TextColor3 = C.text,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, props), parent)
end

-- UIScale partagés : l'interface s'adapte à la taille de l'écran (PC, téléphone, tablette)
local scales = {}
local function addScale(parent)
	local s = new("UIScale", {}, parent)
	table.insert(scales, s)
	return s
end
local function updateScale()
	local v = camera.ViewportSize
	local s = math.clamp(math.min(v.X / 1280, v.Y / 720), 0.6, 1.3)
	for _, sc in ipairs(scales) do
		sc.Scale = s
	end
end

---------------------------------------------------------------------
-- Son des boutons (discret)
---------------------------------------------------------------------

local clickTemplate = SoundService:FindFirstChild("UiClick")
if clickTemplate then
	task.spawn(function()
		pcall(function()
			ContentProvider:PreloadAsync({ clickTemplate })
		end)
	end)
end

local function playClick()
	if not settings.sfx or not clickTemplate then
		return
	end
	local s = clickTemplate:Clone()
	s.Volume = 0.2
	s.PlaybackSpeed = 0.96 + math.random() * 0.1
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 2)
end

---------------------------------------------------------------------
-- Composants (boutons, sélecteurs, interrupteurs)
---------------------------------------------------------------------

local function makeButton(parent, text, props, onClick, opts)
	opts = opts or {}
	local btn = new("TextButton", merge({
		Size = UDim2.new(1, 0, 0, 50),
		BackgroundColor3 = C.panel2,
		AutoButtonColor = false,
		Text = text,
		Font = Enum.Font.GothamBold,
		TextSize = 17,
		TextColor3 = C.text,
		BorderSizePixel = 0,
		Selectable = false,
	}, props), parent)
	corner(btn, 8)
	local scale = nil
	if not opts.noScale then
		scale = new("UIScale", { Scale = 1 }, btn)
	end
	local base = btn.BackgroundColor3
	local hover = base:Lerp(Color3.new(1, 1, 1), 0.16)

	btn.MouseEnter:Connect(function()
		tween(btn, 0.12, { BackgroundColor3 = hover })
		if scale then tween(scale, 0.12, { Scale = 1.03 }) end
	end)
	btn.MouseLeave:Connect(function()
		tween(btn, 0.12, { BackgroundColor3 = base })
		if scale then tween(scale, 0.12, { Scale = 1 }) end
	end)
	btn.MouseButton1Down:Connect(function()
		if scale then tween(scale, 0.06, { Scale = 0.97 }) end
	end)
	btn.MouseButton1Up:Connect(function()
		if scale then tween(scale, 0.1, { Scale = 1.03 }) end
	end)

	local last = 0
	btn.Activated:Connect(function()
		local now = os.clock()
		if now - last < 0.12 then
			return
		end
		last = now
		playClick()
		onClick()
	end)
	return btn
end

-- ligne étiquetée (fond gris arrondi)
local function row(parent, order, text, height, labelWidth)
	local f = new("Frame", {
		Size = UDim2.new(1, 0, 0, height or 52),
		BackgroundColor3 = C.panel2,
		BorderSizePixel = 0,
		LayoutOrder = order,
	}, parent)
	corner(f, 8)
	label(f, text, {
		Position = UDim2.fromOffset(14, 0),
		Size = labelWidth or UDim2.new(0.5, 0, 1, 0),
		TextSize = 15,
	})
	return f
end

-- sélecteur [-] n [+] : onChange reçoit la valeur proposée, c'est l'appelant qui appelle .set
local function stepper(rowFrame, min, max, onChange)
	local holder = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(132, 34),
	}, rowFrame)
	local api = { value = min }
	local valueLabel = label(holder, tostring(min), {
		Position = UDim2.fromOffset(38, 0),
		Size = UDim2.fromOffset(56, 34),
		Font = Enum.Font.GothamBold,
		TextSize = 20,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	makeButton(holder, "-", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(0, 0), TextSize = 22, BackgroundColor3 = C.off }, function()
		if api.value > min then onChange(api.value - 1) end
	end, { noScale = true })
	makeButton(holder, "+", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(98, 0), TextSize = 22, BackgroundColor3 = C.off }, function()
		if api.value < max then onChange(api.value + 1) end
	end, { noScale = true })
	function api.set(v)
		api.value = v
		valueLabel.Text = tostring(v)
	end
	return api
end

-- interrupteur animé : onChange reçoit la valeur proposée, c'est l'appelant qui appelle .set
local function toggle(rowFrame, onChange)
	local track = new("TextButton", {
		AutoButtonColor = false,
		Text = "",
		Selectable = false,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -14, 0.5, 0),
		Size = UDim2.fromOffset(58, 28),
		BackgroundColor3 = C.off,
		BorderSizePixel = 0,
	}, rowFrame)
	corner(track, 14)
	local knob = new("Frame", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 3, 0.5, 0),
		Size = UDim2.fromOffset(22, 22),
		BackgroundColor3 = C.text,
		BorderSizePixel = 0,
	}, track)
	corner(knob, 11)

	local api = { value = false }
	function api.set(v)
		api.value = v
		tween(track, 0.18, { BackgroundColor3 = v and C.red or C.off })
		tween(knob, 0.18, { Position = v and UDim2.new(1, -25, 0.5, 0) or UDim2.new(0, 3, 0.5, 0) })
	end
	local last = 0
	track.Activated:Connect(function()
		local now = os.clock()
		if now - last < 0.12 then
			return
		end
		last = now
		playClick()
		onChange(not api.value)
	end)
	return api
end

-- choix entre plusieurs options (ex. PUBLIC / AMIS / PRIVÉE) : onSelect reçoit la valeur choisie
local function segmented(parent, options, props, onSelect, textSize)
	local holder = new("Frame", merge({
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 38),
	}, props), parent)
	local api = { value = nil, buttons = {}, frame = holder }
	local n = #options
	for i, opt in ipairs(options) do
		local b = new("TextButton", {
			Position = UDim2.new((i - 1) / n, 2, 0, 0),
			Size = UDim2.new(1 / n, -4, 1, 0),
			BackgroundColor3 = C.off,
			AutoButtonColor = false,
			Text = opt.label,
			Font = Enum.Font.GothamBold,
			TextSize = textSize or 13,
			TextColor3 = C.dim,
			BorderSizePixel = 0,
			Selectable = false,
		}, holder)
		corner(b, 8)
		api.buttons[opt.value] = b
		b.MouseEnter:Connect(function()
			if api.value ~= opt.value then
				tween(b, 0.1, { BackgroundColor3 = C.off:Lerp(Color3.new(1, 1, 1), 0.12) })
			end
		end)
		b.MouseLeave:Connect(function()
			if api.value ~= opt.value then
				tween(b, 0.1, { BackgroundColor3 = C.off })
			end
		end)
		b.Activated:Connect(function()
			playClick()
			onSelect(opt.value)
		end)
	end
	function api.set(v)
		api.value = v
		for value, b in pairs(api.buttons) do
			local sel = value == v
			tween(b, 0.15, { BackgroundColor3 = sel and C.red or C.off, TextColor3 = sel and C.text or C.dim })
		end
	end
	return api
end

---------------------------------------------------------------------
-- État
---------------------------------------------------------------------

local state = { parties = {}, mine = nil }
local createSettings = { maxSize = MapConfig.DefaultPlayers, visibility = "public" }
local currentPage = nil
local ui = {} -- widgets de l'interface en cours (reconstruits quand la langue change)
local buildId = 0
local applyState
local build -- déclarée plus bas

local function visLabels()
	return {
		{ value = "public", label = T("vis_public") },
		{ value = "friends", label = T("vis_friends") },
		{ value = "private", label = T("vis_private") },
	}
end

local function mapLabel(mapId)
	local m = MapConfig.get(mapId) or MapConfig.Maps[1]
	return (m.names and m.names[settings.lang] or m.name) .. "  ·  " .. T("d_" .. m.difficulty), m
end

---------------------------------------------------------------------
-- Notifications (toasts)
---------------------------------------------------------------------

local function showToast(kind, text)
	if not ui.toastHolder or not ui.toastHolder.Parent then
		return
	end
	local t = new("TextLabel", {
		Size = UDim2.fromOffset(0, 38),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Color3.fromRGB(14, 14, 18),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Text = text,
		Font = Enum.Font.GothamMedium,
		TextSize = 15,
		TextColor3 = kind == "error" and Color3.fromRGB(255, 110, 110) or C.text,
		TextTransparency = 1,
	}, ui.toastHolder)
	corner(t, 8)
	new("UIPadding", { PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }, t)
	local stroke = new("UIStroke", {
		Color = kind == "error" and C.red or C.dim,
		Transparency = 1,
		Thickness = 1,
	}, t)
	tween(t, 0.25, { BackgroundTransparency = 0.1, TextTransparency = 0 })
	tween(stroke, 0.25, { Transparency = 0.5 })
	task.delay(3.2, function()
		if not t.Parent then
			return
		end
		local out = tween(t, 0.4, { BackgroundTransparency = 1, TextTransparency = 1 })
		tween(stroke, 0.4, { Transparency = 1 })
		out.Completed:Wait()
		t:Destroy()
	end)
end

---------------------------------------------------------------------
-- Musique d'ambiance
---------------------------------------------------------------------

local music = SoundService:WaitForChild("LobbyMusic")
local MUSIC_VOLUME = 0.4
music.Looped = true
music.Volume = 0
if not music.IsPlaying then
	music:Play()
end
tween(music, 6, { Volume = settings.musicOn and MUSIC_VOLUME or 0 }, Enum.EasingStyle.Sine)

---------------------------------------------------------------------
-- Construction de l'interface
---------------------------------------------------------------------

function build()
	buildId += 1
	local myBuild = buildId
	if ui.gui then
		ui.gui:Destroy()
	end
	table.clear(ui)
	table.clear(scales)
	ui.pages = {}

	local showPage -- déclarée plus bas

	local gui = new("ScreenGui", {
		Name = "LobbyGui",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 10,
	}, playerGui)
	ui.gui = gui

	-- vignettage sombre sur les bords
	local function vignette(anchor, pos, size, rotation)
		local f = new("Frame", {
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			AnchorPoint = anchor,
			Position = pos,
			Size = size,
		}, gui)
		new("UIGradient", {
			Rotation = rotation,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.72),
				NumberSequenceKeypoint.new(1, 1),
			}),
		}, f)
	end
	-- lobby = salon ou l'on se promene : seulement un leger assombrissement a gauche derriere le menu
	vignette(Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.28, 1), 0)

	local flash = new("Frame", {
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 50,
		Active = false,
	}, gui)

	-----------------------------------------------------------------
	-- Colonne de gauche : titre + menu (sous les boutons Roblox)
	-----------------------------------------------------------------
	local column = new("Frame", {
		Name = "LeftColumn",
		BackgroundTransparency = 1,
		Position = UDim2.new(0.03, 0, 0.08, 46),
		Size = UDim2.fromOffset(560, 430),
	}, gui)
	addScale(column)
	new("UIListLayout", { Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder }, column)

	local titleHolder = new("Frame", { Name = "Title", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 128), LayoutOrder = 1 }, column)
	local titleLabel = label(titleHolder, T("title"), {
		Size = UDim2.new(1, 0, 0, 62),
		Font = Enum.Font.Creepster,
		TextSize = 56,
		TextColor3 = Color3.fromRGB(205, 35, 35),
		TextStrokeTransparency = 0.6,
		TextTransparency = 1,
	})
	local recDot = new("Frame", {
		Position = UDim2.fromOffset(4, 77),
		Size = UDim2.fromOffset(14, 14),
		BackgroundColor3 = Color3.fromRGB(225, 30, 30),
		BorderSizePixel = 0,
	}, titleHolder)
	corner(recDot, 7)
	local recLabel = label(titleHolder, "REC 00:00:00", {
		Position = UDim2.fromOffset(26, 70),
		Size = UDim2.fromOffset(200, 28),
		Font = Enum.Font.Code,
		TextSize = 20,
	})
	label(titleHolder, T("subtitle"), {
		Position = UDim2.fromOffset(4, 100),
		Size = UDim2.fromOffset(540, 22),
		TextSize = 15,
		TextColor3 = C.dim,
	})

	local menu = new("CanvasGroup", {
		Name = "Menu",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(300, 262),
		GroupTransparency = 1,
		LayoutOrder = 2,
	}, column)
	new("UIListLayout", { Padding = UDim.new(0, 12), HorizontalAlignment = Enum.HorizontalAlignment.Center, SortOrder = Enum.SortOrder.LayoutOrder }, menu)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6) }, menu)

	ui.btnCreate = makeButton(menu, T("btn_create"), { Size = UDim2.fromOffset(280, 52), BackgroundColor3 = C.red, LayoutOrder = 1 }, function()
		if state.mine then return end
		showPage(currentPage == "create" and nil or "create")
	end)
	ui.btnJoin = makeButton(menu, T("btn_join"), { Size = UDim2.fromOffset(280, 52), LayoutOrder = 2 }, function()
		if state.mine then return end
		showPage(currentPage == "browse" and nil or "browse")
	end)
	ui.btnCreate.Visible = false; ui.btnJoin.Visible = false -- remplaces par le livre des histoires (StoryBook)
	ui.btnSettings = makeButton(menu, T("btn_settings"), { Size = UDim2.fromOffset(280, 44), LayoutOrder = 3, TextSize = 15 }, function()
		showPage(currentPage == "settings" and nil or "settings")
	end)
	local btnMusic
	btnMusic = makeButton(menu, settings.musicOn and T("music_on") or T("music_off"), { Size = UDim2.fromOffset(280, 44), LayoutOrder = 4, TextSize = 15, TextColor3 = C.dim }, function()
		settings.musicOn = not settings.musicOn
		tween(music, 0.6, { Volume = settings.musicOn and MUSIC_VOLUME or 0 })
		btnMusic.Text = settings.musicOn and T("music_on") or T("music_off")
		saveSettings()
	end)

	-----------------------------------------------------------------
	-- Panneau de droite (pages)
	-----------------------------------------------------------------
	local panel = new("Frame", {
		Name = "Panel",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(0.97, 0.56),
		Size = UDim2.fromOffset(470, 580),
	}, gui)
	addScale(panel)

	local PAGE_POS = UDim2.fromScale(0.5, 0.5)

	local function newPage(name, height, gap)
		local page = new("CanvasGroup", {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = PAGE_POS,
			Size = UDim2.new(1, 0, 0, height),
			BackgroundColor3 = C.panel,
			BackgroundTransparency = 0.06,
			BorderSizePixel = 0,
			Visible = false,
			GroupTransparency = 1,
		}, panel)
		corner(page, 12)
		new("UIStroke", { Color = C.red, Transparency = 0.45, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, page)
		new("UIPadding", {
			PaddingTop = UDim.new(0, 18),
			PaddingBottom = UDim.new(0, 18),
			PaddingLeft = UDim.new(0, 18),
			PaddingRight = UDim.new(0, 18),
		}, page)
		new("UIListLayout", { Padding = UDim.new(0, gap or 10), SortOrder = Enum.SortOrder.LayoutOrder }, page)
		ui.pages[name] = page
		return page
	end

	function showPage(name, instant)
		if currentPage == name and not instant then return end
		local oldName = currentPage
		local old = oldName and ui.pages[oldName]
		currentPage = name

		if old and oldName ~= name then
			tween(old, 0.18, { GroupTransparency = 1 })
			task.delay(0.2, function()
				if currentPage ~= oldName then
					old.Visible = false
				end
			end)
		end

		local page = name and ui.pages[name]
		if page then
			if instant then
				page.Position = PAGE_POS
				page.GroupTransparency = 0
				page.Visible = true
			else
				page.Position = PAGE_POS + UDim2.fromOffset(40, 0)
				page.GroupTransparency = 1
				page.Visible = true
				tween(page, 0.3, { GroupTransparency = 0, Position = PAGE_POS }, Enum.EasingStyle.Back)
			end
		end

		ui.btnCreate.BackgroundTransparency = (name == "create") and 0 or 0.25
		ui.btnJoin.BackgroundTransparency = (name == "browse") and 0 or 0.25
		ui.btnSettings.BackgroundTransparency = (name == "settings") and 0 or 0.25
	end
	ui.showPage = showPage

	local function header(parent, text, order)
		return label(parent, text, {
			Size = UDim2.new(1, 0, 0, 34),
			Font = Enum.Font.GothamBlack,
			TextSize = 24,
			TextColor3 = C.titleRed,
			LayoutOrder = order,
		})
	end

	-----------------------------------------------------------------
	-- Page : créer une party
	-----------------------------------------------------------------
	local createPage = newPage("create", 410)
	header(createPage, T("create_title"), 1)
	label(createPage, T("create_sub"), { Size = UDim2.new(1, 0, 0, 20), TextSize = 14, TextColor3 = C.dim, LayoutOrder = 2 })

	local sizeRow = row(createPage, 3, T("max_players"))
	local sizeStepper
	sizeStepper = stepper(sizeRow, MapConfig.MinPlayers, MapConfig.MaxPlayers, function(v)
		createSettings.maxSize = v
		sizeStepper.set(v)
	end)
	sizeStepper.set(createSettings.maxSize)

	label(createPage, T("visibility"), { Size = UDim2.new(1, 0, 0, 20), TextSize = 14, TextColor3 = C.dim, LayoutOrder = 4 })
	local visDesc = label(createPage, T("vis_desc_" .. createSettings.visibility), {
		Size = UDim2.new(1, 0, 0, 38),
		TextSize = 13,
		TextColor3 = C.dim,
		TextWrapped = true,
		TextYAlignment = Enum.TextYAlignment.Top,
		LayoutOrder = 6,
	})
	local visSeg
	visSeg = segmented(createPage, visLabels(), { LayoutOrder = 5 }, function(v)
		createSettings.visibility = v
		visSeg.set(v)
		visDesc.Text = T("vis_desc_" .. v)
	end)
	visSeg.set(createSettings.visibility)

	makeButton(createPage, T("btn_create_confirm"), { BackgroundColor3 = C.red, LayoutOrder = 7 }, function()
		PartyRequest:FireServer("Create", { maxSize = createSettings.maxSize, visibility = createSettings.visibility })
	end)
	makeButton(createPage, T("btn_back"), { Size = UDim2.new(1, 0, 0, 42), TextSize = 15, TextColor3 = C.dim, LayoutOrder = 8 }, function()
		showPage(nil)
	end)

	-----------------------------------------------------------------
	-- Page : liste des parties
	-----------------------------------------------------------------
	local browsePage = newPage("browse", 530)
	header(browsePage, T("browse_title"), 1)
	local countLabel = label(browsePage, "", { Size = UDim2.new(1, 0, 0, 20), TextSize = 14, TextColor3 = C.dim, LayoutOrder = 2 })

	local listFrame = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 300),
		BackgroundColor3 = Color3.fromRGB(12, 12, 15),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.red,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
	}, browsePage)
	corner(listFrame, 8)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, listFrame)
	new("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, listFrame)

	local emptyLabel = label(listFrame, T("browse_empty"), {
		Size = UDim2.new(1, 0, 0, 70),
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = C.dim,
		LayoutOrder = 0,
	})

	local codeRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 46), LayoutOrder = 4 }, browsePage)
	local codeBox = new("TextBox", {
		Size = UDim2.new(0.34, 0, 1, 0),
		BackgroundColor3 = C.panel2,
		BorderSizePixel = 0,
		PlaceholderText = T("code_placeholder"),
		PlaceholderColor3 = C.dim,
		Text = "",
		Font = Enum.Font.Code,
		TextSize = 24,
		TextColor3 = C.text,
		ClearTextOnFocus = false,
	}, codeRow)
	corner(codeBox, 8)
	codeBox:GetPropertyChangedSignal("Text"):Connect(function()
		local t = codeBox.Text:upper():gsub("[^A-Z0-9]", ""):sub(1, 4)
		if t ~= codeBox.Text then
			codeBox.Text = t
		end
	end)

	local function joinByCode()
		local code = codeBox.Text
		if #code ~= 4 then
			showToast("error", T("err_code_len"))
			return
		end
		PartyRequest:FireServer("JoinCode", { code = code })
	end
	makeButton(codeRow, T("btn_join_code"), {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.63, 0, 1, 0),
		TextSize = 14,
		BackgroundColor3 = C.red,
	}, joinByCode)
	codeBox.FocusLost:Connect(function(enterPressed)
		if enterPressed then joinByCode() end
	end)

	makeButton(browsePage, T("btn_back"), { Size = UDim2.new(1, 0, 0, 42), TextSize = 15, TextColor3 = C.dim, LayoutOrder = 5 }, function()
		showPage(nil)
	end)

	function ui.renderBrowse()
		for _, c in ipairs(listFrame:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end
		local list = state.parties
		emptyLabel.Visible = #list == 0
		countLabel.Text = (#list == 0) and "" or T(#list > 1 and "browse_many" or "browse_one", #list)

		for i, info in ipairs(list) do
			local item = new("Frame", {
				Size = UDim2.new(1, 0, 0, 62),
				BackgroundColor3 = C.panel2,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				LayoutOrder = i,
			}, listFrame)
			corner(item, 8)
			tween(item, 0.25, { BackgroundTransparency = 0 })

			label(item, T("party_name", info.hostName), {
				Position = UDim2.fromOffset(12, 7),
				Size = UDim2.new(1, -150, 0, 22),
				Font = Enum.Font.GothamBold,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			local full = info.count >= info.maxSize
			label(item, T("players_count", info.count, info.maxSize), {
				Position = UDim2.fromOffset(12, 31),
				Size = UDim2.new(1, -150, 0, 16),
				TextSize = 13,
				TextColor3 = full and C.red or C.green,
			})
			local mapText = mapLabel(info.mapId)
			label(item, mapText .. (info.visibility == "friends" and ("  ·  " .. T("friends_tag")) or ""), {
				Position = UDim2.fromOffset(12, 46),
				Size = UDim2.new(1, -150, 0, 14),
				TextSize = 11,
				TextColor3 = info.visibility == "friends" and C.blue or C.dim,
				TextTruncate = Enum.TextTruncate.AtEnd,
			})
			makeButton(item, full and T("btn_full") or T("btn_join_small"), {
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -10, 0.5, 0),
				Size = UDim2.fromOffset(112, 34),
				TextSize = 13,
				BackgroundColor3 = full and C.off or C.red,
			}, function()
				if not full then
					PartyRequest:FireServer("Join", { partyId = info.id })
				end
			end)
		end
	end

	-----------------------------------------------------------------
	-- Page : ma party
	-----------------------------------------------------------------
	local partyPage = newPage("party", 566, 8)

	local topRow = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 32), LayoutOrder = 1 }, partyPage)
	ui.partyName = label(topRow, "", {
		Size = UDim2.new(0.64, 0, 1, 0),
		Font = Enum.Font.GothamBlack,
		TextSize = 21,
		TextColor3 = C.titleRed,
		TextTruncate = Enum.TextTruncate.AtEnd,
	})
	ui.badge = label(topRow, "", {
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.new(0.34, 0, 1, 0),
		Font = Enum.Font.GothamBold,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Right,
	})
	ui.codeLabel = label(partyPage, "", { Size = UDim2.new(1, 0, 0, 28), Font = Enum.Font.Code, TextSize = 24, LayoutOrder = 2 })

	-- choix de la map
	local function cycleMap(dir)
		local p = state.mine
		if not p then return end
		local n = #MapConfig.Maps
		local idx = MapConfig.index(p.mapId) + dir
		if idx < 1 then idx = n end
		if idx > n then idx = 1 end
		PartyRequest:FireServer("SetMap", { mapId = MapConfig.Maps[idx].id })
	end
	local mapRow = row(partyPage, 3, T("map_label"), 44, UDim2.fromOffset(60, 44))
	ui.mapPrev = makeButton(mapRow, "<", { Size = UDim2.fromOffset(34, 32), Position = UDim2.fromOffset(70, 6), TextSize = 18, BackgroundColor3 = C.off }, function() cycleMap(-1) end, { noScale = true })
	ui.mapName = label(mapRow, "", {
		Position = UDim2.fromOffset(108, 0),
		Size = UDim2.fromOffset(176, 44),
		Font = Enum.Font.GothamBold,
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Center,
	})
	ui.mapNext = makeButton(mapRow, ">", { Size = UDim2.fromOffset(34, 32), Position = UDim2.fromOffset(288, 6), TextSize = 18, BackgroundColor3 = C.off }, function() cycleMap(1) end, { noScale = true })
	ui.mapSoon = label(mapRow, "", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(104, 20),
		Font = Enum.Font.GothamBold,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- liste des joueurs (défilante : jusqu'à 10 joueurs)
	ui.slots = new("ScrollingFrame", {
		Size = UDim2.new(1, 0, 0, 180),
		BackgroundColor3 = Color3.fromRGB(12, 12, 15),
		BackgroundTransparency = 0.3,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.red,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		LayoutOrder = 4,
	}, partyPage)
	corner(ui.slots, 8)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, ui.slots)
	new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, ui.slots)

	-- réglages de l'hôte
	ui.sizeRowP = row(partyPage, 5, T("max_players"), 44)
	ui.sizeStepperP = stepper(ui.sizeRowP, MapConfig.MinPlayers, MapConfig.MaxPlayers, function(v)
		PartyRequest:FireServer("SetSize", { maxSize = v })
	end)
	ui.visRowP = row(partyPage, 6, T("vis_short"), 44, UDim2.fromOffset(70, 44))
	ui.visSegP = segmented(ui.visRowP, visLabels(), {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.new(1, -84, 0, 32),
	}, function(v)
		PartyRequest:FireServer("SetVisibility", { visibility = v })
	end, 12)

	ui.startBtn = makeButton(partyPage, T("start"), { Size = UDim2.new(1, 0, 0, 48), BackgroundColor3 = C.red, LayoutOrder = 7 }, function()
		if not state.mine then return end
		if state.mine.starting then
			PartyRequest:FireServer("Cancel")
		else
			PartyRequest:FireServer("Start")
		end
	end)
	ui.waitLabel = label(partyPage, T("waiting_host"), {
		Size = UDim2.new(1, 0, 0, 48),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = C.dim,
		LayoutOrder = 7,
	})
	makeButton(partyPage, T("leave"), { Size = UDim2.new(1, 0, 0, 42), TextSize = 15, TextColor3 = C.dim, LayoutOrder = 8 }, function()
		PartyRequest:FireServer("Leave")
	end)

	local thumbCache = ui.thumbCache or {}

	function ui.renderParty()
		local p = state.mine
		if not p then return end
		local amHost = p.hostId == player.UserId

		ui.partyName.Text = T("party_name", p.hostName)
		ui.badge.Text = T("vis_" .. p.visibility)
		ui.badge.TextColor3 = VIS_COLOR[p.visibility] or C.dim
		ui.codeLabel.Text = T("code_label", p.code)

		local mapText, map = mapLabel(p.mapId)
		ui.mapName.Text = mapText
		ui.mapName.TextColor3 = DIFF_COLOR[map.difficulty] or C.text
		ui.mapSoon.Text = map.available and T("map_ready") or T("map_soon")
		ui.mapSoon.TextColor3 = map.available and C.green or C.gold
		ui.mapPrev.Visible = false -- l'histoire se choisit dans le livre (StoryBook)
		ui.mapNext.Visible = false

		for _, c in ipairs(ui.slots:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end

		for i = 1, p.maxSize do
			local m = p.members[i]
			local slot = new("Frame", {
				Size = UDim2.new(1, 0, 0, 42),
				BackgroundColor3 = C.panel2,
				BackgroundTransparency = m and 1 or 0.45,
				BorderSizePixel = 0,
				LayoutOrder = i,
			}, ui.slots)
			corner(slot, 8)

			if m then
				tween(slot, 0.25, { BackgroundTransparency = 0 })
				local avatar = new("ImageLabel", {
					Position = UDim2.fromOffset(7, 5),
					Size = UDim2.fromOffset(32, 32),
					BackgroundColor3 = Color3.fromRGB(45, 45, 54),
					BorderSizePixel = 0,
				}, slot)
				corner(avatar, 16)
				if thumbCache[m.userId] then
					avatar.Image = thumbCache[m.userId]
				else
					task.spawn(function()
						local ok, content = pcall(Players.GetUserThumbnailAsync, Players, m.userId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
						if ok then
							thumbCache[m.userId] = content
							if avatar.Parent then avatar.Image = content end
						end
					end)
				end

				label(slot, m.name .. (m.userId == player.UserId and ("  " .. T("you")) or ""), {
					Position = UDim2.fromOffset(48, 0),
					Size = UDim2.new(1, -150, 1, 0),
					Font = Enum.Font.GothamBold,
					TextSize = 15,
					TextTruncate = Enum.TextTruncate.AtEnd,
				})

				if m.isHost then
					label(slot, T("host_tag"), {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -10, 0.5, 0),
						Size = UDim2.fromOffset(90, 20),
						Font = Enum.Font.GothamBold,
						TextSize = 13,
						TextColor3 = C.gold,
						TextXAlignment = Enum.TextXAlignment.Right,
					})
				elseif amHost then
					-- expulsion en 2 temps (évite les clics par erreur)
					local kickBtn
					kickBtn = makeButton(slot, T("kick"), {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -7, 0.5, 0),
						Size = UDim2.fromOffset(92, 28),
						TextSize = 12,
						BackgroundColor3 = C.off,
					}, function()
						if kickBtn:GetAttribute("Armed") then
							PartyRequest:FireServer("Kick", { userId = m.userId })
						else
							kickBtn:SetAttribute("Armed", true)
							kickBtn.Text = T("kick_confirm")
							kickBtn.BackgroundColor3 = C.red
							task.delay(2.2, function()
								if kickBtn.Parent then
									kickBtn:SetAttribute("Armed", nil)
									kickBtn.Text = T("kick")
									kickBtn.BackgroundColor3 = C.off
								end
							end)
						end
					end, { noScale = true })
				end
			else
				local waiting = label(slot, T("waiting_slot"), {
					Position = UDim2.fromOffset(16, 0),
					Size = UDim2.new(1, -32, 1, 0),
					TextColor3 = C.dim,
					TextSize = 14,
				})
				TweenService:Create(waiting, TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { TextTransparency = 0.7 }):Play()
			end
		end

		ui.sizeRowP.Visible = amHost
		ui.visRowP.Visible = amHost
		ui.sizeStepperP.set(p.maxSize)
		ui.visSegP.set(p.visibility)
		ui.startBtn.Visible = amHost
		ui.waitLabel.Visible = not amHost
	end

	-----------------------------------------------------------------
	-- Page : réglages
	-----------------------------------------------------------------
	local settingsPage = newPage("settings", 372)
	header(settingsPage, T("settings_title"), 1)

	local gfxRow = new("Frame", { Size = UDim2.new(1, 0, 0, 90), BackgroundColor3 = C.panel2, BorderSizePixel = 0, LayoutOrder = 2 }, settingsPage)
	corner(gfxRow, 8)
	label(gfxRow, T("graphics"), { Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -28, 0, 24), TextSize = 15 })
	local qualityOptions = {}
	for _, lvl in ipairs(Graphics.Levels) do
		qualityOptions[#qualityOptions + 1] = { value = lvl, label = T("q_" .. lvl) }
	end
	ui.qualitySeg = segmented(gfxRow, qualityOptions, {
		Position = UDim2.fromOffset(8, 42),
		Size = UDim2.new(1, -16, 0, 36),
	}, function(v)
		settings.quality = v
		player:SetAttribute("Quality", v)
		settings.autoQuality = false
		Graphics.apply(v)
		ui.qualitySeg.set(v)
		saveSettings()
	end)
	ui.qualitySeg.set(settings.quality)
	label(settingsPage, T("quality_hint"), { Size = UDim2.new(1, 0, 0, 20), TextSize = 13, TextColor3 = C.dim, LayoutOrder = 3 })

	local langRow = row(settingsPage, 4, T("language"), 54, UDim2.fromOffset(120, 54))
	local langOptions = {}
	for _, code in ipairs(Locale.Languages) do
		langOptions[#langOptions + 1] = { value = code, label = Locale.Names[code] }
	end
	local langSeg
	langSeg = segmented(langRow, langOptions, {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -8, 0.5, 0),
		Size = UDim2.fromOffset(240, 34),
	}, function(v)
		if v == settings.lang then return end
		settings.lang = v
		player:SetAttribute("Lang", v)
		saveSettings()
		task.defer(function()
			local keep = currentPage
			build()
			currentPage = nil
			ui.showPage(keep, true)
			applyState()
		end)
	end, 14)
	langSeg.set(settings.lang)

	local sfxRow = row(settingsPage, 5, T("sfx"), 54, UDim2.new(0.6, 0, 1, 0))
	local sfxToggle
	sfxToggle = toggle(sfxRow, function(v)
		settings.sfx = v
		sfxToggle.set(v)
		saveSettings()
	end)
	sfxToggle.set(settings.sfx)
	ui.sfxToggle = sfxToggle
	ui.btnMusic = btnMusic

	makeButton(settingsPage, T("btn_back"), { Size = UDim2.new(1, 0, 0, 42), TextSize = 15, TextColor3 = C.dim, LayoutOrder = 6 }, function()
		showPage(nil)
	end)

	-----------------------------------------------------------------
	-- Notifications
	-----------------------------------------------------------------
	ui.toastHolder = new("Frame", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 0.96),
		Size = UDim2.fromOffset(520, 220),
	}, gui)
	addScale(ui.toastHolder)
	new("UIListLayout", {
		Padding = UDim.new(0, 6),
		VerticalAlignment = Enum.VerticalAlignment.Bottom,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, ui.toastHolder)

	-----------------------------------------------------------------
	-- Animations d'ambiance
	-----------------------------------------------------------------
	ui.thumbCache = thumbCache

	task.spawn(function()
		tween(titleLabel, 1.5, { TextTransparency = 0 })
		while myBuild == buildId do
			task.wait(math.random(25, 70) / 10)
			for _ = 1, math.random(2, 5) do
				if myBuild ~= buildId then return end
				titleLabel.TextTransparency = math.random() * 0.85
				flash.BackgroundTransparency = 0.88 + math.random() * 0.1
				task.wait(0.04 + math.random() * 0.06)
			end
			if myBuild ~= buildId then return end
			titleLabel.TextTransparency = 0
			flash.BackgroundTransparency = 1
		end
	end)

	local t0 = os.clock()
	task.spawn(function()
		while myBuild == buildId do
			local e = math.floor(os.clock() - t0)
			recLabel.Text = string.format("REC %02d:%02d:%02d", e // 3600, (e // 60) % 60, e % 60)
			recDot.Visible = not recDot.Visible
			task.wait(0.5)
		end
	end)

	task.delay(0.4, function()
		if myBuild == buildId then
			tween(menu, 0.8, { GroupTransparency = 0 })
		end
	end)

	updateScale()
	ui.renderBrowse()
end

---------------------------------------------------------------------
-- Application de l'état serveur à l'interface
---------------------------------------------------------------------

function applyState()
	local mine = state.mine
	if ui.btnCreate then ui.btnCreate.Visible = false end -- le livre (StoryBook) remplace ces boutons
	if ui.btnJoin then ui.btnJoin.Visible = false end
	if not ui.showPage then return end
	if mine then
		ui.renderParty()
		ui.showPage("party")
	elseif currentPage == "party" then
		ui.showPage(nil)
	end
	ui.renderBrowse()
end

PartyUpdate.OnClientEvent:Connect(function(list, mine)
	state.parties = list or {}
	state.mine = mine
	applyState()
end)

Notify.OnClientEvent:Connect(function(kind, code, arg)
	if type(code) == "string" then
		showToast(kind, T(code, arg))
	end
end)

-- compte à rebours du départ
RunService.Heartbeat:Connect(function()
	local p = state.mine
	if not p or not ui.startBtn or not ui.startBtn.Parent then
		return
	end
	if p.starting and p.startAt then
		local remaining = math.max(0, math.ceil(p.startAt - workspace:GetServerTimeNow()))
		ui.startBtn.Text = T("cancel_start", remaining)
		ui.waitLabel.Text = T("starting_in", remaining)
		ui.waitLabel.TextColor3 = C.red
	else
		ui.startBtn.Text = T("start")
		ui.waitLabel.Text = T("waiting_host")
		ui.waitLabel.TextColor3 = C.dim
	end
end)

---------------------------------------------------------------------
-- Démarrage
---------------------------------------------------------------------

build()
camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
updateScale()

-- le chat Roblox passe en bas à gauche pour ne plus cacher le titre
pcall(function()
	local cw = TextChatService:FindFirstChildOfClass("ChatWindowConfiguration")
	if cw then
		cw.VerticalAlignment = Enum.VerticalAlignment.Bottom
		cw.HorizontalAlignment = Enum.HorizontalAlignment.Left
		cw.Size = UDim2.fromOffset(320, 150)
	end
end)

-- qualité graphique initiale (le décor peut arriver un peu après le script)
Graphics.apply(settings.quality)
task.delay(1.5, function() Graphics.apply(settings.quality) end)
task.delay(4, function() Graphics.apply(settings.quality) end)

-- réglages sauvegardés
task.spawn(function()
	local ok, saved = pcall(function()
		return GetSettings:InvokeServer()
	end)
	if not ok or type(saved) ~= "table" then
		return
	end
	local langChanged = false
	if saved.lang == "en" or saved.lang == "fr" then
		langChanged = saved.lang ~= settings.lang
		settings.lang = saved.lang
		player:SetAttribute("Lang", saved.lang)
	end
	if Graphics.isValid(saved.quality) then
		settings.quality = saved.quality
		player:SetAttribute("Quality", saved.quality)
		settings.autoQuality = saved.autoQuality == true
	end
	if type(saved.sfx) == "boolean" then settings.sfx = saved.sfx end
	if type(saved.musicOn) == "boolean" then
		settings.musicOn = saved.musicOn
		tween(music, 0.6, { Volume = settings.musicOn and MUSIC_VOLUME or 0 })
	end
	Graphics.apply(settings.quality)
	if langChanged then
		local keep = currentPage
		build()
		currentPage = nil
		if keep then ui.showPage(keep, true) end
		applyState()
	else
		if ui.qualitySeg then ui.qualitySeg.set(settings.quality) end
		if ui.sfxToggle then ui.sfxToggle.set(settings.sfx) end
		if ui.btnMusic then ui.btnMusic.Text = settings.musicOn and T("music_on") or T("music_off") end
	end
end)

-- si les FPS sont trop bas, la qualité baisse toute seule d'un cran (sauf si le joueur l'a réglée lui-même)
task.spawn(function()
	task.wait(12)
	while true do
		local frames, t0 = 0, os.clock()
		local conn = RunService.RenderStepped:Connect(function()
			frames += 1
		end)
		task.wait(6)
		conn:Disconnect()
		local fps = frames / math.max(os.clock() - t0, 0.1)
		if settings.autoQuality and fps < 28 and settings.quality ~= "low" then
			local lower = Graphics.lower(settings.quality)
			settings.quality = lower
			player:SetAttribute("Quality", lower)
			Graphics.apply(lower)
			showToast("info", T("n_perf", T("q_" .. lower)))
			if ui.qualitySeg then ui.qualitySeg.set(lower) end
			saveSettings()
		end
		task.wait(4)
	end
end)

-- quand le joueur est dans une map : l'interface du lobby se cache et la musique baisse
local function onInMapChanged()
	local inMap = player:GetAttribute("InMap") ~= nil
	if ui.gui then ui.gui.Enabled = not inMap end
	tween(music, 1, { Volume = settings.musicOn and (inMap and 0 or MUSIC_VOLUME) or 0 })
end
player:GetAttributeChangedSignal("InMap"):Connect(onInMapChanged)

-- demande l'état initial au serveur
task.delay(0.6, function()
	PartyRequest:FireServer("Sync")
end)
