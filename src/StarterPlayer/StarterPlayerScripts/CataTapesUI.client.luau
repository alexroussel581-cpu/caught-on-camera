-- Catacombes cote joueur : objectif, compteur de cassettes, enregistrements retrouves, presages du monstre.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local PPS = game:GetService("ProximityPromptService")
local Lighting = game:GetService("Lighting")
local player = Players.LocalPlayer
local ev = RS:WaitForChild("CataTapes")
local fev = RS:WaitForChild("FacelessEvent")

local function fr()
	local l = player:GetAttribute("Lang") or (string.sub(player.LocaleId, 1, 2) == "fr" and "fr" or "en")
	return l == "fr"
end

-- les enregistrements du groupe de 1998 (dans l'ordre ou on les retrouve)
local LOGS = {
	en = {
		"TAPE 1 - 11/03/98 - 01:41\n\"We're going without him, he's late as usual. Mathis says the old map leads to a room walled up since 1793. Battery 80%. Léa, say hi.\"",
		"TAPE 2 - 02:05\n\"Léa heard footsteps behind us. There's nobody behind us. Look at the walls... these scratches. They go the wrong way. From inside the rock.\"",
		"TAPE 3 - 02:21\n\"It doesn't have a face. It just stood there at the end of the light. Mathis ran the wrong way. We heard him for a long time. Then we didn't.\"",
		"TAPE 4 - 02:39\n\"The bones. It's putting them back. One by one, in the walls. Like it's building something. Like it's been doing it for two hundred years.\"",
		"TAPE 5 - ??:??\n\"I locked the grate behind me so it can't follow. The key's taped to this cassette. If it's you who finds this... I'm sorry we didn't wait for you.\"",
	},
	fr = {
		"CASSETTE 1 - 03/11/98 - 01h41\n« On y va sans lui, il est en retard comme d'hab. Mathis dit que le vieux plan mène à une salle murée depuis 1793. Batterie 80 %. Léa, dis bonjour. »",
		"CASSETTE 2 - 02h05\n« Léa a entendu des pas derrière nous. Il n'y a personne derrière nous. Regarde les murs... ces griffures. Elles vont dans le mauvais sens. De l'intérieur de la roche. »",
		"CASSETTE 3 - 02h21\n« Il n'a pas de visage. Il était juste là, au bout de la lumière. Mathis est parti du mauvais côté. On l'a entendu longtemps. Et puis plus rien. »",
		"CASSETTE 4 - 02h39\n« Les os. Il les remet en place. Un par un, dans les murs. Comme s'il construisait quelque chose. Comme s'il le faisait depuis deux cents ans. »",
		"CASSETTE 5 - ??h??\n« J'ai fermé la grille derrière moi pour qu'il ne me suive pas. La clé est scotchée sur cette cassette. Si c'est toi qui trouves ça... pardon de pas t'avoir attendu. »",
	},
}
-- deroulement de l'histoire (envoye par CataStory) : sous-titre + objectif
local STORY = {
	fr = {
		arrive = { "02h47. Personne au pont. Juste des traces de boue fraîches qui partent vers un trou dans le mur du tunnel.", "Suis les traces de Léa et Mathis" },
		crawl = { "Ils sont passés par là. Il va falloir ramper.", "Passe par la chatière" },
		galleries = { "« Léa ? … Mathis ? »\nRien. Juste l'écho. Le caméscope grésille, comme s'il captait quelque chose.", "Cherche ce qu'ils ont laissé — suis le grésillement" },
		collapse = { "Un grondement sourd… La chatière s'effondre dans un nuage de poussière.\nOn ne repartira pas par là.", "Trouve une autre sortie — suis le grésillement du caméscope" },
		tape1 = { "C'est la caméra de Léa. Ils sont descendus sans toi.", "Retrouve les cassettes de Léa" },
		tape3 = { "Quelque chose rôde dans les galeries. Ne cours pas : il entend.\nS'il te voit, cache-toi derrière les vieilles planches, au fond des culs-de-sac.", nil },
		key = { "Une clé, scotchée sur la cassette. Un courant d'air froid vient de quelque part...", "Rejoins le puits de sortie — suis le courant d'air" },
		exit = { "La grille est ouverte. Monte. Vite.", "Monte à l'échelle du puits" },
		hint_tunnel = { "Le trou est là, au pied du mur du tunnel.", nil },
		hint_crawl = { "Accroupis-toi et avance dans la chatière.", nil },
		hint_galleries = { "Les culs-de-sac cachent souvent des choses. Plus le caméscope grésille, plus tu es proche.", nil },
		hint_tapes = { "Plus le caméscope grésille, plus une cassette est proche. Fouille le fond des galeries sans issue.", nil },
		hint_key = { "Écoute : le vent vient du puits. Suis-le.", nil },
	},
	en = {
		arrive = { "2:47 AM. Nobody at the bridge. Just fresh muddy footprints leading to a hole in the tunnel wall.", "Follow Léa and Mathis's tracks" },
		crawl = { "They went through here. You'll have to crawl.", "Crawl through the gap" },
		galleries = { "\"Léa? … Mathis?\"\nNothing. Just the echo. The camcorder crackles, as if it's picking something up.", "Find what they left behind — follow the static" },
		collapse = { "A deep rumble… The crawlspace caves in behind you in a cloud of dust.\nThere's no going back that way.", "Find another way out — follow the camcorder's static" },
		tape1 = { "It's Léa's camera. They went down without you.", "Find Léa's tapes" },
		tape3 = { "Something is roaming the tunnels. Don't run: it can hear you.\nIf it sees you, hide behind the old planks at the end of the dead ends.", nil },
		key = { "A key, taped to the cassette. A cold draft is coming from somewhere...", "Reach the exit well — follow the draft" },
		exit = { "The grate is open. Climb. Now.", "Climb the well ladder" },
		hint_tunnel = { "The hole is right there, at the foot of the tunnel wall.", nil },
		hint_crawl = { "Crouch and move through the gap.", nil },
		hint_galleries = { "Dead ends often hide things. The louder the camcorder crackles, the closer you are.", nil },
		hint_tapes = { "The louder the static, the closer a tape is. Search the far end of the dead ends.", nil },
		hint_key = { "Listen: the wind comes from the well. Follow it.", nil },
	},
}
local TXT = {
	en = { goal = "Find the 5 lost tapes. The last one holds the key to the exit grate.", tapes = "TAPES", found = "%s found a tape", key = "Key found! Reach the well and unlock the grate.",
		locked = "Locked. The key is still down here somewhere. (%d/%d tapes)", unlocked = "%s unlocked the grate", pick = "Pick up", tape = "VHS tape", unlock = "Unlock", grate = "Padlocked grate", read = "Read", tomb = "Tombstone", hide = "Hide", leave = "Leave", planks = "Old planks", busy = "Someone's in there",
		aspairt = "« In memory of Philibert Aspairt, lost in this quarry on 3 November 1793, found eleven years later and buried in this same place on 26 April 1804. »",
		scratch = "Scratched into the base, in fresh marks: « IT WASN'T HIM »" },
	fr = { goal = "Retrouvez les 5 cassettes perdues. La dernière porte la clé de la grille de sortie.", tapes = "CASSETTES", found = "%s a trouvé une cassette", key = "Clé trouvée ! Rejoignez le puits et ouvrez la grille.",
		locked = "Cadenassée. La clé est encore quelque part en bas. (%d/%d cassettes)", unlocked = "%s a ouvert la grille", pick = "Ramasser", tape = "Cassette VHS", unlock = "Déverrouiller", grate = "Grille cadenassée", read = "Lire", tomb = "Pierre tombale", hide = "Se cacher", leave = "Sortir", planks = "Vieilles planches", busy = "Quelqu'un est déjà caché",
		aspairt = "« À la mémoire de Philibert Aspairt, perdu dans cette carrière le 3 novembre 1793, retrouvé onze ans après et inhumé en la même place le 26 avril 1804. »",
		scratch = "Gratté sur le socle, des traces toutes fraîches : « CE N'ÉTAIT PAS LUI »" },
}
local function T(k) return TXT[fr() and "fr" or "en"][k] end

local gui, counter, sub, objective, staticImg, trackBar
local windSnd, staticSnd
local setObjective, startWind
local function build()
	if gui then gui:Destroy() end
	gui = Instance.new("ScreenGui"); gui.Name = "CataTapes"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 22
	gui.Parent = player:WaitForChild("PlayerGui")
	counter = Instance.new("TextLabel"); counter.BackgroundTransparency = 1; counter.AnchorPoint = Vector2.new(0, 0)
	counter.Position = UDim2.new(0, 46, 0, 150); counter.Size = UDim2.fromOffset(260, 24); counter.Font = Enum.Font.Code; counter.TextSize = 18
	counter.TextXAlignment = Enum.TextXAlignment.Left; counter.TextColor3 = Color3.fromRGB(235, 235, 230); counter.TextStrokeTransparency = 0.6
	counter.Text = ""; counter.Parent = gui
	objective = Instance.new("TextLabel"); objective.BackgroundTransparency = 1; objective.Position = UDim2.new(0, 46, 0, 176); objective.Size = UDim2.fromOffset(420, 40)
	objective.Font = Enum.Font.Code; objective.TextSize = 15; objective.TextWrapped = true; objective.TextXAlignment = Enum.TextXAlignment.Left; objective.TextYAlignment = Enum.TextYAlignment.Top
	objective.TextColor3 = Color3.fromRGB(215, 205, 170); objective.TextStrokeTransparency = 0.6; objective.Text = ""; objective.Parent = gui
	staticImg = Instance.new("ImageLabel"); staticImg.BackgroundTransparency = 1; staticImg.Image = "rbxassetid://137988130041364"; staticImg.ScaleType = Enum.ScaleType.Tile
	staticImg.TileSize = UDim2.fromOffset(220, 220); staticImg.Size = UDim2.new(1, 240, 1, 240); staticImg.Position = UDim2.fromOffset(-120, -120); staticImg.ImageTransparency = 1; staticImg.ZIndex = 0; staticImg.Parent = gui
	trackBar = Instance.new("Frame"); trackBar.BackgroundColor3 = Color3.fromRGB(230, 230, 230); trackBar.BorderSizePixel = 0; trackBar.Size = UDim2.new(1, 0, 0, 6); trackBar.BackgroundTransparency = 1; trackBar.Parent = gui
	sub = Instance.new("TextLabel"); sub.BackgroundColor3 = Color3.new(0, 0, 0); sub.BackgroundTransparency = 1; sub.BorderSizePixel = 0
	sub.AnchorPoint = Vector2.new(0.5, 1); sub.Position = UDim2.new(0.5, 0, 1, -110); sub.Size = UDim2.new(0.62, 0, 0, 96)
	sub.Font = Enum.Font.Code; sub.TextSize = 18; sub.TextWrapped = true; sub.TextColor3 = Color3.fromRGB(240, 236, 220)
	sub.TextStrokeTransparency = 0.4; sub.TextTransparency = 1; sub.Text = ""; sub.Parent = gui
	-- telephone : sous-titres plus etroits (entre le joystick et les boutons), un peu plus haut
	local UIS_ = game:GetService("UserInputService")
	if UIS_.TouchEnabled and not UIS_.KeyboardEnabled then
		sub.Size = UDim2.new(0.5, 0, 0, 110); sub.Position = UDim2.new(0.5, 0, 1, -150); sub.TextSize = 16
		objective.Size = UDim2.fromOffset(300, 40); objective.TextSize = 14
	end
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0, 14); pad.PaddingRight = UDim.new(0, 14); pad.Parent = sub
end

