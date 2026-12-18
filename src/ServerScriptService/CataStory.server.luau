-- Deroulement de l'histoire des Catacombes (une instance par map de party).
-- Etapes : tunnel -> chatiere -> galeries (la chatiere s'effondre derriere le groupe) -> cassettes -> cle -> sortie.
-- Le serveur detecte la progression du groupe et envoie "Story"(cle) aux joueurs ; CataTapesUI affiche
-- le texte (sous-titre + objectif). Si personne n'avance pendant un moment, un indice est envoye.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local ev = RS:WaitForChild("CataTapes")

local HINT_DELAY = 100

local function playersOf(map)
	local pid = map.Name:sub(5)
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if tostring(p:GetAttribute("InMap")) == pid then t[#t + 1] = p end
	end
	return t
end
local function tell(map, key, a)
	for _, p in ipairs(playersOf(map)) do ev:FireClient(p, "Story", key, a) end
end

local function run(map)
	local crawl = map:FindFirstChild("CrawlZone", true)
	if not crawl then return end
	local stage = "tunnel"
	local galleriesT
	local last = os.clock()
	local function set(s, key)
		stage = s; last = os.clock()
		map:SetAttribute("Stage", s)
		tell(map, key or s)
	end
	map:SetAttribute("Stage", stage)
	task.wait(1)
	tell(map, "arrive")
	-- joueurs qui arrivent en cours de route : on leur redonne l'etape actuelle
	local seen = {}
	while map.Parent do
		task.wait(0.5)
		local ps = playersOf(map)
		for _, p in ipairs(ps) do
			if not seen[p] then seen[p] = true; if stage ~= "tunnel" then ev:FireClient(p, "Story", "resume_" .. stage) end end
		end
		local tapes = map:GetAttribute("Tapes") or 0
		local total = map:GetAttribute("TapesTotal") or 5
		if stage == "tunnel" or stage == "crawl" then
			for _, p in ipairs(ps) do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if hrp then
					local lp = crawl.CFrame:PointToObjectSpace(hrp.Position)
					if stage == "tunnel" and math.abs(lp.X) < crawl.Size.X / 2 + 2 and math.abs(lp.Z) < crawl.Size.Z / 2 + 2 then
						set("crawl"); break
					elseif lp.Z < -(crawl.Size.Z / 2 + 3) then
						set("galleries"); break
					end
				end
			end
		end
		-- eboulement : tout le groupe (vivant) a passe la chatiere -> elle s'effondre derriere eux
		if stage ~= "tunnel" and stage ~= "crawl" and not map:GetAttribute("CollapseNow") then
			galleriesT = galleriesT or os.clock()
			local allIn = #ps > 0
			for _, p in ipairs(ps) do
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if hrp and not p:GetAttribute("Dead") then
					local lp = crawl.CFrame:PointToObjectSpace(hrp.Position)
					if lp.Z > -(crawl.Size.Z / 2 + 6) then allIn = false end
				end
			end
			if allIn and os.clock() - galleriesT > 7 then
				map:SetAttribute("CollapseNow", true)
				last = os.clock()
				task.delay(3, function() if map.Parent then tell(map, "collapse") end end)
			end
		end
		if (stage == "galleries" or stage == "crawl" or stage == "tunnel") and tapes >= 1 then set("tapes", "tape1")
		elseif stage == "tapes" and tapes >= 3 and not map:GetAttribute("Told3") then map:SetAttribute("Told3", true); last = os.clock(); tell(map, "tape3")
		elseif stage == "tapes" and tapes >= total then set("key")
		elseif stage == "key" and map:GetAttribute("GrateOpen") then set("exit") end
		-- coince ? un indice
		if stage ~= "exit" and os.clock() - last > HINT_DELAY then
			last = os.clock()
			tell(map, "hint_" .. stage)
		end
		if stage == "exit" then break end
	end
end

local seenMaps = {}
local function watch(m)
	if seenMaps[m] or not (m:IsA("Model") and m.Name:sub(1, 4) == "Map_") then return end
	task.defer(function()
		if m:FindFirstChild("Galleries") and m:FindFirstChild("Well") then
			seenMaps[m] = true
			run(m)
		end
	end)
end
workspace.DescendantAdded:Connect(watch)
for _, d in ipairs(workspace:GetDescendants()) do watch(d) end
