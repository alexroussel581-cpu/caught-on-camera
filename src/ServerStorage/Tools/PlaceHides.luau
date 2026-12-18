-- Place les cachettes (planches de cataphiles) au fond de culs-de-sac de map02.
-- Studio, mode Edit : require(clone)(boardsTemplate?, rayColliders) ; relancer remplace les anciennes.
-- rayColliders : les Colliders d'une copie de la map posee dans workspace (les rayons ne voient pas ServerStorage).
-- planches : ServerStorage.Assets.Imports.HIDE.P_HideBoards (asset 99801672720583, Blender P_HideBoards.glb)
-- Chaque cachette : Model "Hide" { Boards (mesh), Front (invite), Inside (ou se tient le joueur) } + mur invisible "HideCol".
return function(boards, rayColliders)
	local map = game.ServerStorage.Maps.map02
	local HW = 2.8
	local old = map:FindFirstChild("Hides"); if old then old:Destroy() end
	for _, c in ipairs(map.Colliders:GetChildren()) do if c.Name == "HideCol" then c:Destroy() end end
	local hides = Instance.new("Folder"); hides.Name = "Hides"; hides.Parent = map
	local avoid = {}
	for _, s in ipairs(map.Spawns:GetChildren()) do avoid[#avoid + 1] = { s.Position, 45 } end
	local wl = map:FindFirstChild("WellLadder", true); if wl then avoid[#avoid + 1] = { wl.Position, 20 } end
	local asp = map:FindFirstChild("Aspairt", true); if asp then avoid[#avoid + 1] = { asp:GetPivot().Position, 12 } end
	local rp = RaycastParams.new(); rp.FilterType = Enum.RaycastFilterType.Include; rp.FilterDescendantsInstances = { rayColliders }
	local DIRS = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
	local cands = {}
	for _, g in ipairs(map.Galleries:GetChildren()) do
		if g.Name == "C_End_p0" then
			local c = Vector3.new(g.Position.X, 0, g.Position.Z)
			local ok = true
			for _, a in ipairs(avoid) do if (Vector3.new(a[1].X, 0, a[1].Z) - c).Magnitude < a[2] then ok = false end end
			if ok then
				local open = {}
				for _, d in ipairs(DIRS) do
					local r = workspace:Raycast(c + Vector3.new(0, 3, 0), d * 6, rp)
					if not r then open[#open + 1] = d end
				end
				if #open == 1 then cands[#cands + 1] = { c = c, d = -open[1] } end
			end
		end
	end
	-- bien reparties : chaque cachette loin des autres (une par zone)
	local rng = Random.new(5)
	local chosen = {}
	for _ = 1, 40 do
		local best, bs = nil, -1
		for _, k in ipairs(cands) do
			if not table.find(chosen, k) then
				local dmin = 1e9
				for _, o in ipairs(chosen) do dmin = math.min(dmin, (o.c - k.c).Magnitude) end
				local sc = dmin * rng:NextNumber(0.8, 1)
				if sc > bs then best, bs = k, sc end
			end
		end
		if not best or (#chosen > 0 and bs < 34) then break end
		chosen[#chosen + 1] = best
	end
	for i, k in ipairs(chosen) do
		local c, d = k.c, k.d
		local side = Vector3.new(math.abs(d.Z), 0, math.abs(d.X))
		-- on degage le fond du cul-de-sac (os, gravats...)
		for _, p in ipairs(map.Props:GetChildren()) do
			local pp = p:IsA("Model") and p:GetPivot().Position or (p:IsA("BasePart") and p.Position)
			if pp then
				local rel = pp - c
				if math.abs(rel:Dot(side)) < 3.2 and rel:Dot(d) > 0.2 and rel:Dot(d) < 4.2 and pp.Y < 4 then p:Destroy() end
			end
		end
		local m = Instance.new("Model"); m.Name = "Hide" .. i
		local plane = c + d * 0.85
		local look = CFrame.lookAt(plane, plane - d)          -- face avant tournee vers la galerie
		if boards then
			local b = boards:Clone(); b.Name = "Boards"; b.Anchored = true; b.CanCollide = false; b.CanTouch = false; b.CanQuery = false
			b.CFrame = look * CFrame.new(0, b.Size.Y / 2, 0) * (boards:GetAttribute("Rot") and CFrame.Angles(0, math.rad(boards:GetAttribute("Rot")), 0) or CFrame.identity)
			b.Parent = m
		end
		local front = Instance.new("Part"); front.Name = "Front"; front.Anchored = true; front.CanCollide = false; front.CanQuery = false; front.CanTouch = false
		front.Transparency = 1; front.Size = Vector3.new(1, 1, 1); front.CFrame = CFrame.lookAt(c - d * 0.9 + Vector3.new(0, 3, 0), c - d * 2 + Vector3.new(0, 3, 0)); front.Parent = m
		local inside = Instance.new("Part"); inside.Name = "Inside"; inside.Anchored = true; inside.CanCollide = false; inside.CanQuery = false; inside.CanTouch = false
		inside.Transparency = 1; inside.Size = Vector3.new(1, 1, 1); inside.CFrame = CFrame.lookAt(c + d * 1.95 + Vector3.new(0, 3, 0), c - d * 3 + Vector3.new(0, 3, 0)); inside.Parent = m
		m.PrimaryPart = front
		m.Parent = hides
		local col = Instance.new("Part"); col.Name = "HideCol"; col.Anchored = true; col.Transparency = 1; col.CanQuery = false; col.CanTouch = false; col.CastShadow = false
		col.Size = side * (2 * HW) + Vector3.new(0, 7, 0) + Vector3.new(math.abs(d.X), 0, math.abs(d.Z)) * 0.5
		col.CFrame = CFrame.new(plane + Vector3.new(0, 3.5, 0)); col.Parent = map.Colliders
	end
	return #chosen .. " cachettes / " .. #cands .. " culs-de-sac"
end
