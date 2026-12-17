-- HospitalBuilder : construit la map "Saint Aldric Hospital" (2 etages) a partir du kit 3D (ServerStorage.Assets.Kit)
-- Grille de 16 studs. Lignes (r) du nord (-Z) au sud (+Z), colonnes (c) d'ouest (-X) en est (+X).
local SS = game:GetService("ServerStorage")
local KIT = SS.Assets.Kit
local AI = SS.Assets.Meshes

local B = {}
local CELL, NC, NR = 16, 20, 13
local X0, Z0 = -NC * CELL / 2, -NR * CELL / 2
local BASE = { [0] = 0, [1] = 17 }

-- type de salle : nom affiche
local ROOMS = {
	[0] = {
		{ 0, 0, 1, 2, "morgue", "MORGUE" }, { 2, 0, 3, 2, "lab", "PATHOLOGY" },
		{ 5, 0, 7, 2, "radiology", "RADIOLOGY" }, { 8, 0, 9, 2, "lab", "LABORATORY" },
		{ 11, 0, 12, 2, "pharmacy", "PHARMACY" }, { 13, 0, 14, 2, "storage", "RECORDS" },
		{ 16, 0, 19, 2, "kitchen", "KITCHEN" },
		{ 0, 4, 2, 5, "toilets", "RESTROOMS" }, { 3, 4, 3, 5, "shaft", "" }, { 0, 6, 2, 7, "office", "SECURITY" }, { 3, 6, 3, 7, "stairs", "STAIRS" },
		{ 5, 4, 9, 7, "er", "EMERGENCY" },
		{ 11, 4, 14, 5, "waiting", "TRIAGE" }, { 11, 6, 12, 7, "chapel", "CHAPEL" }, { 13, 6, 14, 7, "toilets", "RESTROOMS" },
		{ 16, 4, 16, 5, "shaft", "" }, { 16, 6, 16, 7, "stairs", "STAIRS" }, { 17, 4, 19, 7, "cafeteria", "CAFETERIA" },
		{ 0, 9, 1, 10, "exam", "OUTPATIENT 1" }, { 2, 9, 3, 10, "exam", "OUTPATIENT 2" }, { 0, 11, 1, 12, "exam", "OUTPATIENT 3" }, { 2, 11, 3, 12, "exam", "OUTPATIENT 4" },
		{ 5, 9, 14, 12, "hall", "MAIN HALL" },
		{ 16, 9, 17, 10, "office", "ADMINISTRATION" }, { 16, 11, 17, 12, "office", "DIRECTOR" }, { 18, 9, 19, 10, "storage", "STORAGE" }, { 18, 11, 19, 12, "pharmacy", "GIFT SHOP" },
	},
	[1] = {
		{ 0, 0, 1, 2, "ward", "WARD A" }, { 2, 0, 3, 2, "ward", "WARD B" },
		{ 5, 0, 7, 2, "surgery", "OPERATING ROOM 1" }, { 8, 0, 9, 2, "storage", "STERILIZATION" },
		{ 11, 0, 12, 2, "surgery", "OPERATING ROOM 2" }, { 13, 0, 14, 2, "ward", "RECOVERY" },
		{ 16, 0, 17, 2, "ward", "WARD C" }, { 18, 0, 19, 2, "ward", "WARD D" },
		{ 0, 4, 2, 5, "toilets", "RESTROOMS" }, { 3, 4, 3, 5, "shaft", "" }, { 0, 6, 2, 7, "isolation", "ISOLATION" }, { 3, 6, 3, 7, "stairs", "STAIRS" },
		{ 5, 4, 9, 7, "icu", "INTENSIVE CARE" },
		{ 11, 4, 12, 5, "nurses", "NURSES STATION" }, { 13, 4, 14, 5, "lounge", "STAFF LOUNGE" }, { 11, 6, 14, 7, "ward", "PEDIATRICS" },
		{ 16, 4, 16, 5, "shaft", "" }, { 16, 6, 16, 7, "stairs", "STAIRS" }, { 17, 4, 19, 5, "ward", "MATERNITY" }, { 17, 6, 19, 7, "ward", "NURSERY" },
		{ 0, 9, 1, 10, "ward", "WARD E" }, { 2, 9, 3, 10, "ward", "WARD F" }, { 0, 11, 1, 12, "ward", "WARD G" }, { 2, 11, 3, 12, "ward", "WARD H" },
		{ 5, 9, 9, 12, "ward", "LONG-TERM CARE" }, { 11, 9, 14, 12, "storage", "ARCHIVES" },
		{ 16, 9, 17, 10, "office", "CHIEF OF STAFF" }, { 16, 11, 17, 12, "office", "PSYCHIATRY" }, { 18, 9, 19, 10, "storage", "STORAGE" }, { 18, 11, 19, 12, "ward", "WARD J" },
	},
}

