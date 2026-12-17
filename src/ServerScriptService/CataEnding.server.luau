-- Fins de partie des Catacombes : un joueur qui atteint le haut du puits s'echappe.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local ev = RS:FindFirstChild("CataEnding") or Instance.new("RemoteEvent")
ev.Name = "CataEnding"; ev.Parent = RS

local done = {} -- [player] = true pendant la sequence de fin

local function hook(part)
	if not (part:IsA("BasePart") and part.Name == "WellExit") then return end
	part.Touched:Connect(function(hit)
		local char = hit:FindFirstAncestorOfClass("Model")
		local plr = char and Players:GetPlayerFromCharacter(char)
		if not plr or done[plr] or plr:GetAttribute("InMap") == nil then return end
		done[plr] = true
		plr:SetAttribute("Ending", part:GetAttribute("Ending") or "Escape")
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if hrp then hrp.Anchored = true end
		ev:FireClient(plr, part:GetAttribute("Ending") or "Escape")
		task.delay(15, function() done[plr] = nil end)
	end)
end

workspace.DescendantAdded:Connect(hook)
for _, d in ipairs(workspace:GetDescendants()) do hook(d) end

-- le client a fini l'ecran de fin : on libere le personnage (MapService le renvoie au lobby)
ev.OnServerEvent:Connect(function(plr, what)
	if what == "Done" then
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if hrp then hrp.Anchored = false end
	end
end)
Players.PlayerRemoving:Connect(function(p) done[p] = nil end)