local function setCount(n, total)
	if counter then counter.Text = string.format("%s  %d/%d", T("tapes"), n, total) end
end

local showId = 0
local function show(text, secs, typewriter)
	if not sub then return end
	showId += 1; local my = showId
	sub.BackgroundTransparency = 0.45; sub.TextTransparency = 0
	if typewriter then
		sub.Text = text; sub.MaxVisibleGraphemes = 0
		for i = 1, utf8.len(text) or #text do
			if my ~= showId then return end
			sub.MaxVisibleGraphemes = i; task.wait(0.022)
		end
	else
		sub.MaxVisibleGraphemes = -1; sub.Text = text
	end
	task.wait(secs)
	if my ~= showId then return end
	TweenService:Create(sub, TweenInfo.new(0.8), { TextTransparency = 1, BackgroundTransparency = 1 }):Play()
end

-- objectif affiche sous le compteur
setObjective = function(text)
	if not objective then return end
	objective.Text = "> " .. text
	objective.TextColor3 = Color3.fromRGB(255, 240, 190)
	TweenService:Create(objective, TweenInfo.new(2.5), { TextColor3 = Color3.fromRGB(215, 205, 170) }):Play()
end

-- courant d'air froid qui sort du puits (guide vers la sortie quand on a la cle)
startWind = function()
	if windSnd then return end
	local am = workspace:FindFirstChild("ActiveMaps")
	local map = am and am:FindFirstChild("Map_" .. tostring(player:GetAttribute("InMap")))
	local wl = map and map:FindFirstChild("WellLadder", true)
	if not wl then return end
	windSnd = Instance.new("Sound"); windSnd.SoundId = "rbxassetid://9119462099"; windSnd.Looped = true; windSnd.Volume = 0.9; windSnd.PlaybackSpeed = 0.55
	windSnd.RollOffMode = Enum.RollOffMode.InverseTapered; windSnd.RollOffMinDistance = 10; windSnd.RollOffMaxDistance = 170
	local eq = Instance.new("EqualizerSoundEffect"); eq.HighGain = -12; eq.LowGain = 3; eq.Parent = windSnd
	windSnd.Parent = wl; windSnd:Play()
