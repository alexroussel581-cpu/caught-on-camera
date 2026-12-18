-- Cachettes des Catacombes : derriere de vieilles planches de cataphiles, au fond des culs-de-sac.
-- Cache sans etre vu : le Sans-Visage perd ta trace. Vu en train de te cacher : il vient te chercher.
-- Trop longtemps cache avec lui tout pres : il finit par t'entendre respirer.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local ev = RS:FindFirstChild("HideEvent") or Instance.new("RemoteEvent")
ev.Name = "HideEvent"; ev.Parent = RS
-- FacelessAI demande de sortir quelqu'un de sa cachette avant la mise a mort
local release = game.ServerStorage:FindFirstChild("HideRelease") or Instance.new("BindableFunction")
release.Name = "HideRelease"; release.Parent = game.ServerStorage

local CFG = { seeHide = 30, breathAfter = 50, breathRange = 14 }
local occ = {}   -- spot -> { p, t0, walk, jump }
local users = {} -- spot -> fonction d'utilisation (aussi pour les tests)
local test = game.ServerStorage:FindFirstChild("HideTest") or Instance.new("BindableEvent")
test.Name = "HideTest"; test.Parent = game.ServerStorage
test.Event:Connect(function(spot, p) if users[spot] then users[spot](p) end end)

local function monsters(map)
	local out = {}
	for _, m in ipairs(map:GetChildren()) do
		if m:IsA("Model") and m.Name:sub(1, 8) == "Faceless" then
			local h = m:FindFirstChild("HumanoidRootPart")
			if h then out[#out + 1] = { m = m, hrp = h, eye = (m:FindFirstChild("Head") or h).Position } end
		end
	end
	return out
end
local function los(map, a, b)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { map.Colliders }
	return workspace:Raycast(a, b - a, rp) == nil
end

local function leave(spot, silent)
	local o = occ[spot]; if not o then return end
	occ[spot] = nil
	local p = o.p
	local c = p.Character; local hrp = c and c:FindFirstChild("HumanoidRootPart"); local hum = c and c:FindFirstChildOfClass("Humanoid")
	if c then c:SetAttribute("Hidden", nil); c:SetAttribute("HideSeen", nil) end
	p:SetAttribute("Hiding", nil)
	if hrp and hum and not silent then
		hrp.Anchored = false
		hrp.CFrame = spot.Front.CFrame + Vector3.new(0, 0.2, 0)
		hum.WalkSpeed = o.walk; hum.JumpHeight = o.jump
	end
	local pr = spot.Front:FindFirstChildOfClass("ProximityPrompt")
	if pr then pr:SetAttribute("Busy", nil) end
	ev:FireClient(p, "Out")
end

release.OnInvoke = function(char)
	for spot, o in pairs(occ) do
		if o.p.Character == char then
			local hum = char:FindFirstChildOfClass("Humanoid")
			if hum then hum.WalkSpeed = o.walk; hum.JumpHeight = o.jump end
			leave(spot, true)
			return true
		end
	end
	return false
end

local function enter(spot, map, p)
	local c = p.Character; local hrp = c and c:FindFirstChild("HumanoidRootPart"); local hum = c and c:FindFirstChildOfClass("Humanoid")
	if not (hrp and hum) or hum.Health <= 0 or c:GetAttribute("Grabbed") or p:GetAttribute("Dead") then return end
	-- vu en train de se cacher ?
	local seen = false
	for _, mo in ipairs(monsters(map)) do
		if (mo.hrp.Position - hrp.Position).Magnitude < CFG.seeHide and los(map, mo.eye, hrp.Position + Vector3.new(0, 1.5, 0)) then seen = true end
	end
	occ[spot] = { p = p, t0 = os.clock(), walk = hum.WalkSpeed, jump = hum.JumpHeight }
	hum.WalkSpeed = 0; hum.JumpHeight = 0
	hrp.Anchored = true
	hrp.CFrame = spot.Inside.CFrame
	c:SetAttribute("Hidden", true)
	if seen then c:SetAttribute("HideSeen", true) end
	p:SetAttribute("Hiding", true)
	local pr = spot.Front:FindFirstChildOfClass("ProximityPrompt")
	if pr then pr:SetAttribute("Busy", true) end
	ev:FireClient(p, "In", spot.Inside.CFrame)
end

local function setup(map)
	local hides = map:FindFirstChild("Hides"); if not hides then return end
	for _, spot in ipairs(hides:GetChildren()) do
		local front = spot:FindFirstChild("Front")
		if front then
			local pr = Instance.new("ProximityPrompt")
			pr.ActionText = "Hide"; pr.ObjectText = "Old planks"; pr.HoldDuration = 0.35
			pr.MaxActivationDistance = 6; pr.RequiresLineOfSight = false; pr.KeyboardKeyCode = Enum.KeyCode.E
			pr:SetAttribute("Kind", "Hide")
			pr.Parent = front
			local function use(p)
				if tostring(p:GetAttribute("InMap")) ~= map.Name:sub(5) then return end
				local o = occ[spot]
				if o then
					if o.p == p then leave(spot) end
				elseif not p:GetAttribute("Hiding") then
					enter(spot, map, p)
				end
			end
			pr.Triggered:Connect(use)
			users[spot] = use
		end
	end
	-- respiration : cache trop longtemps avec le monstre tout pres
	task.spawn(function()
		while map.Parent do
			task.wait(1)
			for spot, o in pairs(occ) do
				if spot:IsDescendantOf(map) then
					local c = o.p.Character
					if not c or not c.Parent or o.p:GetAttribute("Dead") or tostring(o.p:GetAttribute("InMap")) ~= map.Name:sub(5) then
						occ[spot] = nil
					elseif os.clock() - o.t0 > CFG.breathAfter and not c:GetAttribute("HideSeen") then
						for _, mo in ipairs(monsters(map)) do
							if (mo.hrp.Position - spot.Inside.Position).Magnitude < CFG.breathRange then
								c:SetAttribute("HideSeen", true); ev:FireClient(o.p, "Heard")
							end
						end
					end
				end
			end
		end
	end)
end

local done = {}
local function watch(m)
	if done[m] then return end
	if m:IsA("Model") and m.Name:sub(1, 4) == "Map_" and m:FindFirstChild("Galleries") then
		done[m] = true; setup(m)
	end
end
workspace.DescendantAdded:Connect(function(d) if d:IsA("Model") and d.Name:sub(1, 4) == "Map_" then task.defer(watch, d) end end)
for _, d in ipairs(workspace:GetDescendants()) do if d:IsA("Model") and d.Name:sub(1, 4) == "Map_" then watch(d) end end

-- quitter la partie / mourir : on libere la cachette
Players.PlayerRemoving:Connect(function(p) for spot, o in pairs(occ) do if o.p == p then occ[spot] = nil end end end)
