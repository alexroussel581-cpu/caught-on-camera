-- Donnees des joueurs : argent, objets achetes, batteries de rechange.
-- DataStore "PlayerData_v1" ; dans Studio sans acces aux API, tout reste en memoire (rien n'est sauve).
-- Attributs du joueur (lus par l'interface et le jeu) : Money, Own_<objet>, Batteries.
-- L'argent se gagne en fin de partie : temps en vie + cassettes trouvees + grille ouverte.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local DataStoreService = game:GetService("DataStoreService")
local ShopConfig = require(RS:WaitForChild("Shared"):WaitForChild("ShopConfig"))

local Remotes = RS:WaitForChild("Remotes")
local function remote(class, name)
	local r = Remotes:FindFirstChild(name) or Instance.new(class)
	r.Name = name; r.Parent = Remotes; return r
end
local ShopBuy = remote("RemoteFunction", "ShopBuy")
local UseBattery = remote("RemoteEvent", "UseBattery")
local RunReward = remote("RemoteEvent", "RunReward")

local store
local ok = pcall(function() store = DataStoreService:GetDataStore("PlayerData_v1") end)
if not ok then store = nil end

local data = {}      -- [player] = { money, owned = {}, batteries }
local loaded = {}
local runs = {}      -- [player] = { t0, died, map }

local function apply(p)
	local d = data[p]; if not d then return end
	p:SetAttribute("Money", d.money)
	p:SetAttribute("Batteries", d.batteries)
	for _, it in ipairs(ShopConfig.Items) do
		if it.kind == "perm" then p:SetAttribute("Own_" .. it.id, d.owned[it.id] == true or nil) end
	end
end

local function load(p)
	local d
	if store then
		for i = 1, 3 do
			local s, res = pcall(function() return store:GetAsync("u_" .. p.UserId) end)
			if s then d = res; break end
			if tostring(res):find("StudioAccess") then break end -- Studio sans acces aux API : inutile d'insister
			task.wait(1.5 * i)
		end
	end
	d = type(d) == "table" and d or {}
	data[p] = { money = tonumber(d.money) or 0, owned = type(d.owned) == "table" and d.owned or {}, batteries = tonumber(d.batteries) or 0 }
	loaded[p] = true
	apply(p)
end

local function save(p)
	local d = data[p]
	if not (store and d and loaded[p]) then return end
	pcall(function()
		store:UpdateAsync("u_" .. p.UserId, function()
			return { money = d.money, owned = d.owned, batteries = d.batteries, v = 1 }
		end)
	end)
end

---------------------------------------------------------------- boutique
ShopBuy.OnServerInvoke = function(p, id)
	local d = data[p]; local it = ShopConfig.get(id)
	if not (d and it) then return false, "error" end
	if p:GetAttribute("InMap") ~= nil then return false, "in_map" end
	if it.kind == "perm" and d.owned[id] then return false, "owned" end
	if it.kind == "stack" and d.batteries >= (it.max or 99) then return false, "max" end
	if d.money < it.price then return false, "money" end
	d.money -= it.price
	if it.kind == "perm" then d.owned[id] = true else d.batteries += 1 end
	apply(p)
	task.spawn(save, p)
	return true
end

UseBattery.OnServerEvent:Connect(function(p)
	local d = data[p]
	if d and d.batteries > 0 and p:GetAttribute("InMap") ~= nil then
		d.batteries -= 1; apply(p)
	end
end)

---------------------------------------------------------------- gains de fin de partie
local function mapOf(p)
	local am = workspace:FindFirstChild("ActiveMaps")
	return am and am:FindFirstChild("Map_" .. tostring(p:GetAttribute("InMap")))
end

local function startRun(p)
	local run = { t0 = os.clock(), tapes = 0, grate = false }
	runs[p] = run
	task.spawn(function()
		-- on suit la map tant que le joueur y est (elle peut etre detruite avant la fin)
		while runs[p] == run do
			local m = mapOf(p)
			if m then
				run.tapes = math.max(run.tapes, m:GetAttribute("Tapes") or 0)
				run.grate = run.grate or m:GetAttribute("GrateOpen") == true
			end
			if p:GetAttribute("Dead") and not run.died then run.died = os.clock() end
			task.wait(1)
		end
	end)
end

local function endRun(p)
	local run = runs[p]; runs[p] = nil
	local d = data[p]
	if not (run and d) then return end
	local R = ShopConfig.Reward
	local alive = (run.died or os.clock()) - run.t0
	if alive < 20 then return end -- partie quittee tout de suite : rien
	local surv = math.min(R.surviveCap, math.floor(alive / 10) * R.perTenSec)
	local tapes = run.tapes * R.perTape
	local grate = run.grate and R.grate or 0
	local total = R.base + surv + tapes + grate
	d.money += total
	apply(p)
	task.spawn(save, p)
	RunReward:FireClient(p, { total = total, base = R.base, survive = surv, seconds = math.floor(alive), tapes = run.tapes, tapeMoney = tapes, grate = grate })
end

local function hook(p)
	task.spawn(load, p)
	p:GetAttributeChangedSignal("InMap"):Connect(function()
		if p:GetAttribute("InMap") ~= nil then
			if not runs[p] then startRun(p) end
		else
			endRun(p)
		end
	end)
end
Players.PlayerAdded:Connect(hook)
for _, p in ipairs(Players:GetPlayers()) do hook(p) end

Players.PlayerRemoving:Connect(function(p)
	if runs[p] then endRun(p) end
	save(p)
	data[p] = nil; loaded[p] = nil
end)

-- sauvegarde de securite toutes les 2 minutes + a l'arret du serveur
task.spawn(function()
	while true do
		task.wait(120)
		for _, p in ipairs(Players:GetPlayers()) do save(p) end
	end
end)
game:BindToClose(function()
	for _, p in ipairs(Players:GetPlayers()) do
		if runs[p] then endRun(p) end
		save(p)
	end
end)

-- tests dans Studio : ServerStorage.GiveMoney:Fire(joueur, montant)
if game:GetService("RunService"):IsStudio() then
	local b = game.ServerStorage:FindFirstChild("GiveMoney") or Instance.new("BindableEvent")
	b.Name = "GiveMoney"; b.Parent = game.ServerStorage
	b.Event:Connect(function(p, n) local d = data[p]; if d then d.money += n; apply(p) end end)
end