end

-- le camescope grésille pres des cassettes (indice pour les trouver)
game:GetService("RunService").Heartbeat:Connect(function()
	if not (gui and staticImg) then return end
	local char = player.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local am = workspace:FindFirstChild("ActiveMaps")
	local map = am and am:FindFirstChild("Map_" .. tostring(player:GetAttribute("InMap")))
	local tapes = map and map:FindFirstChild("Tapes")
	local k = 0
	if hrp and tapes and not player:GetAttribute("Intro") then
		local d = math.huge
		for _, t in ipairs(tapes:GetChildren()) do if t:IsA("BasePart") then d = math.min(d, (t.Position - hrp.Position).Magnitude) end end
		k = math.clamp(1 - (d - 6) / 50, 0, 1)
	end
	local jitter = (math.random() < 0.3) and 1 or 0.6
	staticImg.ImageTransparency = 1 - 0.32 * k * jitter
	staticImg.Position = UDim2.fromOffset(-math.random(0, 200), -math.random(0, 200))
	if k > 0.45 and math.random() < 0.12 * k then
		trackBar.Position = UDim2.new(0, 0, math.random(), 0); trackBar.Size = UDim2.new(1, 0, 0, math.random(3, 14)); trackBar.BackgroundTransparency = 0.55
	else
		trackBar.BackgroundTransparency = 1
	end
	if not staticSnd then
		staticSnd = Instance.new("Sound"); staticSnd.SoundId = "rbxassetid://6648328129"; staticSnd.Looped = true; staticSnd.Volume = 0
		local eq = Instance.new("EqualizerSoundEffect"); eq.LowGain = -20; eq.MidGain = -4; eq.Parent = staticSnd
		staticSnd.Parent = game:GetService("SoundService"); staticSnd:Play()
	end
	staticSnd.Volume = 0.22 * k * jitter
end)

