-- CatacombBuilder : assemble les modules Blender (import CATA1) en labyrinthe de galeries
local B = {}
local IMP = game.ServerStorage.Assets.Imports.CATA2
local CELL, H, HW = 8, 9, 2.8
-- origine Blender (x, y) de chaque module -> (-x + OFF.X, OFF.Y, y + OFF.Z) dans l'import CATA2
local OFF = Vector3.new(-12.8475, 13.97, -5.5237)
local PROPS = IMP          -- objets (os, gravats...) toujours pris dans CATA2
local PROPS_OFF = OFF
-- kit de galeries : "std" (CATA2) ou "hd" (CATA3, 3 pieces par module)
function B.setKit(kind)
	if kind == "hd" then
		IMP = game.ServerStorage.Assets.Imports.CATA3; OFF = Vector3.new(25.745, 2.84, -4.959)
	else
		IMP = game.ServerStorage.Assets.Imports.CATA2; OFF = Vector3.new(-12.8475, 13.97, -5.5237)
	end
end
local ORIG = { C_Straight = { 0, -60 }, C_Straight_B = { 25, -60 }, C_Corner = { 50, -60 }, C_T = { 75, -60 }, C_Cross = { 100, -60 }, C_End = { 125, -60 }, C_Room = { 150, -60 }, C_EndWell = { 175, -60 }, P_WellShaft = { 200, -60 },
	P_Rubble = { 0, -100 }, P_Rocks = { 10, -100 }, P_Candles = { 20, -100 }, P_Trash = { 30, -100 }, P_Bones = { 40, -100 }, P_Shoring = { 50, -100 },
	P_Plaque1 = { 60, -100 }, P_Plaque2 = { 70, -100 }, P_Plaque3 = { 80, -100 }, P_Plaque4 = { 90, -100 }, P_Plaque5 = { 100, -100 } }
-- ouvertures (repere Roblox du module) : E blender = -X roblox
local DIRS = { W = Vector3.new(-1, 0, 0), E = Vector3.new(1, 0, 0), N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1) }
local OPEN = { C_Straight = { "W", "E" }, C_Straight_B = { "W", "E" }, C_Corner = { "W", "S" }, C_T = { "W", "E", "S" }, C_Cross = { "W", "E", "N", "S" }, C_End = { "W" } }

local function collider(parent, size, cf)
	local p = Instance.new("Part"); p.Anchored = true; p.Size = size; p.CFrame = cf
	p.Transparency = 1; p.CanQuery = false; p.CastShadow = false; p.Name = "Col"; p.Parent = parent
end

local function place(parent, name, cf)
	local isTile = name:sub(1, 2) == "C_" or name == "P_WellShaft"
	local src = isTile and IMP or PROPS
	local off = isTile and OFF or PROPS_OFF
	local node = src:FindFirstChild(name .. "_Node")
	local o = ORIG[name]
	local origin = Vector3.new(-o[1] + off.X, off.Y, o[2] + off.Z)
	local first
	for _, p in ipairs(node:GetChildren()) do
		if p:IsA("BasePart") then
			local c = p:Clone()
			c.CFrame = cf * CFrame.new(p.Position - origin)
			c.Anchored = true; c.CanCollide = false; c.CanQuery = true; c.CanTouch = false
			c.Parent = parent
			first = first or c
			if not isTile then return c end
		end
	end
	return first
end

-- panneau d'ossuaire (pose a l'origine : centre X/Z, bas a Y=0, face avant vers -Z)
local function ossuary(parent, cols, pos, d)
	local src = PROPS.C_Ossuary_Node.C_Ossuary
	local c = src:Clone()
	local p = pos + d * (HW - 0.45)
	c.CFrame = CFrame.lookAt(p, p - d) * CFrame.new(0, src.Size.Y / 2 - 0.05, 0)
	c.Anchored = true; c.CanCollide = false; c.CanTouch = false
	c.Parent = parent
	-- deuxieme rang par-dessus : les os montent jusqu'a la voute
	local top = c:Clone(); top.Name = "C_OssuaryTop"; top.CFrame = c.CFrame * CFrame.new(0, c.Size.Y - 0.06, 0); top.Parent = parent
	local along = Vector3.new(math.abs(d.Z), 0, math.abs(d.X))
	collider(cols, along * 8 + Vector3.new(math.abs(d.X), 0, math.abs(d.Z)) * 0.6 + Vector3.new(0, 4.3, 0), CFrame.new(p + Vector3.new(0, 2.15, 0)))
end

