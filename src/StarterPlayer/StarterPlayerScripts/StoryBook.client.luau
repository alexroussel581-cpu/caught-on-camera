-- Livre des histoires (lobby) : chaque double page = une histoire (photo + titre).
-- On tourne les pages ; « Ouvrir » sur une histoire montre la double page de l'expedition :
-- a gauche on cree sa partie, a droite les parties des autres pour cette histoire.
-- Les histoires pas encore pretes affichent « Bientot ».
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local SoundService = game:GetService("SoundService")

local player = Players.LocalPlayer
local Shared = RS:WaitForChild("Shared")
if require(Shared:WaitForChild("ServerMode")).isMatch() then return end
local MapConfig = require(Shared:WaitForChild("MapConfig"))
local Remotes = RS:WaitForChild("Remotes")
local PartyRequest = Remotes:WaitForChild("PartyRequest")
local PartyUpdate = Remotes:WaitForChild("PartyUpdate")

local IMG = { paper = "rbxassetid://104283510367836" }
local SND_PAGE = "rbxassetid://95995953662374"

-- les histoires, dans l'ordre du livre
local STORIES = {
	{ mapId = "map02", num = "I", photo = "rbxassetid://84586223240801", stars = 2,
		title = { fr = "Les Catacombes", en = "The Catacombs" },
		caption = { fr = "Paris 14e — novembre 1998", en = "Paris — November 1998" },
		teaser = {
			fr = "Sous Paris, trois cents kilomètres de galeries. Une bande de potes y descend une nuit, caméscope à la main, par un trou dans un tunnel abandonné.\n\nOn n'a retrouvé que les cassettes.",
			en = "Beneath Paris lie two hundred miles of tunnels. One night, a group of friends goes down with a camcorder, through a hole in an abandoned railway tunnel.\n\nOnly the tapes were ever found.",
		} },
	{ soon = true, num = "II", photo = "rbxassetid://77697073042010",
		title = { fr = "? ? ?", en = "? ? ?" },
		caption = { fr = "…", en = "…" },
		teaser = { fr = "Une autre bande. Un autre endroit où personne n'aurait dû entrer.", en = "Another tape. Another place nobody should have gone into." } },
}

-- les images chargent avant qu'on tourne les pages
task.spawn(function()
	local ids = { IMG.paper }
	for _, s in ipairs(STORIES) do ids[#ids + 1] = s.photo end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(ids) end)
end)

local draw, flip -- definies plus bas
local function L() local l = player:GetAttribute("Lang") or (string.sub(player.LocaleId, 1, 2) == "fr" and "fr" or "en"); return l == "fr" and "fr" or "en" end
local TXT = {
	fr = { story = "Histoire %s", players = "1 à %d joueurs", diff = "Difficulté", open = "Ouvrir", soon = "BIENTÔT",
		newexp = "Nouvelle expédition", maxp = "Joueurs max", vis = "Qui peut venir", pub = "Public", fri = "Amis", pri = "Privée",
		go = "Créer la partie", others = "Expéditions en cours", none = "Personne pour l'instant.\nCrée la tienne, ou attends des amis.",
		join = "Rejoindre", full = "Complet", code = "CODE", joincode = "Rejoindre avec un code", back = "‹  Retour au livre", host = "Partie de %s",
		visd_public = "Tout le monde peut rejoindre.", visd_friends = "Seulement tes amis Roblox.", visd_private = "Seulement avec le code.",
		diff = "Difficulté", d_easy = "Facile", d_normal = "Normal", d_hard = "Difficile", d_nightmare = "Cauchemar",
		dd_easy = "Il est lent et sourd. Ta lampe porte loin.", dd_normal = "Comme prévu.", dd_hard = "Il entend mieux, court plus vite. Ta lampe faiblit.", dd_nightmare = "Il te traque de loin. Tu ne vois presque rien." },
	en = { story = "Story %s", players = "1 to %d players", diff = "Difficulty", open = "Open", soon = "COMING SOON",
		newexp = "New expedition", maxp = "Max players", vis = "Who can join", pub = "Public", fri = "Friends", pri = "Private",
		go = "Create party", others = "Expeditions in progress", none = "Nobody yet.\nCreate yours, or wait for friends.",
		join = "Join", full = "Full", code = "CODE", joincode = "Join with a code", back = "‹  Back to the book", host = "%s's party",
		visd_public = "Anyone can join.", visd_friends = "Only your Roblox friends.", visd_private = "Only with the code.",
		diff = "Difficulty", d_easy = "Easy", d_normal = "Normal", d_hard = "Hard", d_nightmare = "Nightmare",
		dd_easy = "It's slow and half deaf. Your light reaches far.", dd_normal = "As intended.", dd_hard = "It hears better, runs faster. Your light is weaker.", dd_nightmare = "It hunts you from afar. You can barely see." },
}
local function T(k, ...) local s = TXT[L()][k] or k; if select("#", ...) > 0 then return string.format(s, ...) end; return s end

local INK = Color3.fromRGB(40, 30, 22)
local INK2 = Color3.fromRGB(95, 78, 60)
local RED = Color3.fromRGB(150, 24, 20)
local function new(class, props, parent)
	local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o
end
local function corner(p, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 6) }, p) end
local function txt(parent, text, props)
	local base = { BackgroundTransparency = 1, Text = text, TextColor3 = INK, Font = Enum.Font.Garamond, TextSize = 20, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }
	for k, v in pairs(props or {}) do base[k] = v end
	return new("TextLabel", base, parent)