local function inCata() return player:GetAttribute("InMap") ~= nil and player:GetAttribute("PendingMap") == "map02" end

player:GetAttributeChangedSignal("InMap"):Connect(function()
	if inCata() then
		build(); setCount(0, 5)
	elseif gui then
		gui:Destroy(); gui = nil; counter = nil; sub = nil; objective = nil; staticImg = nil; trackBar = nil
		if windSnd then windSnd:Destroy(); windSnd = nil end
		if staticSnd then staticSnd:Destroy(); staticSnd = nil end
	end
end)

ev.OnClientEvent:Connect(function(kind, a, b, c)
	if not gui then return end
	if kind == "Found" then
		local n, total, who = a, b, c
		setCount(n, total)
		local logs = LOGS[fr() and "fr" or "en"]
		local head = (who ~= player.DisplayName) and (string.format(T("found"), who) .. "\n") or ""
		task.spawn(show, head .. (logs[n] or ""), 6, true)
	elseif kind == "Locked" then
		task.spawn(show, string.format(T("locked"), a, b), 3.5)
	elseif kind == "Unlocked" then
		task.spawn(show, string.format(T("unlocked"), a), 3)
	elseif kind == "Story" then
		task.spawn(function()
			while player:GetAttribute("Intro") do task.wait(0.25) end -- apres l'intro de la chambre
			local k = a:gsub("^resume_", "")
			local resume = k ~= a
			if k == "tapes" then k = "tape1" end
			local st = STORY[fr() and "fr" or "en"][k]
			if not st or not gui then return end
			if k == "key" then startWind() end
			if st[2] then setObjective(st[2]) end
			if resume then return end
			if k == "tape1" then task.wait(9) elseif k == "key" then task.wait(11) elseif k == "arrive" then task.wait(2.5) end
			if gui then show(st[1], 5.5, true) end
		end)
	elseif kind == "Aspairt" then
		task.spawn(function()
			show(T("aspairt"), 3, true)
			show(T("scratch"), 4, true)
		end)
	end
end)