local rng
local function R(a, b) return a + rng:NextNumber() * (b - a) end
local function pick(t) return t[rng:NextInteger(1, #t)] end

local function cellCenter(c, r, f) return Vector3.new(X0 + c * CELL + CELL / 2, BASE[f], Z0 + r * CELL + CELL / 2) end

local function place(name, cf, parent, from)
	local t = (from or KIT):FindFirstChild(name)
	if not t then return nil end
	local m = t:Clone()
	m:PivotTo(cf)
	m.Parent = parent
	return m
end
-- CFrame dont la face locale -Z regarde la direction d (et +Z l'oppose)
local function facing(pos, d) return CFrame.lookAt(pos, pos + d) end
-- CFrame dont +Z regarde la direction d (dos contre un mur dans la direction d)
local function backTo(pos, d) return CFrame.lookAt(pos, pos - d) end

function B.build(seed)
	rng = Random.new(seed or 2026)
	local model = Instance.new("Model")
	model.Name = "map01_new"
	model.Parent = SS.Maps
	local function folder(n, parent)
		local f = Instance.new("Folder"); f.Name = n; f.Parent = parent or model; return f
	end
	local origin = Instance.new("Part")
	origin.Name = "Origin"; origin.Size = Vector3.new(1, 1, 1); origin.Transparency = 1
	origin.Anchored = true; origin.CanCollide = false; origin.CanQuery = false; origin.CFrame = CFrame.identity
	origin.Parent = model
	model.PrimaryPart = origin
	local fStruct = folder("Structure")
	local fDoors = folder("Doors")
	local fProps = folder("Props")
	local fLights = folder("Lights")
	local fSigns = folder("Signs")
	local stats = { walls = 0, doors = 0, props = 0, lights = 0 }

	for f = 0, 1 do
		local base = BASE[f]
		-- grille des espaces
		local grid, rooms = {}, {}
		for c = 0, NC - 1 do grid[c] = {} for r = 0, NR - 1 do grid[c][r] = "C" end end
		for i, d in ipairs(ROOMS[f]) do
			local room = { id = i, c0 = d[1], r0 = d[2], c1 = d[3], r1 = d[4], kind = d[5], label = d[6], doors = {} }
			rooms[i] = room
			for c = room.c0, room.c1 do for r = room.r0, room.r1 do grid[c][r] = i end end
		end
		local function at(c, r)
			if c < 0 or c >= NC or r < 0 or r >= NR then return nil end
			return grid[c][r]
		end
		-- choix des portes : liste des aretes salle/couloir
		local doorEdges = {}
		local function edgeKey(c, r, dir) return c .. "," .. r .. "," .. dir end
		for _, room in ipairs(rooms) do
			if room.kind ~= "shaft" then
				local cand = {}
				for c = room.c0, room.c1 do
					if at(c, room.r0 - 1) == "C" then cand[#cand + 1] = { c, room.r0, "N" } end
					if at(c, room.r1 + 1) == "C" then cand[#cand + 1] = { c, room.r1, "S" } end
				end
				for r = room.r0, room.r1 do
					if at(room.c0 - 1, r) == "C" then cand[#cand + 1] = { room.c0, r, "W" } end
					if at(room.c1 + 1, r) == "C" then cand[#cand + 1] = { room.c1, r, "E" } end
				end
				local chosen = {}
				if room.kind == "stairs" then
					for _, e in ipairs(cand) do
						if (f == 0 and e[2] == room.r1) or (f == 1 and e[2] == room.r0) then chosen[#chosen + 1] = e; break end
					end
				elseif room.kind == "hall" then
					chosen = cand -- grand hall : ouvertures partout
				else
					local cells = (room.c1 - room.c0 + 1) * (room.r1 - room.r0 + 1)
					local n = (cells >= 8) and 2 or 1
					-- melange deterministe puis on garde des portes eloignees
					for i = #cand, 2, -1 do local j = rng:NextInteger(1, i); cand[i], cand[j] = cand[j], cand[i] end
					for _, e in ipairs(cand) do
						local ok = true
						for _, o in ipairs(chosen) do if math.abs(o[1] - e[1]) + math.abs(o[2] - e[2]) < 2 then ok = false end end
						if ok then chosen[#chosen + 1] = e end
						if #chosen >= n then break end
					end
				end
				for _, e in ipairs(chosen) do
					local big = (room.kind == "hall") or ((room.c1 - room.c0 + 1) * (room.r1 - room.r0 + 1) >= 8)
					doorEdges[edgeKey(e[1], e[2], e[3])] = { room = room, big = big, open = (room.kind == "hall") }
					room.doors[#room.doors + 1] = e
				end
			end
		end

		-- murs : on parcourt chaque arete de la grille une seule fois
		local wallSet = {}  -- pour les poteaux
		local function addWall(c, r, dir)
			-- dir "N" : arete nord de la cellule (c,r) ; "W" : arete ouest
			local a, bOther
			local center, normalOut -- normalOut pointe de a vers bOther
			if dir == "N" then
				a, bOther = at(c, r), at(c, r - 1)
				center = Vector3.new(X0 + c * CELL + CELL / 2, base, Z0 + r * CELL)
				normalOut = Vector3.new(0, 0, -1)
			else
				a, bOther = at(c, r), at(c - 1, r)
				center = Vector3.new(X0 + c * CELL, base, Z0 + r * CELL + CELL / 2)
				normalOut = Vector3.new(-1, 0, 0)
			end
			if a == bOther then return end
			stats.walls += 1
			if dir == "N" then wallSet[c .. "," .. r .. ",H"] = true else wallSet[c .. "," .. r .. ",V"] = true end
			if a == nil or bOther == nil then
				-- mur exterieur : interieur cote local -Z
				local inward = (a == nil) and -normalOut or normalOut
				local insideId = (a == nil) and bOther or a
				local cf = facing(center, inward)
				local isEntrance = (f == 0 and dir == "N" and r == NR and c == 10)
				if isEntrance then
					place("ExtWall_Entrance", cf, fStruct)
					local key = "ENT"
					doorEdges[key] = { entrance = true, cf = cf }
				elseif rng:NextNumber() < 0.72 then
					place("ExtWall_Window", cf, fStruct)
					place("WindowFrame", cf, fStruct)
				else
					place("ExtWall_Solid", cf, fStruct)
				end
				if insideId == "C" then place("WallRail", cf, fStruct) end
				return
			end
			-- mur interieur
			local corridorSide = nil
			if a == "C" then corridorSide = -normalOut elseif bOther == "C" then corridorSide = normalOut end
			-- porte ?
			local door
			if dir == "N" then
				door = doorEdges[edgeKey(c, r, "N")] or doorEdges[edgeKey(c, r - 1, "S")]
			else
				door = doorEdges[edgeKey(c, r, "W")] or doorEdges[edgeKey(c - 1, r, "E")]
			end
			local face = corridorSide or normalOut
			local cf = facing(center, face) -- -Z vers le couloir, +Z vers la salle
			if door then
				local wallName = door.big and "Wall_DoubleDoor_A" or pick({ "Wall_Door_A", "Wall_Door_B" })
				place(wallName, cf, fStruct)
				if not door.open then
					door.cf = cf
					door.f = f
				end
				door.placed = true
			else
				local roomA = (type(a) == "number") and rooms[a] or nil
				local roomB = (type(bOther) == "number") and rooms[bOther] or nil
				place(pick({ "Wall_Solid_A", "Wall_Solid_B", "Wall_Solid_C" }), cf, fStruct)
				if corridorSide then
					local shaftRoom = roomA and roomA.kind == "shaft" and roomA or (roomB and roomB.kind == "shaft" and roomB) or nil
					if shaftRoom then
						-- portes d'ascenseur sur la premiere case de la gaine
						if (dir == "N" and false) or (dir == "W" and r == shaftRoom.r0) then
							place("ElevatorDoors", cf, fStruct)
						end
					else
						place("WallRail", cf, fStruct)
					end
				end
			end
		end
		for c = 0, NC do
			for r = 0, NR do
				if c < NC then addWall(c, r, "N") end
				if r < NR then addWall(c, r, "W") end
			end
			if c % 4 == 0 then task.wait() end
		end

		-- poteaux aux jonctions (pas sur les murs droits continus)
		for c = 0, NC do
			for r = 0, NR do
				local e = wallSet[c .. "," .. r .. ",H"]       -- arete horizontale vers l'est
				local w = wallSet[(c - 1) .. "," .. r .. ",H"] -- vers l'ouest
				local s = wallSet[c .. "," .. r .. ",V"]       -- verticale vers le sud
				local n = wallSet[c .. "," .. (r - 1) .. ",V"] -- vers le nord
				local count = (e and 1 or 0) + (w and 1 or 0) + (s and 1 or 0) + (n and 1 or 0)
				local straight = (count == 2) and ((e and w) or (n and s))
				if count > 0 and not straight then
					place("Pillar", CFrame.new(X0 + c * CELL, base, Z0 + r * CELL), fStruct)
				end
			end
		end
		task.wait()

		-- sols, plafonds, dalles
		for c = 0, NC - 1 do
			for r = 0, NR - 1 do
				local id = grid[c][r]
				local room = (type(id) == "number") and rooms[id] or nil
				local kind = room and room.kind or "corridor"
				local pos = cellCenter(c, r, f)
				local cfc = CFrame.new(pos) * CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 3)), 0)
				local isStairs = kind == "stairs"
				if not (isStairs and f == 1) then
					place(pick({ "Floor_A", "Floor_B" }), CFrame.new(pos) * CFrame.Angles(0, math.rad(90 * rng:NextInteger(0, 3)), 0), fStruct)
				end
				if not (isStairs and f == 0) then
					local ctype
					if kind == "corridor" then
						ctype = ((c + r) % 2 == 0) and "Ceiling_Lit" or ((rng:NextNumber() < 0.25) and "Ceiling_Broken" or "Ceiling_Plain")
					elseif kind == "shaft" then
						ctype = "Ceiling_Plain"
					else
						local x = rng:NextNumber()
						ctype = (x < 0.35) and "Ceiling_Lit" or ((x < 0.55) and "Ceiling_Broken" or "Ceiling_Plain")
					end
					local cm = place(ctype, cfc, fStruct)
					-- eclairage des neons
					if ctype == "Ceiling_Lit" then
						local st = rng:NextNumber()
						local deadChance = (kind == "corridor") and 0.4 or 0.6
						local diff
						for _, p in ipairs(cm:GetDescendants()) do if p:GetAttribute("Diffuser") then diff = p end end
						if st > deadChance and diff then
							local flicker = rng:NextNumber() < 0.35
							diff.Material = Enum.Material.Neon
							diff.Color = Color3.fromRGB(150, 168, 160)
							local lp = Instance.new("Part")
							lp.Name = flicker and "FlickerLight" or "Light"
							lp.Size = Vector3.new(0.2, 0.2, 0.2); lp.Transparency = 1
							lp.Anchored = true; lp.CanCollide = false; lp.CanQuery = false; lp.CanTouch = false
							lp.CFrame = cfc * CFrame.new(0, 14.5, 1)
							local pl = Instance.new("PointLight")
							pl.Color = Color3.fromRGB(200, 232, 220)
							pl.Brightness = flicker and 1.6 or 0.9
							pl.Range = 24
							pl.Shadows = flicker
							pl.Parent = lp
							lp:SetAttribute("Flicker", flicker)
							lp:SetAttribute("BaseBrightness", pl.Brightness)
							lp:SetAttribute("Diffuser", diff:GetFullName())
							local ov = Instance.new("ObjectValue"); ov.Name = "Diffuser"; ov.Value = diff; ov.Parent = lp
							lp.Parent = fLights
							stats.lights += 1
						end
					elseif ctype == "Ceiling_Broken" and kind ~= "shaft" then
						place("Prop_CeilingDebris", CFrame.new(pos + Vector3.new(R(-2, 2), 0.02, R(-2, 2))) * CFrame.Angles(0, R(0, 6.28), 0), fProps)
					end
				end
				if not isStairs then
					place("Slab", CFrame.new(pos), fStruct)
				elseif f == 1 then
					place("Slab", CFrame.new(pos), fStruct)
				end
			end
			if c % 3 == 0 then task.wait() end
		end

		-- escaliers (pose au rez-de-chaussee, centre entre les 2 cases)
		if f == 0 then
			for _, room in ipairs(rooms) do
				if room.kind == "stairs" then
					local p = (cellCenter(room.c0, room.r0, 0) + cellCenter(room.c0, room.r1, 0)) / 2
					place("Stairs", CFrame.new(p), fStruct)
				end
			end
		end

		-- portes reelles (encadrement + battants pivotants)
		local function makeLeaf(name, closedCF, openCF, doorModel)
			local leaf = place(name, closedCF, doorModel)
			leaf.Name = "Leaf"
			leaf:SetAttribute("ClosedRel", closedCF)
			leaf:SetAttribute("OpenRel", openCF)
			local pp = Instance.new("Part")
			pp.Name = "PromptPart"; pp.Size = Vector3.new(0.4, 0.4, 0.4); pp.Transparency = 1
			pp.Anchored = true; pp.CanCollide = false; pp.CanQuery = false; pp.CanTouch = false
			local w = (name == "DoorLeaf_Single") and 3.6 or 2.8
			pp.CFrame = closedCF * CFrame.new(w, 5.2, 0)
			pp.Parent = leaf
			local pr = Instance.new("ProximityPrompt")
			pr.Name = "DoorPrompt"; pr.ActionText = "Use"; pr.ObjectText = "Door"
			pr.KeyboardKeyCode = Enum.KeyCode.E; pr.HoldDuration = 0
			pr.MaxActivationDistance = 8; pr.RequiresLineOfSight = false
			pr.Parent = pp
			for _, p in ipairs(leaf:GetDescendants()) do if p:IsA("BasePart") then p.Anchored = true end end
			return leaf
		end
		for key, d in pairs(doorEdges) do
			if d.cf and (d.f == f or d.entrance) and not d.done then
				d.done = true
				local door = Instance.new("Model")
				door.Name = "Door"
				door:SetAttribute("Door", true)
				local startOpen = rng:NextNumber() < 0.35
				door:SetAttribute("StartOpen", startOpen)
				if d.big or d.entrance then
					place("DoorFrame_Double", d.cf, door)
					local L = d.cf * CFrame.new(-5.6, 0, 0)
					local Rr = d.cf * CFrame.new(5.6, 0, 0) * CFrame.Angles(0, math.pi, 0)
					makeLeaf("DoorLeaf_Double", L, L * CFrame.Angles(0, math.rad(-95), 0), door)
					makeLeaf("DoorLeaf_Double", Rr, Rr * CFrame.Angles(0, math.rad(95), 0), door)
				else
					place("DoorFrame_Single", d.cf, door)
					local L = d.cf * CFrame.new(-3.6, 0, 0)
					makeLeaf("DoorLeaf_Single", L, L * CFrame.Angles(0, math.rad(-95), 0), door)
				end
				door.Parent = fDoors
				stats.doors += 1
			end
		end
		task.wait()

		-- panneaux des salles (au-dessus de la porte, cote couloir)
		for _, room in ipairs(rooms) do
			if room.label ~= "" and room.kind ~= "hall" then
				for _, e in ipairs(room.doors) do
					local c, r, dir = e[1], e[2], e[3]
					local p = cellCenter(c, r, f)
					local out = ({ N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), W = Vector3.new(-1, 0, 0), E = Vector3.new(1, 0, 0) })[dir]
					local pos = p + out * (CELL / 2 + 0.68) + Vector3.new(0, 13.0, 0)
					local s = Instance.new("Part")
					s.Name = "RoomSign"; s.Size = Vector3.new(7.5, 1.3, 0.12); s.Anchored = true; s.CanCollide = false
					s.Material = Enum.Material.Metal; s.Color = Color3.fromRGB(34, 36, 38)
					s.CFrame = CFrame.lookAt(pos, pos + out)
					local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front
					sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; sg.CanvasSize = Vector2.new(600, 104); sg.LightInfluence = 1
					sg.Parent = s
					local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1)
					t.Text = room.label; t.Font = Enum.Font.GothamBold; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(180, 184, 178)
					t.Parent = sg
					local pad = Instance.new("UIPadding"); pad.PaddingTop = UDim.new(0, 18); pad.PaddingBottom = UDim.new(0, 18); pad.Parent = t
					s.Parent = fSigns
				end
			end
		end

		-- mobilier par salle
		local P = require(script.Parent.HospitalFurnish)
		for _, room in ipairs(rooms) do
			local x1, z1 = X0 + room.c0 * CELL + 0.7, Z0 + room.r0 * CELL + 0.7
			local x2, z2 = X0 + (room.c1 + 1) * CELL - 0.7, Z0 + (room.r1 + 1) * CELL - 0.7
			local keep = {}
			for _, e in ipairs(room.doors) do
				local p = cellCenter(e[1], e[2], f)
				local dir = e[3]
				if dir == "N" then keep[#keep + 1] = { p.X - 7, p.X + 7, z1 - 1, z1 + 10 }
				elseif dir == "S" then keep[#keep + 1] = { p.X - 7, p.X + 7, z2 - 10, z2 + 1 }
				elseif dir == "W" then keep[#keep + 1] = { x1 - 1, x1 + 10, p.Z - 7, p.Z + 7 }
				else keep[#keep + 1] = { x2 - 10, x2 + 1, p.Z - 7, p.Z + 7 } end
			end
			local rf = Instance.new("Folder"); rf.Name = room.label ~= "" and room.label or room.kind; rf.Parent = fProps
			stats.props += P.furnish(room, { x1 = x1, x2 = x2, z1 = z1, z2 = z2, y = base, keep = keep, folder = rf, rng = rng, place = place, KIT = KIT, AI = AI, facing = facing, backTo = backTo })
			task.wait()
		end
		-- objets abandonnes dans les couloirs (contre les murs, sans bloquer)
		for c = 0, NC - 1 do
			for r = 0, NR - 1 do
				if grid[c][r] == "C" and rng:NextNumber() < 0.07 then
					local p = cellCenter(c, r, f)
					local horiz = (at(c - 1, r) == "C" or at(c + 1, r) == "C")
					local side = (rng:NextNumber() < 0.5) and -1 or 1
					local off = horiz and Vector3.new(R(-4, 4), 0, side * 5.6) or Vector3.new(side * 5.6, 0, R(-4, 4))
					local wallDir = horiz and Vector3.new(0, 0, side) or Vector3.new(side, 0, 0)
					local what = pick({ "Prop_Gurney", "Wheelchair", "Prop_Gurney", "IVStand" })
					if what == "Prop_Gurney" then
						local along = horiz and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
						place(what, CFrame.lookAt(p + off * 0.75, p + off * 0.75 + along) * CFrame.Angles(0, R(-0.15, 0.15), 0), fProps)
					else
						place(what, backTo(p + off, wallDir) * CFrame.Angles(0, R(-0.6, 0.6), 0), fProps, AI)
					end
				end
			end
		end
		task.wait()
	end

	-- points d'apparition : dans le hall, pres de l'entree, face au nord
	local sp = folder("Spawns")
	for i = 1, 10 do
		local x = 8 - 9 + ((i - 1) % 5) * 4.5
		local z = Z0 + NR * CELL - 12 - math.floor((i - 1) / 5) * 4
		local p = Instance.new("Part")
		p.Name = string.format("Spawn%02d", i); p.Size = Vector3.new(2, 0.2, 2); p.Transparency = 1
		p.Anchored = true; p.CanCollide = false; p.CanQuery = false
		p.CFrame = CFrame.lookAt(Vector3.new(x, 0.1, z), Vector3.new(x, 0.1, z - 10))
		p.Parent = sp
	end
	-- sol exterieur
	local g = Instance.new("Part")
	g.Name = "OutsideGround"; g.Size = Vector3.new(900, 1, 900); g.Anchored = true
	g.Material = Enum.Material.Mud; g.Color = Color3.fromRGB(28, 30, 24)
	g.CFrame = CFrame.new(0, -1.6, 0)
	g.Parent = folder("Outside")
	return model, stats
end

return B