end
local function sound(id, vol)
	local s = new("Sound", { SoundId = id, Volume = vol or 0.5, PlaybackSpeed = 0.95 + math.random() * 0.1 }, SoundService)
	s:Play(); game:GetService("Debris"):AddItem(s, 4)
end
-- bouton a l'encre (texte souligne, qui fonce au survol)
local function inkButton(parent, text, props, onClick)
	local b = new("TextButton", { BackgroundTransparency = 1, Text = text, Font = Enum.Font.Fondamento, TextSize = 26, TextColor3 = RED, AutoButtonColor = false }, parent)
	for k, v in pairs(props or {}) do b[k] = v end
	local line = new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -2), Size = UDim2.new(0.8, 0, 0, 2), BackgroundColor3 = b.TextColor3, BorderSizePixel = 0, BackgroundTransparency = 0.3 }, b)
	b.MouseEnter:Connect(function() TweenService:Create(line, TweenInfo.new(0.15), { Size = UDim2.new(1, 0, 0, 2), BackgroundTransparency = 0 }):Play() end)
	b.MouseLeave:Connect(function() TweenService:Create(line, TweenInfo.new(0.15), { Size = UDim2.new(0.8, 0, 0, 2), BackgroundTransparency = 0.3 }):Play() end)
	b.MouseButton1Click:Connect(function() sound("rbxassetid://9113941308", 0.25); onClick() end)
	return b
end

---------------------------------------------------------------- le livre
local gui = new("ScreenGui", { Name = "StoryBook", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 11, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
local holder = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.58, 0, 0.53, 0), Size = UDim2.fromOffset(1040, 660), BackgroundTransparency = 1 }, gui)
local scale = new("UIScale", {}, holder)
local function rescale()
	local v = workspace.CurrentCamera.ViewportSize
	scale.Scale = math.clamp(math.min(v.X * 0.66 / 1040, v.Y * 0.86 / 660), 0.35, 1.2)
end
workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale); rescale()

-- couverture en cuir (depasse autour des pages)
local cover = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(58, 34, 22), BorderSizePixel = 0 }, holder)
corner(cover, 14)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 235, 220), Color3.fromRGB(150, 120, 105)) }, cover)
new("UIStroke", { Color = Color3.fromRGB(25, 14, 9), Thickness = 3 }, cover)
-- ombre portee du livre
local shadow = new("Frame", { ZIndex = 0, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 10, 0.5, 16), Size = UDim2.new(1, 30, 1, 30), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0 }, holder)
corner(shadow, 24)
cover.ZIndex = 1

