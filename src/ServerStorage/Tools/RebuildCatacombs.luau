-- Reconstruit entierement map02 (Studio, mode Edit) : require(clone)() depuis la barre de commande.
return function(seed)
	local function req(s) local c = s:Clone(); c.Parent = game.ServerStorage; local r = require(c); c:Destroy(); return r end
	local map = game.ServerStorage.Maps.map02
	local B = req(game.ServerStorage.Tools.CatacombBuilder)
	local D = req(game.ServerStorage.Tools.GRSData)
	B.setKit("hd")
	for _, c in ipairs(map:GetChildren()) do if c.Name ~= "Spawns" then c:Destroy() end end
	local m, grid, cellPos = B.buildReal(D, seed or 7, Vector3.zero)
	local e = D.marks.entree
	local sp = B.addTunnel(m, cellPos, e[1], e[2], 16)
	for _, x in ipairs(m:GetChildren()) do x.Parent = map end
	m:Destroy()
	for i, s in ipairs(map.Spawns:GetChildren()) do s.Position = sp[i] or sp[1] end
	-- ligne noire : calee sur le vrai plafond (collision precise temporaire)
	local lines = {}
	for _, d in ipairs(map.Decor:GetChildren()) do if d.Name == "LigneNoire" then lines[#lines + 1] = d end end
	local tmp = Instance.new("Folder"); tmp.Name = "TMP_CEIL"; tmp.Parent = workspace
	for i, g in ipairs(map.Galleries:GetChildren()) do
		if not g.Name:find("_p0") then
			for _, l in ipairs(lines) do
				if Vector3.new(g.Position.X - l.Position.X, 0, g.Position.Z - l.Position.Z).Magnitude < 7 then
					local c = g:Clone(); c.CollisionFidelity = Enum.CollisionFidelity.PreciseConvexDecomposition; c.Parent = tmp; break
				end
			end
		end
		if i % 40 == 0 then task.wait() end
	end
	task.wait(2)
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { tmp }
	for _, l in ipairs(lines) do
		local r = workspace:Raycast(Vector3.new(l.Position.X, 4, l.Position.Z), Vector3.new(0, 10, 0), rp)
		if r and r.Position.Y > 7.5 then l.Position = Vector3.new(l.Position.X, r.Position.Y - 0.012, l.Position.Z) end
	end
	tmp:Destroy()
	-- optimisation : murs invisibles fusionnes, pas d'evenements Touched inutiles
	req(game.ServerStorage.Tools.MergeColliders)(map.Colliders)
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "WellExit" then d.CanTouch = false end
	end
	return map
end
