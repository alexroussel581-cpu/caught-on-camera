-- Eau des zones inondees : vraie eau Roblox (Terrain) a la place d'une plaque.
-- Chaque partie a sa copie de map : on remplit l'eau a l'arrivee de la map et on la vide a son depart.
local Terrain = workspace.Terrain

-- eau calcaire des carrieres : claire, teinte vert-de-gris laiteuse, parfaitement immobile
Terrain.WaterColor = Color3.fromRGB(88, 110, 100)
Terrain.WaterTransparency = 0.62
Terrain.WaterReflectance = 0.55
Terrain.WaterWaveSize = 0.02
Terrain.WaterWaveSpeed = 1.5

local filled = {} -- map -> liste de zones

local function fill(map)
	if filled[map] then return end
	local zones = {}
	for _, p in ipairs(map:GetDescendants()) do
		if p:IsA("BasePart") and p:GetAttribute("Water") then
			-- la plaque marque la surface : on remplit du sol (y = 0) jusqu'a elle
			local top = p.Position.Y + p.Size.Y / 2
			local floorY = p:GetAttribute("FloorY") or -0.2
			local h = top - floorY
			local cf = CFrame.new(p.Position.X, floorY + h / 2, p.Position.Z)
			local size = Vector3.new(p.Size.X, h, p.Size.Z)
			Terrain:FillBlock(cf, size, Enum.Material.Water)
			table.insert(zones, { cf, size })
			p.Transparency = 1 -- la plaque ne sert plus que de reperes (sons de clapotis)
			p.CanCollide = false; p.CanQuery = false; p.CastShadow = false
		end
	end
	filled[map] = zones
end

local function drain(map)
	local zones = filled[map]
	if not zones then return end
	for _, z in ipairs(zones) do Terrain:FillBlock(z[1], z[2] + Vector3.new(0, 4, 0), Enum.Material.Air) end
	filled[map] = nil
end

local function watch(folder)
	folder.ChildAdded:Connect(function(m) task.defer(fill, m) end)
	folder.ChildRemoved:Connect(drain)
	for _, m in ipairs(folder:GetChildren()) do fill(m) end
end

local f = workspace:FindFirstChild("ActiveMaps")
if f then watch(f) end
workspace.ChildAdded:Connect(function(c) if c.Name == "ActiveMaps" then watch(c) end end)