local PW, PH = 490, 610      -- une page
local function page(side)
	local x = side == "L" and 30 or 520
	-- tranche des pages (feuilles empilees sur le bord exterieur)
	for i = 1, 3 do
		new("Frame", { ZIndex = 2, Position = UDim2.fromOffset(side == "L" and (x - 3 * i) or (x + 3 * i), 25 + i), Size = UDim2.fromOffset(PW, PH - 2 * i),
			BackgroundColor3 = Color3.fromRGB(205 - i * 12, 190 - i * 12, 160 - i * 12), BorderSizePixel = 0 }, cover)
	end
	local p = new("ImageLabel", { ZIndex = 3, Position = UDim2.fromOffset(x, 25), Size = UDim2.fromOffset(PW, PH), Image = IMG.paper, ScaleType = Enum.ScaleType.Crop,
		BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(232, 220, 192) }, cover)
	-- ombre de la reliure (creux au milieu du livre)
	local g = new("Frame", { ZIndex = 9, AnchorPoint = Vector2.new(side == "L" and 1 or 0, 0), Position = UDim2.fromScale(side == "L" and 1 or 0, 0), Size = UDim2.new(0, 70, 1, 0),
		BackgroundColor3 = Color3.fromRGB(60, 40, 20), BorderSizePixel = 0 }, p)
	new("UIGradient", { Rotation = side == "L" and 180 or 0, Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(0.4, 0.85), NumberSequenceKeypoint.new(1, 1) }) }, g)
	local content = new("Frame", { ZIndex = 4, BackgroundTransparency = 1, Position = UDim2.fromOffset(side == "L" and 44 or 54, 40), Size = UDim2.new(1, -98, 1, -80) }, p)
	return p, content
end
local leftPage, leftC = page("L")
local rightPage, rightC = page("R")

local function clear(f) for _, c in ipairs(f:GetChildren()) do c:Destroy() end end
local function zall(f, z) for _, d in ipairs(f:GetDescendants()) do if d:IsA("GuiObject") then d.ZIndex = z end end end

---------------------------------------------------------------- contenu des pages
local state = { parties = {}, mine = nil }
local index = 1            -- histoire affichee
local mode = "story"        -- "story" ou "setup"
local setup = { maxSize = MapConfig.DefaultPlayers or 4, visibility = "public", difficulty = "normal" }
local partyList            -- frame de la liste (page de droite en mode setup)