-- textes des invites dans la langue du joueur
PPS.PromptShown:Connect(function(pr)
	local k = pr:GetAttribute("Kind")
	if k == "Tape" then pr.ActionText = T("pick"); pr.ObjectText = T("tape")
	elseif k == "Grate" then pr.ActionText = T("unlock"); pr.ObjectText = T("grate")
	elseif k == "Aspairt" then pr.ActionText = T("read"); pr.ObjectText = T("tomb")
	elseif k == "Hide" then
		local mine = player:GetAttribute("Hiding")
		pr.ActionText = mine and T("leave") or T("hide")
		pr.ObjectText = (pr:GetAttribute("Busy") and not mine) and T("busy") or T("planks")
	end
end)
-- cachette : le texte de l'invite suit l'etat (entrer / sortir)
player:GetAttributeChangedSignal("Hiding"):Connect(function()
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d:GetAttribute("Kind") == "Hide" then
			local mine = player:GetAttribute("Hiding")
			d.ActionText = mine and T("leave") or T("hide")
			d.ObjectText = (d:GetAttribute("Busy") and not mine) and T("busy") or T("planks")
		end
	end
end)

-- presages : hurlement lointain, grondement, lampe qui faiblit
fev.OnClientEvent:Connect(function(kind)
	if kind ~= "Omen" or not inCata() then return end
	local function snd(id, vol, pitch)
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = vol; s.PlaybackSpeed = pitch
		local eq = Instance.new("EqualizerSoundEffect"); eq.HighGain = -30; eq.MidGain = -8; eq.LowGain = 4; eq.Parent = s
		local rv = Instance.new("ReverbSoundEffect"); rv.DecayTime = 4; rv.WetLevel = 0; rv.DryLevel = -8; rv.Parent = s
		s.Parent = workspace; s:Play(); game:GetService("Debris"):AddItem(s, 12)
	end
	snd(9114343925, 0.6, 0.7)          -- grondement
	task.wait(1.5)
	snd(103702724347967, 0.35, 0.55)   -- hurlement tres loin
	-- la lampe torche faiblit quelques secondes
	for i = 1, 16 do
		player:SetAttribute("FlashMul", math.random() < 0.5 and 0.08 or 0.55)
		task.wait(0.07 + math.random() * 0.12)
	end
	player:SetAttribute("FlashMul", nil)
end)
