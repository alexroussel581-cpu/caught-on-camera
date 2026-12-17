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
		"TAPE 1 - 03/11/98 - 23:40\n\"We're in. Mathis says the old map leads to a sealed room nobody's entered since 1793. Battery 80%. Léa, say hi.\"",
		"TAPE 2 - 01:15\n\"Léa heard footsteps behind us. There's nobody behind us. Look at the walls... these scratches. They go the wrong way. From inside the rock.\"",
		"TAPE 3 - 02:02\n\"It doesn't have a face. It just stood there at the end of the light. Mathis ran the wrong way. We heard him for a long time. Then we didn't.\"",
		"TAPE 4 - 02:47\n\"The bones. It's putting them back. One by one, in the walls. Like it's building something. Like it's been doing it for two hundred years.\"",
		"TAPE 5 - ??:??\n\"I locked the grate behind me so it can't follow. The key's taped to this cassette. If you find this... the street is right up there. I can hear the cars.\"",
	},
	fr = {
		"CASSETTE 1 - 03/11/98 - 23h40\n« On y est. Mathis dit que le vieux plan mène à une salle murée où personne n'est entré depuis 1793. Batterie 80 %. Léa, dis bonjour. »",
		"CASSETTE 2 - 01h15\n« Léa a entendu des pas derrière nous. Il n'y a personne derrière nous. Regarde les murs... ces griffures. Elles vont dans le mauvais sens. De l'intérieur de la roche. »",
		"CASSETTE 3 - 02h02\n« Il n'a pas de visage. Il était juste là, au bout de la lumière. Mathis est parti du mauvais côté. On l'a entendu longtemps. Et puis plus rien. »",
		"CASSETTE 4 - 02h47\n« Les os. Il les remet en place. Un par un, dans les murs. Comme s'il construisait quelque chose. Comme s'il le faisait depuis deux cents ans. »",
		"CASSETTE 5 - ??h??\n« J'ai fermé la grille derrière moi pour qu'il ne me suive pas. La clé est scotchée sur cette cassette. Si tu la trouves... la rue est juste là-haut. J'entends les voitures. »",
	},
}
local TXT = {
	en = { goal = "Find the 5 lost tapes. The last one holds the key to the exit grate.", tapes = "TAPES", found = "%s found a tape", key = "Key found! Reach the well and unlock the grate.",
		locked = "Locked. The key is still down here somewhere. (%d/%d tapes)", unlocked = "%s unlocked the grate", pick = "Pick up", tape = "VHS tape", unlock = "Unlock", grate = "Padlocked grate", read = "Read", tomb = "Tombstone",
		aspairt = "« In memory of Philibert Aspairt, lost in this quarry on 3 November 1793, found eleven years later and buried in this same place on 26 April 1804. »",
		scratch = "Scratched into the base, in fresh marks: « IT WASN'T HIM »" },
	fr = { goal = "Retrouvez les 5 cassettes perdues. La dernière porte la clé de la grille de sortie.", tapes = "CASSETTES", found = "%s a trouvé une cassette", key = "Clé trouvée ! Rejoignez le puits et ouvrez la grille.",
		locked = "Cadenassée. La clé est encore quelque part en bas. (%d/%d cassettes)", unlocked = "%s a ouvert la grille", pick = "Ramasser", tape = "Cassette VHS", unlock = "Déverrouiller", grate = "Grille cadenassée", read = "Lire", tomb = "Pierre tombale",
		aspairt = "« À la mémoire de Philibert Aspairt, perdu dans cette carrière le 3 novembre 1793, retrouvé onze ans après et inhumé en la même place le 26 avril 1804. »",
		scratch = "Gratté sur le socle, des traces toutes fraîches : « CE N'ÉTAIT PAS LUI »" },
}
local function T(k) return TXT[fr() and "fr" or "en"][k] end

local gui, counter, sub
local function build()
	if gui then gui:Destroy() end
	gui = Instance.new("ScreenGui"); gui.Name = "CataTapes"; gui.ResetOnSpawn = false; gui.IgnoreGuiInset = true; gui.DisplayOrder = 22
	gui.Parent = player:WaitForChild("PlayerGui")
	counter = Instance.new("TextLabel"); counter.BackgroundTransparency = 1; counter.AnchorPoint = Vector2.new(0, 0)
	counter.Position = UDim2.new(0, 46, 0, 150); counter.Size = UDim2.fromOffset(260, 24); counter.Font = Enum.Font.Code; counter.TextSize = 18
	counter.TextXAlignment = Enum.TextXAlignment.Left; counter.TextColor3 = Color3.fromRGB(235, 235, 230); counter.TextStrokeTransparency = 0.6
	counter.Text = ""; counter.Parent = gui
	sub = Instance.new("TextLabel"); sub.BackgroundColor3 = Color3.new(0, 0, 0); sub.BackgroundTransparency = 1; sub.BorderSizePixel = 0
	sub.AnchorPoint = Vector2.new(0.5, 1); sub.Position = UDim2.new(0.5, 0, 1, -110); sub.Size = UDim2.new(0.62, 0, 0, 96)
	sub.Font = Enum.Font.Code; sub.TextSize = 18; sub.TextWrapped = true; sub.TextColor3 = Color3.fromRGB(240, 236, 220)
	sub.TextStrokeTransparency = 0.4; sub.TextTransparency = 1; sub.Text = ""; sub.Parent = gui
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

local function inCata() return player:GetAttribute("InMap") ~= nil and player:GetAttribute("PendingMap") == "map02" end

player:GetAttributeChangedSignal("InMap"):Connect(function()
	if inCata() then
		build(); setCount(0, 5)
		task.spawn(function()
			task.wait(1)
			while player:GetAttribute("Intro") do task.wait(0.25) end -- apres l'intro de la chambre
			task.wait(6)
			if inCata() then show(T("goal"), 5) end
		end)
	elseif gui then
		gui:Destroy(); gui = nil; counter = nil; sub = nil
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
		if n >= total then task.delay(14, function() if gui then show(T("key"), 5) end end) end
	elseif kind == "Locked" then
		task.spawn(show, string.format(T("locked"), a, b), 3.5)
	elseif kind == "Unlocked" then
		task.spawn(show, string.format(T("unlocked"), a), 3)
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
	elseif k == "Aspairt" then pr.ActionText = T("read"); pr.ObjectText = T("tomb") end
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