local function drawStory()
	clear(leftC); clear(rightC)
	local s = STORIES[index]; local lang = L()
	-- photo collee de travers avec deux morceaux de scotch
	local ph = new("ImageLabel", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(340, 420), Rotation = (index % 2 == 0) and 2.2 or -2.4,
		Image = s.photo, BackgroundColor3 = Color3.fromRGB(226, 214, 190), BorderSizePixel = 0, ScaleType = Enum.ScaleType.Fit }, leftC)
	for _, t in ipairs({ { 0.12, -8, -38 }, { 0.88, -8, 34 } }) do
		new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(t[1], 0, 0, t[2]), Size = UDim2.fromOffset(90, 26), Rotation = t[3],
			BackgroundColor3 = Color3.fromRGB(236, 228, 196), BackgroundTransparency = 0.25, BorderSizePixel = 0 }, ph)
	end
	txt(leftC, s.caption[lang], { Position = UDim2.new(0, 0, 0, 458), Size = UDim2.new(1, 0, 0, 30), Font = Enum.Font.IndieFlower, TextSize = 24, TextColor3 = INK2,
		TextXAlignment = Enum.TextXAlignment.Center })
	-- page de droite
	txt(rightC, T("story", s.num), { Size = UDim2.new(1, 0, 0, 26), Font = Enum.Font.SpecialElite, TextSize = 18, TextColor3 = INK2 })
	txt(rightC, s.title[lang], { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 60), Font = Enum.Font.Fondamento, TextSize = 46 })
	new("Frame", { Position = UDim2.fromOffset(0, 100), Size = UDim2.new(0.5, 0, 0, 2), BackgroundColor3 = INK2, BorderSizePixel = 0, BackgroundTransparency = 0.4 }, rightC)
	txt(rightC, s.teaser[lang], { Position = UDim2.fromOffset(0, 120), Size = UDim2.new(1, 0, 0, 250), TextSize = 21, LineHeight = 1.15 })
	if s.soon then
		local st = txt(rightC, T("soon"), { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0, 430), Size = UDim2.fromOffset(330, 70), Rotation = -9,
			Font = Enum.Font.SpecialElite, TextSize = 40, TextColor3 = RED, TextTransparency = 0.12, TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
		new("UIStroke", { ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Color = RED, Thickness = 3, Transparency = 0.2 }, st)
	else
		txt(rightC, T("players", MapConfig.MaxPlayers) .. "\n" .. T("diff") .. "  " .. string.rep("●", s.stars) .. string.rep("○", 3 - s.stars),
			{ Position = UDim2.fromOffset(0, 380), Size = UDim2.new(1, 0, 0, 60), Font = Enum.Font.SpecialElite, TextSize = 17, TextColor3 = INK2 })
		inkButton(rightC, T("open"), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 460), Size = UDim2.fromOffset(200, 46), TextSize = 32 }, function()
			flip(1, function() mode = "setup"; draw() end)
		end)
	end
end

local function segment(parent, y, options, current, onPick)
	local row = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y), Size = UDim2.new(1, 0, 0, 36) }, parent)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8) }, row)
	for _, o in ipairs(options) do
		local on = o[1] == current
		local b = new("TextButton", { Size = UDim2.new(1 / #options, -8, 0, 34), Text = o[2], Font = Enum.Font.SpecialElite, TextSize = 16, AutoButtonColor = false,
			TextColor3 = on and Color3.fromRGB(240, 230, 210) or INK, BackgroundColor3 = on and Color3.fromRGB(80, 30, 22) or Color3.fromRGB(215, 200, 170), BackgroundTransparency = on and 0.05 or 0.4, BorderSizePixel = 0 }, row)
		corner(b, 4)
		b.MouseButton1Click:Connect(function() sound("rbxassetid://9113941308", 0.2); onPick(o[1]) end)
	end
end

local function renderParties()
	if not partyList then return end
	clear(partyList)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, partyList)
	local mapId = STORIES[index].mapId
	local n = 0
	for _, info in ipairs(state.parties) do
		if info.mapId == mapId then
			n += 1
			local full = info.count >= info.maxSize
			local it = new("Frame", { LayoutOrder = n, Size = UDim2.new(1, -6, 0, 56), BackgroundColor3 = Color3.fromRGB(215, 200, 170), BackgroundTransparency = 0.45, BorderSizePixel = 0 }, partyList)
			corner(it, 4)
			txt(it, T("host", info.hostName), { Position = UDim2.fromOffset(10, 5), Size = UDim2.new(1, -140, 0, 26), Font = Enum.Font.Fondamento, TextSize = 21, TextTruncate = Enum.TextTruncate.AtEnd, TextWrapped = false })
			txt(it, info.count .. " / " .. info.maxSize .. (info.visibility == "friends" and ("  ·  " .. T("fri")) or "") .. "  ·  " .. T("d_" .. (info.difficulty or "normal")), { Position = UDim2.fromOffset(10, 30), Size = UDim2.new(1, -140, 0, 20), Font = Enum.Font.SpecialElite, TextSize = 14, TextColor3 = INK2 })
			inkButton(it, full and T("full") or T("join"), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(120, 36), TextSize = 22,
				TextColor3 = full and INK2 or RED }, function()
				if not full then PartyRequest:FireServer("Join", { partyId = info.id }) end
			end)
		end
	end
	if n == 0 then
		txt(partyList, T("none"), { Size = UDim2.new(1, 0, 0, 80), Font = Enum.Font.IndieFlower, TextSize = 22, TextColor3 = INK2, TextXAlignment = Enum.TextXAlignment.Center })
	end
	zall(rightC, 5)
