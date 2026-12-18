-- Agrandit map02 : aile ouest (GRSWing) raccordee par 4 cases de la colonne 0.
-- Studio, mode Edit : require(clone)() une seule fois.
return function(seed)
	local function req(s) local c = s:Clone(); c.Parent = game.ServerStorage; local r = require(c); c:Destroy(); return r end
	local map = game.ServerStorage.Maps.map02
	if map:GetAttribute("WingBuilt") then return "deja fait" end
	local B = req(game.ServerStorage.Tools.CatacombBuilder)
	local D = req(game.ServerStorage.Tools.GRSWing)
	B.setKit("hd")
	local ORIGIN = Vector3.new(-80, 0, 0)
	-- 1) on vide les 4 cases de raccord (module, objets, murs invisibles)
	local function inCell(p, zc) return p.X > 0 and p.X < 8 and p.Z > zc - 4 and p.Z < zc + 4 end
	for _, y in ipairs(D.conns) do
		local zc = y * 8 + 4
		for _, f in ipairs({ map.Galleries, map.Props }) do
			for _, g in ipairs(f:GetChildren()) do
				local p = g:IsA("Model") and g:GetPivot().Position or (g:IsA("BasePart") and g.Position)
				if p and inCell(p, zc) then g:Destroy() end
			end
		end
		-- murs invisibles : on retire le volume de la case (decoupe des boites fusionnees)
		local lo, hi = Vector3.new(0, -50, zc - 4), Vector3.new(8, 50, zc + 4)
		for _, c in ipairs(map.Colliders:GetChildren()) do
			local r = c.CFrame - c.Position
			if r:FuzzyEq(CFrame.identity, 1e-3) then
				local a, b = c.Position - c.Size / 2, c.Position + c.Size / 2
				local ia = Vector3.new(math.max(a.X, lo.X), math.max(a.Y, lo.Y), math.max(a.Z, lo.Z))
				local ib = Vector3.new(math.min(b.X, hi.X), math.min(b.Y, hi.Y), math.min(b.Z, hi.Z))
				if ia.X < ib.X - 1e-3 and ia.Y < ib.Y - 1e-3 and ia.Z < ib.Z - 1e-3 then
					local pieces = {}
					local function add(p0, p1) if p1.X - p0.X > 1e-3 and p1.Y - p0.Y > 1e-3 and p1.Z - p0.Z > 1e-3 then pieces[#pieces + 1] = { p0, p1 } end end
					add(a, Vector3.new(ia.X, b.Y, b.Z))
					add(Vector3.new(ib.X, a.Y, a.Z), b)
					add(Vector3.new(ia.X, a.Y, a.Z), Vector3.new(ib.X, b.Y, ia.Z))
					add(Vector3.new(ia.X, a.Y, ib.Z), Vector3.new(ib.X, b.Y, b.Z))
					add(Vector3.new(ia.X, a.Y, ia.Z), Vector3.new(ib.X, ia.Y, ib.Z))
					add(Vector3.new(ia.X, ib.Y, ia.Z), Vector3.new(ib.X, b.Y, ib.Z))
					for _, pc in ipairs(pieces) do
						local n = c:Clone(); n.Size = pc[2] - pc[1]; n.CFrame = CFrame.new((pc[1] + pc[2]) / 2); n.Parent = map.Colliders
					end
					c:Destroy()
				end
			end
		end
	end
	-- 2) l'aile + les cases de raccord reconstruites
	local m = B.buildReal(D, seed or 23, ORIGIN)
	local cnt = 0
	for _, fname in ipairs({ "Galleries", "Colliders", "Props", "Decor" }) do
		local src = m:FindFirstChild(fname)
		if src then
			if fname == "Colliders" then req(game.ServerStorage.Tools.MergeColliders)(src) end
			for _, x in ipairs(src:GetChildren()) do x.Parent = map[fname]; cnt += 1 end
		end
	end
	local mud = m:FindFirstChild("Mud")
	if mud then
		-- boue seulement sous l'aile (l'ancienne couvre deja x >= 0)
		mud.Size = Vector3.new(80, mud.Size.Y, mud.Size.Z); mud.Position = Vector3.new(-40, mud.Position.Y, mud.Position.Z)
		mud.Name = "MudWing"; mud.Parent = map
	end
	m:Destroy()
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and d.Name ~= "WellExit" then d.CanTouch = false end
	end
	map:SetAttribute("WingBuilt", true)
	return cnt
end