local PLAQUES = { "P_Plaque1", "P_Plaque2", "P_Plaque3", "P_Plaque4", "P_Plaque5" }
-- decor d'une case : objets contre les cotes fermes
local function dress(parent, pos, closed, rng, isEnd, noPlaque)
	if #closed == 0 then return end
	local function side() return closed[rng:NextInteger(1, #closed)] end
	local function along0(d) return Vector3.new(d.Z, 0, -d.X) end
	-- emplacements libres : deux objets au sol ne se chevauchent pas
	local used = {}
	local curD
	local function along(d, r)
		local best
		for _ = 1, 8 do
			local a = rng:NextNumber(-2.4, 2.4)
			local ok = true
			for _, u in ipairs(used) do if u[1] == d and math.abs(u[2] - a) < (r or 1.6) then ok = false end end
			if ok then best = a break end
		end
		best = best or 99
		table.insert(used, { d, best })
		return along0(d) * best
	end
	local r = rng:NextNumber()
	if isEnd or r < 0.12 then
		local d = side()
		place(parent, "P_Bones", CFrame.new(pos + d * 1.3 + along(d, 2.2)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	if r > 0.12 and r < 0.32 then
		local d = side()
		place(parent, "P_Rubble", CFrame.new(pos + d * 1.6 + along(d, 2.2)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	if rng:NextNumber() < 0.35 then
		local d = side()
		place(parent, "P_Rocks", CFrame.new(pos + d * 1.7 + along(d)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	if rng:NextNumber() < 0.12 then
		local d = side()
		place(parent, "P_Candles", CFrame.new(pos + d * 2.0 + along(d)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	if rng:NextNumber() < 0.1 then
		local d = side()
		place(parent, "P_Trash", CFrame.new(pos + d * 1.5 + along(d)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0))
	end
	if rng:NextNumber() < 0.08 then
		local d = side()
		local p = pos + d * 2.25 + along(d, 1)
		place(parent, "P_Shoring", CFrame.lookAt(p, p - d) * CFrame.Angles(0, 0, rng:NextNumber(-0.04, 0.04)))
	end
	if not noPlaque and rng:NextNumber() < 0.1 then
		local d = side()
		local p = pos + d * (HW - 0.05) + Vector3.new(0, 6.4 + rng:NextNumber(-0.3, 0.3), 0) + along0(d) * rng:NextNumber(-1.5, 1.5)
		place(parent, PLAQUES[rng:NextInteger(1, #PLAQUES)], CFrame.lookAt(p, p - d) * CFrame.Angles(0, 0, rng:NextNumber(-0.03, 0.03)))
	end
end

local function key(set)
	local t = {}
	for d in pairs(set) do t[#t + 1] = d end
	table.sort(t); return table.concat(t)
end
local function rotDir(v, yaw) return (CFrame.Angles(0, yaw, 0) * CFrame.new(v)).Position end
local function dirName(v)
	for n, d in pairs(DIRS) do if (d - v).Magnitude < 0.1 then return n end end
end

local function pickTile(open, rng)
	local want = key(open)
	local cands = {}
	for name, list in pairs(OPEN) do
		for r = 0, 3 do
			local yaw = r * math.pi / 2
			local s = {}
			for _, d in ipairs(list) do s[dirName(rotDir(DIRS[d], yaw))] = true end
			if key(s) == want then cands[#cands + 1] = { name, yaw } end
		end
	end
	if #cands == 0 then return nil end
	-- deux variantes de couloir droit
	return cands[rng:NextInteger(1, #cands)]
end


-- grille : labyrinthe par exploration en profondeur + quelques boucles
function B.build(w, h, seed, origin, noRooms)
	local rng = Random.new(seed or 1)
	origin = origin or Vector3.new(0, 0, 0)
	local model = Instance.new("Model"); model.Name = "Catacombs"
	local tiles = Instance.new("Folder"); tiles.Name = "Galleries"; tiles.Parent = model
	local cols = Instance.new("Folder"); cols.Name = "Colliders"; cols.Parent = model
	local cells = {}
	for x = 1, w do cells[x] = {} for z = 1, h do cells[x][z] = { open = {}, seen = false } end end
	local function link(x, z, nx, nz)
		local d = Vector3.new(nx - x, 0, nz - z)
		cells[x][z].open[dirName(d)] = true
		cells[nx][nz].open[dirName(-d)] = true
	end
	-- salles 2x2 reservees
	local rooms = {}
	for i = 1, (noRooms and 0 or math.floor(w * h / 40)) do
		local rx, rz = rng:NextInteger(2, w - 2), rng:NextInteger(2, h - 2)
		local ok = true
		for _, r in ipairs(rooms) do if math.abs(r[1] - rx) < 4 and math.abs(r[2] - rz) < 4 then ok = false end end
		if ok then rooms[#rooms + 1] = { rx, rz } for ax = 0, 1 do for az = 0, 1 do cells[rx + ax][rz + az].room = #rooms end end end
	end
	local stack = { { 1, 1 } }; cells[1][1].seen = true
	while #stack > 0 do
		local c = stack[#stack]
		local nb = {}
		for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
			local nx, nz = c[1] + d[1], c[2] + d[2]
			if nx >= 1 and nx <= w and nz >= 1 and nz <= h and not cells[nx][nz].seen then nb[#nb + 1] = { nx, nz } end
		end
		if #nb == 0 then table.remove(stack) else
			local n = nb[rng:NextInteger(1, #nb)]
			local a, b = cells[c[1]][c[2]], cells[n[1]][n[2]]
			-- a l'interieur d'une salle : pas de liaison (la salle est ouverte d'office)
			if not (a.room and b.room and a.room == b.room) then link(c[1], c[2], n[1], n[2]) end
			b.seen = true; stack[#stack + 1] = n
		end
	end
	for i = 1, math.floor(w * h * 0.08) do
		local x, z = rng:NextInteger(1, w - 1), rng:NextInteger(1, h - 1)
		if rng:NextNumber() < 0.5 then if not (cells[x][z].room and cells[x+1][z].room) then link(x, z, x + 1, z) end
		else if not (cells[x][z].room and cells[x][z+1].room) then link(x, z, x, z + 1) end end
	end
	-- toutes les ouvertures des salles (2 par cote, au milieu des cases) sont reliees
	for x = 1, w do for z = 1, h do
		local c = cells[x][z]
		if c.room then
			for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
				local nx, nz = x + d[1], z + d[2]
				if nx >= 1 and nx <= w and nz >= 1 and nz <= h and cells[nx][nz].room ~= c.room then link(x, z, nx, nz) end
			end
		end
	end end
	-- pose des modules
	local props = Instance.new("Folder"); props.Name = "Props"; props.Parent = model
	-- zones d'ossuaire : galeries droites autour de 2 points
	local ossZones = {}
	for i = 1, 2 do ossZones[i] = { rng:NextInteger(2, w - 1), rng:NextInteger(2, h - 1) } end
	local function inOss(x, z)
		for _, o in ipairs(ossZones) do if math.abs(o[1] - x) + math.abs(o[2] - z) <= 3 then return true end end
	end
	local function cellPos(x, z) return origin + Vector3.new((x - 0.5) * CELL, 0, (z - 0.5) * CELL) end
	local placedRoom = {}
	for x = 1, w do for z = 1, h do
		local c = cells[x][z]
		local pos = cellPos(x, z)
		if c.room then
			if not placedRoom[c.room] then
				placedRoom[c.room] = true
				local center = pos + Vector3.new(CELL / 2, 0, CELL / 2)
				place(tiles, "C_Room", CFrame.new(center))
				-- la salle n'a d'ouverture qu'au milieu de chaque cote : on oriente les liaisons vers ces cases
				collider(cols, Vector3.new(16, 1, 16), CFrame.new(center + Vector3.new(0, -0.5, 0)))
				collider(cols, Vector3.new(16, 1, 16), CFrame.new(center + Vector3.new(0, 10.9, 0)))
				-- murs de la salle avec 2 ouvertures par cote (a +-4)
				for _, d in pairs(DIRS) do
					local al = Vector3.new(math.abs(d.Z), 0, math.abs(d.X))
					for _, seg in ipairs({ { -7.4, 1.2 }, { 0, 2.4 }, { 7.4, 1.2 } }) do
						collider(cols, al * seg[2] + Vector3.new(math.abs(d.X), 0, math.abs(d.Z)) * 1 + Vector3.new(0, 10.4, 0), CFrame.new(center + d * 7.5 + al * seg[1] + Vector3.new(0, 5.2, 0)))
					end
				end
				local closedR = {}
				for _, d in pairs(DIRS) do closedR[#closedR + 1] = d end
				for i = 1, 3 do
					local d = closedR[rng:NextInteger(1, 4)]
					place(props, i == 1 and "P_Bones" or "P_Rubble", CFrame.new(center + d * 5.5 + Vector3.new(d.Z, 0, -d.X) * rng:NextNumber(-1, 1)) * CFrame.Angles(0, rng:NextNumber(0, 6.28), 0))
				end
			end
		else
			local open = {}
			for d in pairs(c.open) do open[d] = true end
			local t = pickTile(open, rng)
			if t then
				place(tiles, t[1], CFrame.new(pos) * CFrame.Angles(0, t[2], 0))
				local closed = {}
				for n, d in pairs(DIRS) do if not open[n] then closed[#closed + 1] = d end end
				if inOss(x, z) and t[1]:sub(1, 10) == "C_Straight" then
					for _, d in ipairs(closed) do ossuary(props, cols, pos, d) end
				else
					dress(props, pos, closed, rng, t[1] == "C_End")
				end
				-- collisions : sol, plafond, 4 coins pleins, cotes fermes
				collider(cols, Vector3.new(CELL, 1, CELL), CFrame.new(pos + Vector3.new(0, -0.5, 0)))
				collider(cols, Vector3.new(CELL, 1, CELL), CFrame.new(pos + Vector3.new(0, H + 0.5, 0)))
				local cw = (CELL / 2 - HW)
				for _, s in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
					collider(cols, Vector3.new(cw, H, cw), CFrame.new(pos + Vector3.new(s[1] * (HW + cw / 2), H / 2, s[2] * (HW + cw / 2))))
				end
				for n, d in pairs(DIRS) do
					if not open[n] then
						local along = Vector3.new(math.abs(d.Z), 0, math.abs(d.X))
						local size = along * (2 * HW) + Vector3.new(math.abs(d.X), 0, math.abs(d.Z)) * cw + Vector3.new(0, H, 0)
						collider(cols, size, CFrame.new(pos + d * (HW + cw / 2) + Vector3.new(0, H / 2, 0)))
					end
				end
			end
		end
	end end
	-- boue : plaques sombres qui affleurent dans les creux du sol (cache aussi les raccords)
	local mud = Instance.new("Part"); mud.Name = "Mud"; mud.Anchored = true; mud.CanCollide = false; mud.CanQuery = false; mud.CastShadow = false
	mud.Size = Vector3.new(w * CELL, 0.2, h * CELL); mud.Position = origin + Vector3.new(w * CELL / 2, -0.19, h * CELL / 2)
	mud.Material = Enum.Material.Mud; mud.Color = Color3.fromRGB(66, 56, 44); mud.Parent = model
	model.WorldPivot = CFrame.new(origin)
	return model, cells
end

-- plaque de rue gravee avec le vrai nom (pierre + texte noir)
local function streetPlaque(parent, pos, d, name, rng)
	local txt = string.upper(name)
	for a, b in pairs({ ["é"] = "É", ["è"] = "È", ["ê"] = "Ê", ["ô"] = "Ô", ["à"] = "À", ["ç"] = "Ç" }) do txt = txt:gsub(a, b) end
	txt = txt:gsub("SAINT%-", "ST "):gsub("AVENUE", "AV."):gsub("BOULEVARD", "BOUL.")
	local w = math.clamp(#txt * 0.2 + 0.6, 2.4, 6.2)
	local p = Instance.new("Part"); p.Name = "StreetPlaque"; p.Anchored = true; p.CanCollide = false; p.CastShadow = false
	p.Size = Vector3.new(w, 0.75, 0.12); p.Material = Enum.Material.Limestone; p.Color = Color3.fromRGB(196, 188, 170)
	local at = pos + d * (HW - 0.12) + Vector3.new(0, 6.2 + rng:NextNumber(-0.25, 0.25), 0) + Vector3.new(d.Z, 0, -d.X) * rng:NextNumber(-1, 1)
	p.CFrame = CFrame.lookAt(at, at - d) * CFrame.Angles(0, 0, rng:NextNumber(-0.02, 0.02))
	local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 60
	g.LightInfluence = 1; g.Parent = p
	local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundTransparency = 1
	t.Text = txt; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(22, 20, 18); t.TextTransparency = 0.08
	t.FontFace = Font.new("rbxasset://fonts/families/Merriweather.json", Enum.FontWeight.Bold)
	local pad = Instance.new("UIPadding"); pad.PaddingLeft = UDim.new(0.05, 0); pad.PaddingRight = UDim.new(0.05, 0); pad.PaddingTop = UDim.new(0.18, 0); pad.PaddingBottom = UDim.new(0.18, 0); pad.Parent = t
	t.Parent = g
	p.Parent = parent
end

-- tags / graffitis : atlas 4x4 (512 px par case)
B.GRAFFITI = "rbxassetid://139532388256264"
local function graffiti(parent, at, normal, idx, size, rot)
	local p = Instance.new("Part"); p.Name = "Graffiti"; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
	p.Transparency = 1; p.Size = Vector3.new(size, size, 0.05)
	p.CFrame = CFrame.lookAt(at, at + normal) * CFrame.Angles(0, 0, rot or 0)
	local g = Instance.new("SurfaceGui"); g.Face = Enum.NormalId.Front; g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud; g.PixelsPerStud = 64; g.LightInfluence = 1; g.Parent = p
	local im = Instance.new("ImageLabel"); im.BackgroundTransparency = 1; im.Size = UDim2.fromScale(1, 1); im.Image = B.GRAFFITI
	-- Roblox ramene l'atlas a 1024 px : 256 px par case
	im.ImageRectSize = Vector2.new(256, 256); im.ImageRectOffset = Vector2.new((idx % 4) * 256, math.floor(idx / 4) * 256)
	im.ImageTransparency = 0.05; im.Parent = g
	p.Parent = parent
	return p
end
B.graffiti = graffiti

-- reseau reel (GRSData) : une case par troncon de rue
function B.buildReal(data, seed, origin)
	local rng = Random.new(seed or 1)
	origin = origin or Vector3.zero
	local model = Instance.new("Model"); model.Name = "Catacombs"
	local tiles = Instance.new("Folder"); tiles.Name = "Galleries"; tiles.Parent = model
	local cols = Instance.new("Folder"); cols.Name = "Colliders"; cols.Parent = model
	local props = Instance.new("Folder"); props.Name = "Props"; props.Parent = model
	local BIT = { E = 1, W = 2, S = 4, N = 8 }
	local grid = {}
	for y = 0, data.GH - 1 do
		local r = data.rows[y + 1]
		for x = 0, data.GW - 1 do
			local ch = r:sub(x + 1, x + 1)
			if ch ~= "." then
				local m = tonumber(ch, 16)
				local nm = data.nameRows[y + 1]:sub(x * 2 + 1, x * 2 + 2)
				grid[x .. "," .. y] = { m = m, name = tonumber(nm) and data.names[tonumber(nm) + 1] }
			end
		end
	end
	local function cellPos(x, y) return origin + Vector3.new((x + 0.5) * CELL, 0, (y + 0.5) * CELL) end
	local oss = data.marks.ossuaire
	-- puits de sortie : le cul-de-sac le plus eloigne de l'entree (hors ossuaire et zone inondee)
	local wellKey
	if data.marks.entree then
		local dist = {}
		local s0 = data.marks.entree[1] .. "," .. data.marks.entree[2]
		dist[s0] = 0; local q = { data.marks.entree }
		while #q > 0 do
			local c = table.remove(q, 1); local k0 = c[1] .. "," .. c[2]; local g0 = grid[k0]
			for n, b in pairs(BIT) do
				if g0 and bit32.band(g0.m, b) ~= 0 then
					local d = DIRS[n]; local k = (c[1] + d.X) .. "," .. (c[2] + d.Z)
					if grid[k] and not dist[k] then dist[k] = dist[k0] + 1; q[#q + 1] = { c[1] + d.X, c[2] + d.Z } end
				end
			end
		end
		local best = -1
		for k, d in pairs(dist) do
			local c = grid[k]; local x, y = k:match("(%-?%d+),(%-?%d+)"); x, y = tonumber(x), tonumber(y)
			local n = 0; for _, b in pairs(BIT) do if bit32.band(c.m, b) ~= 0 then n += 1 end end
			local fl = data.flood
			local wet = fl and math.abs(x - fl[1]) + math.abs(y - fl[2]) <= fl[3] + 1
			if n == 1 and not wet and math.abs(x - oss[1]) + math.abs(y - oss[2]) > 4 and d > best then best = d; wellKey = k end
		end
	end
	local wellInfo
	for key, c in pairs(grid) do
		local x, y = key:match("(%-?%d+),(%-?%d+)"); x, y = tonumber(x), tonumber(y)
		local pos = cellPos(x, y)
		local open = {}
		for n, b in pairs(BIT) do if bit32.band(c.m, b) ~= 0 then open[n] = true end end
		local t = pickTile(open, rng)
		local isWell = key == wellKey
		if t then
			local cf0 = CFrame.new(pos) * CFrame.Angles(0, t[2], 0)
			place(tiles, isWell and "C_EndWell" or t[1], cf0)
			collider(cols, Vector3.new(CELL, 1, CELL), CFrame.new(pos + Vector3.new(0, -0.5, 0)))
			if isWell then
				wellInfo = { cf = cf0, pos = pos }
				-- plafond troue (5 x 5 au centre)
				for _, s in ipairs({ { 0, -3.25, 8, 1.5 }, { 0, 3.25, 8, 1.5 }, { -3.25, 0, 1.5, 5 }, { 3.25, 0, 1.5, 5 } }) do
					collider(cols, Vector3.new(s[3], 1, s[4]), CFrame.new(pos + Vector3.new(s[1], H + 0.5, s[2])))
				end
			else
				collider(cols, Vector3.new(CELL, 1, CELL), CFrame.new(pos + Vector3.new(0, H + 0.5, 0)))
			end
			local cw = (CELL / 2 - HW)
			for _, s in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
				collider(cols, Vector3.new(cw, H, cw), CFrame.new(pos + Vector3.new(s[1] * (HW + cw / 2), H / 2, s[2] * (HW + cw / 2))))
			end
			local closed = {}
			for n, d in pairs(DIRS) do
				if not open[n] then
					closed[#closed + 1] = d
					local along = Vector3.new(math.abs(d.Z), 0, math.abs(d.X))
					local size = along * (2 * HW) + Vector3.new(math.abs(d.X), 0, math.abs(d.Z)) * cw + Vector3.new(0, H, 0)
					collider(cols, size, CFrame.new(pos + d * (HW + cw / 2) + Vector3.new(0, H / 2, 0)))
				end
			end
			local dist = math.abs(x - oss[1]) + math.abs(y - oss[2])
			if isWell then
				-- rien : le puits reste degage
			elseif false and dist <= 3 and t[1]:sub(1, 10) == "C_Straight" then   -- murs d'ossements retires (demande du joueur)
				for _, d in ipairs(closed) do ossuary(props, cols, pos, d) end
			else
				dress(props, pos, closed, rng, t[1] == "C_End", true)
				-- plaque au debut de chaque rue (changement de nom avec un voisin)
				if c.name and #closed > 0 then
					local change = false
					for n, d in pairs(DIRS) do
						local nb = grid[(x + d.X) .. "," .. (y + d.Z)]
						if open[n] and nb and nb.name ~= c.name then change = true end
					end
					if (change and rng:NextNumber() < 0.45) or rng:NextNumber() < 0.04 then
						streetPlaque(props, pos, closed[rng:NextInteger(1, #closed)], c.name, rng)
					end
				end
				-- tags des cataphiles (plus nombreux pres de l'entree)
				local ent = data.marks.entree or { 0, 0 }
				local near = math.abs(x - ent[1]) + math.abs(y - ent[2]) < 6
				if #closed > 0 and rng:NextNumber() < (near and 0.55 or 0.16) then
					local d = closed[rng:NextInteger(1, #closed)]
					local sz = rng:NextNumber(2.6, 4.2)
					local at = pos + d * (HW - 0.28) + Vector3.new(0, rng:NextNumber(2.4, 5.2), 0) + Vector3.new(d.Z, 0, -d.X) * rng:NextNumber(-1.6, 1.6)
					graffiti(props, at, -d, rng:NextInteger(0, 15), sz, rng:NextNumber(-0.08, 0.08))
				end
			end
		end
	end
	-- ligne noire au plafond (suie des lampes des carriers) : chemin le plus court entree -> ossuaire
	local deco = Instance.new("Folder"); deco.Name = "Decor"; deco.Parent = model
	local function nbrs(x, y)
		local c = grid[x .. "," .. y]; local out = {}
		if not c then return out end
		for n, b in pairs(BIT) do
			if bit32.band(c.m, b) ~= 0 then local d = DIRS[n]; local k = (x + d.X) .. "," .. (y + d.Z); if grid[k] then out[#out + 1] = { x + d.X, y + d.Z } end end
		end
		return out
	end
	local function path(a, b)
		local prev = {}; local q = { a }; local seen = { [a[1] .. "," .. a[2]] = true }
		while #q > 0 do
			local c = table.remove(q, 1)
			if c[1] == b[1] and c[2] == b[2] then break end
			for _, n in ipairs(nbrs(c[1], c[2])) do
				local k = n[1] .. "," .. n[2]
				if not seen[k] then seen[k] = true; prev[k] = c; q[#q + 1] = n end
			end
		end
		local out = {}; local c = b
		while c do out[#out + 1] = c; c = prev[c[1] .. "," .. c[2]] end
		return out
	end
	if data.marks.entree then
		local pth = path(data.marks.entree, data.marks.ossuaire)
		for i = 1, #pth - 1 do
			local a, b = cellPos(pth[i][1], pth[i][2]), cellPos(pth[i + 1][1], pth[i + 1][2])
			local n = 10
			for k = 0, n - 1 do
				local p0 = a:Lerp(b, k / n); local p1 = a:Lerp(b, (k + 1) / n)
				local side = Vector3.new((b - a).Unit.Z, 0, -(b - a).Unit.X) * rng:NextNumber(-0.12, 0.12)
				local ln = Instance.new("Part"); ln.Name = "LigneNoire"; ln.Anchored = true; ln.CanCollide = false; ln.CanQuery = false; ln.CastShadow = false
				ln.Material = Enum.Material.SmoothPlastic; ln.Color = Color3.fromRGB(14, 12, 11); ln.Transparency = 0.08
				ln.Size = Vector3.new(rng:NextNumber(0.2, 0.3), 0.02, (p1 - p0).Magnitude + 0.15)
				local mid = (p0 + p1) / 2 + side + Vector3.new(0, 9.04, 0)
				ln.CFrame = CFrame.lookAt(mid, mid + (p1 - p0)); ln.Parent = deco
			end
		end
	end
	-- galeries inondees : eau laiteuse dans une zone
	if data.flood then
		-- une seule nappe (pas de raccords visibles) ; les murs cachent ce qui depasse
		local fl = data.flood
		local a = cellPos(fl[1] - fl[3], fl[2] - fl[3]) - Vector3.new(CELL / 2, 0, CELL / 2)
		local b = cellPos(fl[1] + fl[3], fl[2] + fl[3]) + Vector3.new(CELL / 2, 0, CELL / 2)
		a = Vector3.new(math.max(a.X, origin.X), 0, math.max(a.Z, origin.Z))
		b = Vector3.new(math.min(b.X, origin.X + data.GW * CELL), 0, math.min(b.Z, origin.Z + data.GH * CELL))
		local w = Instance.new("Part"); w.Name = "Water"; w.Anchored = true; w.CanCollide = false; w.CanQuery = false; w.CastShadow = false
		w.Material = Enum.Material.SmoothPlastic; w.Color = Color3.fromRGB(128, 130, 116); w.Transparency = 0.22; w.Reflectance = 0.3
		w.Size = Vector3.new(b.X - a.X, 0.2, b.Z - a.Z); w.CFrame = CFrame.new((a + b) / 2 + Vector3.new(0, fl[4], 0)); w.Parent = deco
		w:SetAttribute("Water", true)
	end
	-- puits : conduit, echelle, lumiere de la rue, declencheur de sortie
	if wellInfo then
		local cf, pos = wellInfo.cf, wellInfo.pos
		local wf = Instance.new("Folder"); wf.Name = "Well"; wf.Parent = model
		place(wf, "P_WellShaft", cf)
		local tr = Instance.new("TrussPart"); tr.Name = "WellLadder"; tr.Anchored = true; tr.Transparency = 1; tr.CastShadow = false
		tr.Size = Vector3.new(2, 38, 2); tr.CFrame = cf * CFrame.new(-2.15, 19.5, 0); tr.Parent = wf
		for i = 0, 11 do
			local a = i / 12 * math.pi * 2
			collider(cols, Vector3.new(1.4, 31, 0.6), cf * CFrame.new(math.cos(a) * 2.7, 25, math.sin(a) * 2.7) * CFrame.Angles(0, -a + math.pi / 2, 0))
		end
		collider(cols, Vector3.new(6, 1, 6), cf * CFrame.new(0, 40.9, 0))
		local top = Instance.new("Part"); top.Name = "WellExit"; top.Anchored = true; top.CanCollide = false; top.CanQuery = false; top.Transparency = 1
		top.Size = Vector3.new(4.4, 3, 4.4); top.CFrame = cf * CFrame.new(0, 38, 0); top:SetAttribute("Ending", "Escape"); top.Parent = wf
		local lp = Instance.new("Part"); lp.Name = "StreetLight"; lp.Anchored = true; lp.CanCollide = false; lp.CanQuery = false; lp.Transparency = 1
		lp.Size = Vector3.one; lp.CFrame = cf * CFrame.new(0, 39.4, 0) * CFrame.Angles(-math.pi / 2, 0, 0); lp.Parent = wf
		local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Angle = 38; sl.Range = 45; sl.Brightness = 2.2; sl.Color = Color3.fromRGB(255, 160, 70); sl.Shadows = true; sl.Parent = lp
		local pl = Instance.new("PointLight"); pl.Range = 9; pl.Brightness = 0.8; pl.Color = Color3.fromRGB(255, 150, 60); pl.Parent = lp
	end
	local mud = Instance.new("Part"); mud.Name = "Mud"; mud.Anchored = true; mud.CanCollide = false; mud.CanQuery = false; mud.CastShadow = false
	mud.Size = Vector3.new(data.GW * CELL, 0.2, data.GH * CELL); mud.Position = origin + Vector3.new(data.GW * CELL / 2, -0.19, data.GH * CELL / 2)
	mud.Material = Enum.Material.Mud; mud.Color = Color3.fromRGB(66, 56, 44); mud.Parent = model
	model.WorldPivot = CFrame.new(origin)
	return model, grid, cellPos
end

-- entree : tunnel de la Petite Ceinture + chatiere qui descend vers la case (cx, cy) par son cote sud
function B.addTunnel(model, cellPos, cx, cy, segs)
	local TUN = game.ServerStorage.Assets.Imports.TUN1
	local f = Instance.new("Folder"); f.Name = "Tunnel"; f.Parent = model
	local cols = model:FindFirstChild("Colliders")
	local c0 = cellPos(cx, cy)
	local zEdge = c0.Z + CELL / 2
	local function put(name, cf)
		local c = TUN[name]:Clone(); c.CFrame = cf * TUN[name].CFrame
		c.Anchored = true; c.CanCollide = false; c.CanTouch = false; c.Parent = f
		return c
	end
	-- chatiere (8 studs) le long de Z
	local chat = Vector3.new(c0.X, 0, zEdge + 4)
	put("T_Chatiere", CFrame.new(chat) * CFrame.Angles(0, math.pi / 2, 0))
	collider(cols, Vector3.new(5, 1, 8), CFrame.new(chat + Vector3.new(0, -0.5, 0)))
	collider(cols, Vector3.new(6, 1, 8), CFrame.new(chat + Vector3.new(0, 8.3, 0)))
	for _, s in ipairs({ -1, 1 }) do collider(cols, Vector3.new(1, 8.5, 8), CFrame.new(chat + Vector3.new(s * 2.9, 4, 0))) end
	-- tunnel le long de X ; le mur nord (avec le trou) affleure la sortie de la chatiere
	local tz = zEdge + 8 + 13
	segs = segs or 5
	for i = -segs, segs do
		local p = Vector3.new(c0.X + i * 8, 0, tz)
		-- rotation 180 : le trou (cote -Z du modele) doit regarder vers la carte (nord = -Z) -> pas de rotation
		put(i == 0 and "T_VaultHole" or "T_Vault", CFrame.new(p))
		put("T_Track", CFrame.new(p))
	end
	local len = (2 * segs + 1) * 8
	collider(cols, Vector3.new(len, 1, 26), CFrame.new(Vector3.new(c0.X, 0.1, tz)))           -- sol (ballast)
	collider(cols, Vector3.new(len, 1, 26), CFrame.new(Vector3.new(c0.X, 20, tz)))            -- voute
	collider(cols, Vector3.new(len, 20, 1), CFrame.new(Vector3.new(c0.X, 10, tz + 13.5)))    -- mur sud
	-- mur nord en deux morceaux + linteau au-dessus du trou
	local half = (len - 4.8) / 2
	collider(cols, Vector3.new(half, 20, 1), CFrame.new(Vector3.new(c0.X - 2.4 - half / 2, 10, tz - 13.5)))
	collider(cols, Vector3.new(half, 20, 1), CFrame.new(Vector3.new(c0.X + 2.4 + half / 2, 10, tz - 13.5)))
	collider(cols, Vector3.new(4.8, 12, 1), CFrame.new(Vector3.new(c0.X, 14, tz - 13.5)))
	-- fond noir derriere le mur autour du trou (cache les jours entre le mur et la chatiere)
	for _, s in ipairs({ -1, 1 }) do
		local b = Instance.new("Part"); b.Name = "HoleBacking"; b.Anchored = true; b.CanCollide = false; b.CanQuery = false; b.CastShadow = false
		b.Material = Enum.Material.Rock; b.Color = Color3.fromRGB(18, 16, 14)
		b.Size = Vector3.new(3.5, 11, 0.3); b.CFrame = CFrame.new(Vector3.new(c0.X + s * 4.4, 4.5, tz - 13.75)); b.Parent = f
	end
	local bt = Instance.new("Part"); bt.Name = "HoleBacking"; bt.Anchored = true; bt.CanCollide = false; bt.CanQuery = false; bt.CastShadow = false
	bt.Material = Enum.Material.Rock; bt.Color = Color3.fromRGB(18, 16, 14)
	bt.Size = Vector3.new(6, 3, 0.3); bt.CFrame = CFrame.new(Vector3.new(c0.X, 9.6, tz - 13.75)); bt.Parent = f
	-- tags sur les murs du tunnel
	local gr = Random.new(11)
	for i = 1, 14 do
		local sx = c0.X + gr:NextNumber(-len / 2 + 4, len / 2 - 4)
		if math.abs(sx - c0.X) > 3.5 then
			local north = gr:NextNumber() < 0.6
			local sz = gr:NextNumber(3.5, 5.5)
			local at = Vector3.new(sx, gr:NextNumber(2.6, 6.4 - sz / 2 + 1), tz + (north and -12.7 or 12.7))
			graffiti(f, at, Vector3.new(0, 0, north and 1 or -1), gr:NextInteger(0, 15), sz, gr:NextNumber(-0.06, 0.06))
		end
	end
	-- extremites : eboulements
	for _, s in ipairs({ -1, 1 }) do
		local ex = c0.X + s * (len / 2)
		collider(cols, Vector3.new(1, 20, 26), CFrame.new(Vector3.new(ex, 10, tz)))
		for k = 1, 7 do
			local r = place(f, "P_Rubble", CFrame.new(Vector3.new(ex - s * (1.5 + (k % 3)), 0, tz - 11 + k * 3.2)) * CFrame.Angles(0, k * 1.7, 0))
			if r then r.Size = r.Size * (2.2 + (k % 2)) ; r.CFrame = r.CFrame + Vector3.new(0, r.Size.Y * 0.25, 0) end
		end
	end
	local spawns = {}
	for i = 1, 10 do
		spawns[i] = Vector3.new(c0.X + ((i - 1) % 5 - 2) * 2.2, 1.6, tz - 6 + math.floor((i - 1) / 5) * 3)
	end
	return spawns
end
return B