end

local function drawSetup()
	clear(leftC); clear(rightC)
	local s = STORIES[index]; local lang = L()
	-- gauche : creer
	txt(leftC, s.title[lang], { Size = UDim2.new(1, 0, 0, 26), Font = Enum.Font.SpecialElite, TextSize = 18, TextColor3 = INK2 })
	txt(leftC, T("newexp"), { Position = UDim2.fromOffset(0, 30), Size = UDim2.new(1, 0, 0, 50), Font = Enum.Font.Fondamento, TextSize = 38 })
	new("Frame", { Position = UDim2.fromOffset(0, 86), Size = UDim2.new(0.5, 0, 0, 2), BackgroundColor3 = INK2, BorderSizePixel = 0, BackgroundTransparency = 0.4 }, leftC)
	txt(leftC, T("maxp"), { Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 0, 26), TextSize = 22 })
	local stepRow = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 142), Size = UDim2.new(1, 0, 0, 44) }, leftC)
	local num = txt(stepRow, tostring(setup.maxSize), { Position = UDim2.fromOffset(56, 0), Size = UDim2.fromOffset(70, 44), Font = Enum.Font.Fondamento, TextSize = 34,
		TextXAlignment = Enum.TextXAlignment.Center, TextYAlignment = Enum.TextYAlignment.Center })
	local function step(d)
		setup.maxSize = math.clamp(setup.maxSize + d, MapConfig.MinPlayers, MapConfig.MaxPlayers); num.Text = tostring(setup.maxSize)
	end
	inkButton(stepRow, "–", { Size = UDim2.fromOffset(48, 44), TextSize = 34 }, function() step(-1) end)
	inkButton(stepRow, "+", { Position = UDim2.fromOffset(134, 0), Size = UDim2.fromOffset(48, 44), TextSize = 34 }, function() step(1) end)
	txt(leftC, T("vis"), { Position = UDim2.fromOffset(0, 210), Size = UDim2.new(1, 0, 0, 26), TextSize = 22 })
	segment(leftC, 244, { { "public", T("pub") }, { "friends", T("fri") }, { "private", T("pri") } }, setup.visibility, function(v) setup.visibility = v; draw() end)
	txt(leftC, T("visd_" .. setup.visibility), { Position = UDim2.fromOffset(0, 288), Size = UDim2.new(1, 0, 0, 40), Font = Enum.Font.IndieFlower, TextSize = 21, TextColor3 = INK2 })
	txt(leftC, T("diff"), { Position = UDim2.fromOffset(0, 330), Size = UDim2.new(1, 0, 0, 26), TextSize = 22 })
	segment(leftC, 362, { { "easy", T("d_easy") }, { "normal", T("d_normal") }, { "hard", T("d_hard") }, { "nightmare", T("d_nightmare") } }, setup.difficulty, function(v) setup.difficulty = v; draw() end)
	txt(leftC, T("dd_" .. setup.difficulty), { Position = UDim2.fromOffset(0, 400), Size = UDim2.new(1, 0, 0, 30), Font = Enum.Font.IndieFlower, TextSize = 19,
		TextColor3 = setup.difficulty == "nightmare" and RED or INK2 })
	inkButton(leftC, T("go"), { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 440), Size = UDim2.fromOffset(280, 50), TextSize = 32 }, function()
		PartyRequest:FireServer("Create", { maxSize = setup.maxSize, visibility = setup.visibility, mapId = s.mapId, difficulty = setup.difficulty })
	end)
	inkButton(leftC, T("back"), { Position = UDim2.fromOffset(0, 500), Size = UDim2.fromOffset(240, 36), TextSize = 21, TextColor3 = INK2, TextXAlignment = Enum.TextXAlignment.Left }, function()
		flip(-1, function() mode = "story"; draw() end)
	end)
	-- droite : les parties des autres
	txt(rightC, T("others"), { Size = UDim2.new(1, 0, 0, 50), Font = Enum.Font.Fondamento, TextSize = 34 })
	partyList = new("ScrollingFrame", { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 330), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 3, ScrollBarImageColor3 = INK2, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new() }, rightC)
	txt(rightC, T("joincode"), { Position = UDim2.fromOffset(0, 410), Size = UDim2.new(1, 0, 0, 26), TextSize = 20, TextColor3 = INK2 })
	local box = new("TextBox", { Position = UDim2.fromOffset(0, 444), Size = UDim2.fromOffset(150, 46), BackgroundColor3 = Color3.fromRGB(215, 200, 170), BackgroundTransparency = 0.35,
		BorderSizePixel = 0, PlaceholderText = T("code"), PlaceholderColor3 = INK2, Text = "", Font = Enum.Font.SpecialElite, TextSize = 26, TextColor3 = INK, ClearTextOnFocus = false }, rightC)
	corner(box, 4)
	box:GetPropertyChangedSignal("Text"):Connect(function()
		local t = box.Text:upper():gsub("[^A-Z0-9]", ""):sub(1, 4); if t ~= box.Text then box.Text = t end
	end)
	local function joinCode() if #box.Text == 4 then PartyRequest:FireServer("JoinCode", { code = box.Text }) end end
	box.FocusLost:Connect(function(enter) if enter then joinCode() end end)
	inkButton(rightC, T("join"), { Position = UDim2.fromOffset(170, 444), Size = UDim2.fromOffset(150, 46), TextSize = 26 }, joinCode)
	renderParties()
