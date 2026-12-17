-- DoorController : portes d'hopital physiques
-- Chaque battant ("Leaf") a un attribut Open (0 = ferme, 1 = ouvert a 95 deg).
-- Le joueur saisit le battant a la souris et le pousse / tire (DoorClient) ; le serveur valide et replique Open.
-- Pour un monstre : DoorController.setOpen(porte, true) ouvre la porte ; DoorController.nearest(map, pos, rayon).
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DoorController = {}
local MAX_ANGLE = math.rad(95)
local anims = {}   -- leaf -> { from, to, t, dur }
local lastMove = {} -- leaf -> os.clock()

local function leavesOf(door)
	local list = {}
	for _, c in ipairs(door:GetChildren()) do
		if c:IsA("Model") and c.Name == "Leaf" then list[#list + 1] = c end
	end
	return list
end

local function applyLeaf(leaf, open)
	local closed = leaf:GetAttribute("ClosedPivot")
	if not closed then return end
	local sign = leaf:GetAttribute("Sign") or -1
	open = math.clamp(open, 0, 1)
	leaf:SetAttribute("Open", open)
	leaf:PivotTo(closed * CFrame.Angles(0, sign * open * MAX_ANGLE, 0))
end
DoorController.applyLeaf = applyLeaf

function DoorController.isOpen(door)
	for _, leaf in ipairs(leavesOf(door)) do
		if (leaf:GetAttribute("Open") or 0) > 0.15 then return true end
	end
	return false
end

function DoorController.setOpen(door, open, instant)
	door:SetAttribute("IsOpen", open)
	for _, leaf in ipairs(leavesOf(door)) do
		local target = open and 1 or 0
		if instant then
			anims[leaf] = nil
			applyLeaf(leaf, target)
		else
			local from = leaf:GetAttribute("Open") or 0
			anims[leaf] = { from = from, to = target, t = 0, dur = 0.5 + math.abs(target - from) * 0.9 }
		end
	end
end

function DoorController.toggle(door)
	if door:GetAttribute("Locked") == true then return end
	DoorController.setOpen(door, not DoorController.isOpen(door))
end

function DoorController.nearest(root, position, radius)
	local best, bestDist = nil, radius or 12
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Door") then
			local leaf = d:FindFirstChild("Leaf")
			if leaf and leaf.PrimaryPart then
				local dist = (leaf.PrimaryPart.Position - position).Magnitude
				if dist < bestDist then best, bestDist = d, dist end
			end
		end
	end
	return best
end

-- animation douce cote serveur (monstres, ecran tactile) : ~20 mises a jour / s, les clients lissent
local acc = 0
RunService.Heartbeat:Connect(function(dt)
	acc += dt
	if acc < 0.05 then return end
	local step = acc; acc = 0
	for leaf, a in pairs(anims) do
		if not leaf.Parent then anims[leaf] = nil continue end
		a.t += step
		local k = math.clamp(a.t / a.dur, 0, 1)
		local e = 1 - (1 - k) ^ 3
		applyLeaf(leaf, a.from + (a.to - a.from) * e)
		if k >= 1 then anims[leaf] = nil end
	end
end)

-- glisser a la souris (envoye par le client du joueur, ~15 fois / s)
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local drag = Remotes:WaitForChild("DoorDrag")
drag.OnServerEvent:Connect(function(player, leaf, open)
	if typeof(leaf) ~= "Instance" or not leaf:IsA("Model") or leaf.Name ~= "Leaf" or type(open) ~= "number" or open ~= open then return end
	local door = leaf.Parent
	if not door or not door:GetAttribute("Door") or door:GetAttribute("Locked") == true then return end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not leaf.PrimaryPart then return end
	if (root.Position - leaf.PrimaryPart.Position).Magnitude > 18 then return end
	anims[leaf] = nil
	applyLeaf(leaf, open)
	door:SetAttribute("IsOpen", open > 0.15)
end)

-- initialise toutes les portes d'une map clonee
function DoorController.setup(mapModel)
	local originCF = (mapModel.PrimaryPart and mapModel.PrimaryPart.CFrame) or CFrame.new()
	for _, d in ipairs(mapModel:GetDescendants()) do
		if d:IsA("Model") and d:GetAttribute("Door") then
			for _, leaf in ipairs(leavesOf(d)) do
				local closedRel = leaf:GetAttribute("ClosedRel")
				local openRel = leaf:GetAttribute("OpenRel")
				if closedRel and openRel then
					leaf:SetAttribute("ClosedPivot", originCF * closedRel)
					leaf:SetAttribute("OpenPivot", originCF * openRel)
					local rel = closedRel:ToObjectSpace(openRel)
					local _, yaw = rel:ToEulerAnglesYXZ()
					leaf:SetAttribute("Sign", yaw >= 0 and 1 or -1)
				end
				local prompt = leaf:FindFirstChild("DoorPrompt", true)
				if prompt then
					prompt.Triggered:Connect(function() DoorController.toggle(d) end)
				end
			end
			-- porte de depart : certaines entrouvertes, d'autres grandes ouvertes
			if d:GetAttribute("StartOpen") == true then
				for _, leaf in ipairs(leavesOf(d)) do applyLeaf(leaf, 0.25 + math.random() * 0.75) end
				d:SetAttribute("IsOpen", true)
			else
				for _, leaf in ipairs(leavesOf(d)) do applyLeaf(leaf, 0) end
			end
		end
	end
end

return DoorController