end

-- fleches et numero de page
local nav = {}
draw = function()
	if mode == "story" then drawStory() else drawSetup() end
	zall(leftC, 5); zall(rightC, 5)
	nav.prev.Visible = mode == "story" and index > 1
	nav.next.Visible = mode == "story" and index < #STORIES
	nav.num.Text = "— " .. (mode == "story" and index or (index .. "·")) .. " —"
end
nav.prev = new("TextButton", { ZIndex = 8, Position = UDim2.fromOffset(38, 572), Size = UDim2.fromOffset(100, 64), BackgroundTransparency = 1, Text = "←", Font = Enum.Font.GothamBold, TextSize = 62, TextColor3 = INK }, cover)
nav.next = new("TextButton", { ZIndex = 8, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -38, 0, 572), Size = UDim2.fromOffset(100, 64), BackgroundTransparency = 1, Text = "→", Font = Enum.Font.GothamBold, TextSize = 62, TextColor3 = INK }, cover)
for _, b in ipairs({ nav.prev, nav.next }) do
	b.MouseEnter:Connect(function() TweenService:Create(b, TweenInfo.new(0.12), { TextColor3 = RED, TextSize = 70 }):Play() end)
	b.MouseLeave:Connect(function() TweenService:Create(b, TweenInfo.new(0.12), { TextColor3 = INK, TextSize = 62 }):Play() end)
end
-- marque-page rouge en haut a droite : fermer le livre pour voir le lobby
local closeBtn = new("TextButton", { ZIndex = 12, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(1, -80, 0, -8), Size = UDim2.fromOffset(52, 92), BackgroundColor3 = Color3.fromRGB(120, 18, 16),
	BorderSizePixel = 0, Text = "X", Font = Enum.Font.GothamBold, TextSize = 26, TextColor3 = Color3.fromRGB(240, 225, 200), TextYAlignment = Enum.TextYAlignment.Bottom, AutoButtonColor = false }, cover)
new("UIPadding", { PaddingBottom = UDim.new(0, 14) }, closeBtn)
new("UIGradient", { Rotation = 0, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 150, 150)) }, closeBtn)
closeBtn.MouseEnter:Connect(function() TweenService:Create(closeBtn, TweenInfo.new(0.12), { Size = UDim2.fromOffset(52, 104) }):Play() end)
closeBtn.MouseLeave:Connect(function() TweenService:Create(closeBtn, TweenInfo.new(0.12), { Size = UDim2.fromOffset(52, 92) }):Play() end)
nav.num = new("TextLabel", { ZIndex = 8, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.75, 0, 0, 596), Size = UDim2.fromOffset(120, 30), BackgroundTransparency = 1, Font = Enum.Font.Garamond, TextSize = 18, TextColor3 = INK2 }, cover)

---------------------------------------------------------------- tourner la page
local flipping = false
flip = function(dir, swap)
	if flipping then return end
	flipping = true
	sound(SND_PAGE, 0.6)
	-- 1) la page qui se souleve (droite si on avance, gauche si on recule) se replie vers la reliure
	local from = dir > 0 and rightPage or leftPage
	local f1 = new("ImageLabel", { ZIndex = 20, Image = IMG.paper, ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(dir > 0 and 0 or 1, 0), Position = UDim2.fromOffset(dir > 0 and 520 or 520, 25), Size = UDim2.fromOffset(PW, PH), BackgroundColor3 = Color3.fromRGB(232, 220, 192) }, cover)
	if dir < 0 then f1.Position = UDim2.fromOffset(520, 25) end
	local sh = new("Frame", { ZIndex = 21, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, BorderSizePixel = 0 }, f1)
	from.Visible = true
	local t1 = TweenService:Create(f1, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromOffset(0, PH + 14), Position = f1.Position - UDim2.fromOffset(0, 7) })
	TweenService:Create(sh, TweenInfo.new(0.22), { BackgroundTransparency = 0.55 }):Play()
	t1:Play(); t1.Completed:Wait(); f1:Destroy()
	swap()
	-- 2) elle retombe de l'autre cote
	local f2 = new("ImageLabel", { ZIndex = 20, Image = IMG.paper, ScaleType = Enum.ScaleType.Crop, BorderSizePixel = 0, AnchorPoint = Vector2.new(dir > 0 and 1 or 0, 0),
		Position = UDim2.fromOffset(520, 18), Size = UDim2.fromOffset(0, PH + 14), BackgroundColor3 = Color3.fromRGB(232, 220, 192) }, cover)
	local sh2 = new("Frame", { ZIndex = 21, Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.55, BorderSizePixel = 0 }, f2)
	local t2 = TweenService:Create(f2, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(PW, PH), Position = UDim2.fromOffset(520, 25) })
	TweenService:Create(sh2, TweenInfo.new(0.24), { BackgroundTransparency = 1 }):Play()
	t2:Play(); t2.Completed:Wait()
	TweenService:Create(f2, TweenInfo.new(0.12), { ImageTransparency = 1, BackgroundTransparency = 1 }):Play()
	task.wait(0.12); f2:Destroy()
	flipping = false
end

nav.prev.MouseButton1Click:Connect(function() if index > 1 then flip(-1, function() index -= 1; draw() end) end end)
nav.next.MouseButton1Click:Connect(function() if index < #STORIES then flip(1, function() index += 1; draw() end) end end)
UIS.InputBegan:Connect(function(i, gp)
	if gp or not holder.Visible or mode ~= "story" then return end
	if i.KeyCode == Enum.KeyCode.Right and index < #STORIES then flip(1, function() index += 1; draw() end)
	elseif i.KeyCode == Enum.KeyCode.Left and index > 1 then flip(-1, function() index -= 1; draw() end) end
end)
-- glisser le doigt (telephone)
local swipeX
holder.InputBegan:Connect(function(i) if i.UserInputType == Enum.UserInputType.Touch then swipeX = i.Position.X end end)
holder.InputEnded:Connect(function(i)
	if i.UserInputType ~= Enum.UserInputType.Touch or not swipeX or mode ~= "story" then return end
	local dx = i.Position.X - swipeX; swipeX = nil
	if dx < -60 and index < #STORIES then flip(1, function() index += 1; draw() end)
	elseif dx > 60 and index > 1 then flip(-1, function() index -= 1; draw() end) end
end)

---------------------------------------------------------------- visibilite : seulement au lobby, hors party
-- livre ferme : un petit livre en bas de l'ecran pour le rouvrir
local closed, shown = false, false
local mini = new("TextButton", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(250, 70), BackgroundColor3 = Color3.fromRGB(58, 34, 22),
	BorderSizePixel = 0, Text = "", AutoButtonColor = false, Visible = false }, gui)
corner(mini, 8)
new("UIStroke", { Color = Color3.fromRGB(25, 14, 9), Thickness = 3 }, mini)
new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 235, 220), Color3.fromRGB(150, 120, 105)) }, mini)
new("Frame", { Position = UDim2.fromOffset(10, 8), Size = UDim2.new(1, -20, 1, -16), BackgroundTransparency = 1 }, mini)
local frameLine = new("UIStroke", { Color = Color3.fromRGB(196, 160, 90), Thickness = 1.5, Transparency = 0.3 }, mini:GetChildren()[#mini:GetChildren()])
local miniTxt = new("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.Fondamento, TextSize = 28, TextColor3 = Color3.fromRGB(214, 178, 100) }, mini)
local function setMini() miniTxt.Text = L() == "fr" and "Le livre des histoires" or "The book of stories" end
setMini()

local OPEN_POS, DOWN_POS = UDim2.new(0.58, 0, 0.53, 0), UDim2.new(0.5, 0, 1.75, 0)
local function refreshVisible()
	local lobby = player:GetAttribute("InMap") == nil and state.mine == nil
	gui.Enabled = lobby
	mini.Visible = lobby and closed and not shown
	local show = lobby and not closed
	if show and not shown then
		shown = true; holder.Visible = true; mini.Visible = false
		holder.Position = DOWN_POS; holder.Rotation = 7
		TweenService:Create(holder, TweenInfo.new(0.55, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = OPEN_POS, Rotation = 0 }):Play()
	elseif not show and shown then
		shown = false
		if lobby then
			local tw = TweenService:Create(holder, TweenInfo.new(0.45, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = DOWN_POS, Rotation = -7 })
			tw:Play(); tw.Completed:Wait()
			if not shown then holder.Visible = false; mini.Visible = closed and gui.Enabled end
		else
			holder.Visible = false
		end
	end
end
closeBtn.MouseButton1Click:Connect(function() sound(SND_PAGE, 0.5); closed = true; refreshVisible() end)
mini.MouseButton1Click:Connect(function() sound(SND_PAGE, 0.5); closed = false; refreshVisible() end)
mini.MouseEnter:Connect(function() TweenService:Create(mini, TweenInfo.new(0.12), { Position = UDim2.new(0.5, 0, 1, -30) }):Play() end)
mini.MouseLeave:Connect(function() TweenService:Create(mini, TweenInfo.new(0.12), { Position = UDim2.new(0.5, 0, 1, -22) }):Play() end)
PartyUpdate.OnClientEvent:Connect(function(list, mine)
	state.parties = list or {}
	local was = state.mine
	state.mine = mine
	if mode == "setup" then renderParties() end
	if was and not mine then mode = "story" ; draw() end
	refreshVisible()
end)
player:GetAttributeChangedSignal("InMap"):Connect(refreshVisible)
player:GetAttributeChangedSignal("Lang"):Connect(function() draw(); setMini() end)
holder.Visible = false
draw()
refreshVisible()
task.delay(1, function() PartyRequest:FireServer("Sync") end)
