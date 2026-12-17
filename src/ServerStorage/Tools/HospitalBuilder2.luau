-- HospitalBuilder2 : hopital Saint-Aldric sur 3 niveaux (sous-sol, rez-de-chaussee, etage)
-- Murs / sols / plafonds = parts avec MaterialVariants raccordables ; tous les objets = modeles Blender (ServerStorage.Assets.Kit)
local SS = game:GetService("ServerStorage")
local KIT = SS.Assets.Kit

local B = {}
local CELL, NC, NR, FH, CEIL = 16, 24, 15, 17, 13
local X0, Z0 = -NC * CELL / 2, -NR * CELL / 2
local LEVELS = { -1, 0, 1 }
local TOP = 1
local COLG = { { 0, 4 }, { 6, 11 }, { 13, 17 }, { 19, 23 } }
local ROWG = { { 0, 2 }, { 4, 6 }, { 8, 10 }, { 12, 14 } }
local CORR_ROWS = { [3] = true, [7] = true, [11] = true }
local CORR_COLS = { [5] = true, [12] = true, [18] = true }

local S, L = "stairs", "lift"
local SPEC = {
	[0] = {
		{ { { "radiology", "RADIOLOGY", 3 }, { "office", "X-RAY OFFICE", 2 } }, { { "er", "EMERGENCY", 6 } }, { { "exam", "TRIAGE", 2, split = true }, { "waiting", "ER WAITING", 3 } }, { { "pharmacy", "PHARMACY", 3 }, { "storage", "SUPPLIES", 2 } } },
		{ { { S }, { "toilets", "RESTROOMS", 2 }, { "office", "SECURITY", 2 } }, { { L }, { "exam", "OUTPATIENT", 2, split = true }, { "exam", "OUTPATIENT 3", 3, split = true } }, { { "chapel", "CHAPEL", 3 }, { "office", "SOCIAL SERVICES", 2 } }, { { "office", "RECORDS", 2 }, { "toilets", "RESTROOMS", 2 }, { S } } },
		{ { { "cafeteria", "CAFETERIA", 5 } }, { { "kitchen", "KITCHEN", 4 }, { "storage", "PANTRY", 2 } }, { { S }, { "office", "ADMINISTRATION", 2 }, { "office", "DIRECTOR", 2 } }, { { L }, { "lab", "LABORATORY", 4 } } },
		{ { { "exam", "CLINIC 1", 2 }, { "exam", "CLINIC 2", 3 } }, { { "hall", "MAIN HALL", 6 } }, { { "waiting", "WAITING ROOM", 3 }, { "pharmacy", "GIFT SHOP", 2 } }, { { "office", "ADMISSIONS", 3, split = true }, { "storage", "STORAGE", 2 } } },
	},
	[1] = {
		{ { { "ward", "WARD A", 3 }, { "ward", "WARD B", 2 } }, { { "surgery", "OPERATING ROOM 1", 2 }, { "scrub", "SCRUB ROOM", 2 }, { "surgery", "OPERATING ROOM 2", 2 } }, { { "surgery", "OPERATING ROOM 3", 2 }, { "sterile", "STERILIZATION", 2 }, { "storage", "SURGICAL SUPPLY", 1 } }, { { "ward", "WARD C", 3 }, { "ward", "WARD D", 2 } } },
		{ { { S }, { "isolation", "ISOLATION", 2, split = true }, { "toilets", "RESTROOMS", 2 } }, { { L }, { "icu", "INTENSIVE CARE", 5 } }, { { "recovery", "RECOVERY", 3 }, { "nurses", "NURSES STATION", 2 } }, { { "lounge", "STAFF LOUNGE", 2 }, { "toilets", "RESTROOMS", 2 }, { S } } },
		{ { { "ward", "PEDIATRICS", 5 } }, { { "ward", "MATERNITY", 3 }, { "nursery", "NURSERY", 3 } }, { { S }, { "office", "CHIEF OF STAFF", 2 }, { "office", "PSYCHIATRY", 2 } }, { { L }, { "lab", "PATHOLOGY", 4 } } },
		{ { { "ward", "WARD E", 3 }, { "ward", "WARD F", 2 } }, { { "ward", "LONG-TERM CARE", 6 } }, { { "storage", "ARCHIVES", 3 }, { "office", "ON-CALL ROOM", 2 } }, { { "ward", "WARD G", 3 }, { "storage", "LINEN", 2 } } },
	},
	[-1] = {
		{ { { "morgue", "MORGUE", 3 }, { "autopsy", "AUTOPSY", 2 } }, { { "boiler", "BOILER ROOM", 6 } }, { { "laundry", "LAUNDRY", 5 } }, { { "storage", "MAINTENANCE", 3 }, { "boiler", "GENERATOR", 2 } } },
		{ { { S }, { "storage", "RECORDS ARCHIVE", 4 } }, { { L }, { "storage", "CENTRAL SUPPLY", 5 } }, { { "lounge", "LOCKER ROOM", 3 }, { "toilets", "SHOWERS", 2 } }, { { "storage", "PHARMACY STOCK", 2 }, { "storage", "WASTE", 2 }, { S } } },
		{ { { "morgue", "COLD STORAGE", 5 } }, { { "kitchen", "OLD KITCHEN", 6 } }, { { S }, { "storage", "FURNITURE STORE", 4 } }, { { L }, { "boiler", "PUMP ROOM", 4 } } },
		{ { { "storage", "STORAGE", 5 } }, { { "laundry", "LINEN STORE", 6 } }, { { "storage", "OLD RECORDS", 5 } }, { { "autopsy", "PATHOLOGY LAB", 5 } } },
	},
}

local TILE = { surgery = true, scrub = true, sterile = true, autopsy = true, morgue = true, toilets = true, kitchen = true, isolation = true }
local BLOCK = { boiler = true, laundry = true, stairs = true, lift = true, closet = true }
local OPEN = { hall = true, waiting = true }
local SPLIT = { office = true, exam = true, storage = true, lab = true, pharmacy = true, toilets = true, lounge = true, nurses = true, sterile = true, scrub = true, autopsy = true, isolation = true, recovery = true, nursery = true }
local PAINTS = { "COC_PaintCream", "COC_PaintCream2", "COC_PaintGrey", "COC_PaintCream" }

local rng
local function R(a, b) return a + rng:NextNumber() * (b - a) end
local function pick(t) return t[rng:NextInteger(1, #t)] end
local function base(lv) return lv * FH end

local function newPart(folder, size, cf, mv, mat, color, collide)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.Material = Enum.Material[mat or "SmoothPlastic"]
	if mv and mv ~= "" then p.MaterialVariant = mv end
	p.Color = color or Color3.new(1, 1, 1)
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if collide == false then p.CanCollide = false end
	p.Parent = folder
	return p
end

local function place(name, cf, parent)
	local t = KIT:FindFirstChild(name)
	if not t then return nil end
	local m = t:Clone()
	m:PivotTo(cf)
	m.Parent = parent
	return m
end
B.place = place
local function facing(pos, d) return CFrame.lookAt(pos, pos + d) end
local function backTo(pos, d) return CFrame.lookAt(pos, pos - d) end
B.facing, B.backTo = facing, backTo

function B.build(seed)
	rng = Random.new(seed or 1961)
	local Furnish = require(script.Parent.HospitalFurnish2)
	local model = Instance.new("Model"); model.Name = "map01"
	local function folder(n, parent) local f = Instance.new("Folder"); f.Name = n; f.Parent = parent or model; return f end
	local origin = Instance.new("Part")
	origin.Name = "Origin"; origin.Size = Vector3.new(1, 1, 1); origin.Transparency = 1
	origin.Anchored = true; origin.CanCollide = false; origin.CanQuery = false; origin.CanTouch = false
	origin.Parent = model; model.PrimaryPart = origin
	local fDoors, fLights, fSigns = folder("Doors"), folder("Lights"), folder("Signs")
	local stats = { parts = 0, doors = 0, lights = 0, props = 0, rooms = 0 }

	for _, lv in ipairs(LEVELS) do
		local y0 = base(lv)
		local fl = folder("Level" .. tostring(lv))
		local fW, fF, fC, fP = folder("Walls", fl), folder("Floors", fl), folder("Ceilings", fl), folder("Props", fl)
		-- grille
		local grid, rooms = {}, {}
		for c = 0, NC - 1 do grid[c] = {} for r = 0, NR - 1 do grid[c][r] = (CORR_ROWS[r] or CORR_COLS[c]) and "C" or false end end
		local function addRoom(c0, r0, c1, r1, kind, label, opt)
			local room = { id = #rooms + 1, c0 = c0, r0 = r0, c1 = c1, r1 = r1, kind = kind, label = label or "", doors = {}, opt = opt or {}, blocked = {} }
			room.paint = pick(PAINTS)
			rooms[#rooms + 1] = room
			for c = c0, c1 do for r = r0, r1 do grid[c][r] = room end end
			return room
		end
		for rg, RG in ipairs(ROWG) do
			for cg, CG in ipairs(COLG) do
				local c = CG[1]
				for _, e in ipairs(SPEC[lv][rg][cg]) do
					local w = e[3] or 1
					if e[1] == S or e[1] == L then
						addRoom(c, RG[1], c, RG[1] + 1, e[1], e[1] == S and "STAIRS" or "", { side = "N" })
						addRoom(c, RG[1] + 2, c, RG[1] + 2, "closet", "JANITOR", { side = "S" })
					elseif e.split or (SPLIT[e[1] ] and (rg > 1 or (cg > 1 and c == CG[1]) or (cg < 4 and c + w - 1 == CG[2]))) then
						addRoom(c, RG[1], c + w - 1, RG[1], e[1], e[2] .. " A")
						addRoom(c, RG[1] + 1, c + w - 1, RG[2], e[1], e[2] .. " B")
					else
						addRoom(c, RG[1], c + w - 1, RG[2], e[1], e[2])
					end
					c += w
				end
				assert(c == CG[2] + 1, "largeur incorrecte niveau " .. lv .. " bloc " .. rg .. "," .. cg)
			end
		end
		stats.rooms += #rooms
		local function at(c, r)
			if c < 0 or c >= NC or r < 0 or r >= NR then return nil end
			return grid[c][r]
		end
		-- portes : edges["H"..c..","..r] (entre (c,r-1) et (c,r)) / edges["V"..c..","..r] (entre (c-1,r) et (c,r))
		local edges = {}
		local function edgeOf(c, r, dir)
			if dir == "N" then return "H" .. c .. "," .. r elseif dir == "S" then return "H" .. c .. "," .. (r + 1)
			elseif dir == "W" then return "V" .. c .. "," .. r else return "V" .. (c + 1) .. "," .. r end
		end
		for _, room in ipairs(rooms) do
			local cand = {}
			for c = room.c0, room.c1 do
				if at(c, room.r0 - 1) == "C" then cand[#cand + 1] = { c, room.r0, "N" } end
				if at(c, room.r1 + 1) == "C" then cand[#cand + 1] = { c, room.r1, "S" } end
			end
			for r = room.r0, room.r1 do
				if at(room.c0 - 1, r) == "C" then cand[#cand + 1] = { room.c0, r, "W" } end
				if at(room.c1 + 1, r) == "C" then cand[#cand + 1] = { room.c1, r, "E" } end
			end
			if room.opt.side then
				local f = {}
				for _, e in ipairs(cand) do if e[3] == room.opt.side and ((e[3] == "N" and e[2] == room.r0) or (e[3] == "S" and e[2] == room.r1)) then f[#f + 1] = e end end
				cand = { f[1] }
			end
			local cells = (room.c1 - room.c0 + 1) * (room.r1 - room.r0 + 1)
			if OPEN[room.kind] then
				local n = room.kind == "hall" and #cand or 2
				for i = #cand, 2, -1 do local j = rng:NextInteger(1, i); cand[i], cand[j] = cand[j], cand[i] end
				for i = 1, math.min(n, #cand) do
					local e = cand[i]
					edges[edgeOf(e[1], e[2], e[3])] = { kind = "open", room = room }
				end
			else
				for i = #cand, 2, -1 do local j = rng:NextInteger(1, i); cand[i], cand[j] = cand[j], cand[i] end
				local want = (cells >= 9) and 2 or 1
				local chosen = {}
				for _, e in ipairs(cand) do
					local ok = true
					for _, o in ipairs(chosen) do if math.abs(o[1] - e[1]) + math.abs(o[2] - e[2]) < 3 then ok = false end end
					if ok then chosen[#chosen + 1] = e end
					if #chosen >= want then break end
				end
				for _, e in ipairs(chosen) do
					local big = cells >= 6 and room.kind ~= "office"
					local k = room.kind == L and "lift" or "door"
					edges[edgeOf(e[1], e[2], e[3])] = { kind = k, big = big, room = room, dir = e[3], c = e[1], r = e[2] }
					room.doors[#room.doors + 1] = e
				end
			end
		end
		-- entree principale (rez-de-chaussee, mur sud du hall)
		if lv == 0 then
			for _, room in ipairs(rooms) do
				if room.kind == "hall" then
					local c = room.c0 + 2
					edges[edgeOf(c, room.r1, "S")] = { kind = "entrance", room = room, dir = "S", c = c, r = room.r1 }
					room.doors[#room.doors + 1] = { c, room.r1, "S" }
					room.entranceC = c
				end
			end
		end

		-- apparence d'une face de mur
		local function bands(space, H)
			if space == nil then return { { 0, H, "", "Brick", Color3.fromRGB(96, 66, 54) } }, false end
			if space == "C" then
				if lv < 0 then return { { 0, H, "COC_WallBlock", "Brick" } }, false end
				return { { 0, 4, "COC_PaintGreen", "Plaster" }, { 4, H, "COC_PaintCream", "Plaster" } }, true
			end
			local k = space.kind
			if k == S or k == L or k == "closet" or BLOCK[k] or lv < 0 then
				if TILE[k] and lv < 0 then return { { 0, H, "COC_WallTile", "CeramicTiles" } }, false end
				return { { 0, H, "COC_WallBlock", "Brick" } }, false
			end
			if TILE[k] then return { { 0, H, "COC_WallTile", "CeramicTiles" } }, false end
			return { { 0, H, space.paint, "Plaster" } }, false
		end
		local function spaceKey(space)
			if space == nil then return "X" elseif space == "C" then return "C" end
			local b = bands(space, 1)
			return b[1][3] .. b[1][4]
		end
		-- une demi-epaisseur de mur (orient "H" : ligne z=line, a..b en x ; "V" : ligne x=line, a..b en z)
		local function half(orient, line, a, b, s, ya, yb, mv, mat, color)
			if b - a < 0.02 or yb - ya < 0.02 then return end
			local cy = y0 + (ya + yb) / 2
			if orient == "H" then
				newPart(fW, Vector3.new(b - a, yb - ya, 0.5), CFrame.new((a + b) / 2, cy, line + s * 0.25), mv, mat, color)
			else
				newPart(fW, Vector3.new(0.5, yb - ya, b - a), CFrame.new(line + s * 0.25, cy, (a + b) / 2), mv, mat, color)
			end
			stats.parts += 1
		end
		local function trim(orient, line, a, b, s, ya, yb, out, mat, color)
			if b - a < 0.02 then return end
			local cy = y0 + (ya + yb) / 2
			local off = line + s * (0.5 + out / 2)
			if orient == "H" then
				newPart(fW, Vector3.new(b - a, yb - ya, out), CFrame.new((a + b) / 2, cy, off), "", mat, color)
			else
				newPart(fW, Vector3.new(out, yb - ya, b - a), CFrame.new(off, cy, (a + b) / 2), "", mat, color)
			end
		end
		-- remplit un rectangle (a..b, ya..yb) d'un cote avec les bandes de la face
		local function face(orient, line, a, b, ya, yb, s, space, H, withTrim)
			local bl, rail = bands(space, H)
			for _, bd in ipairs(bl) do
				local lo, hi = math.max(ya, bd[1]), math.min(yb, bd[2])
				if hi > lo then half(orient, line, a, b, s, lo, hi, bd[3], bd[4], bd[5]) end
			end
			if withTrim and space ~= nil and ya <= 0 then
				trim(orient, line, a, b, s, 0, 0.45, 0.08, "SmoothPlastic", Color3.fromRGB(38, 40, 38))
				if rail and yb >= 4.3 then trim(orient, line, a, b, s, 3.85, 4.25, 0.22, "Wood", Color3.fromRGB(86, 64, 46)) end
			end
		end
		local function wallHeight(sa, sb)
			local ext = (sa == nil or sb == nil)
			local st = (type(sa) == "table" and sa.kind == S) or (type(sb) == "table" and sb.kind == S)
			if ext then return (lv == TOP) and FH + 3 or FH end
			if st and lv < TOP then return FH end
			return CEIL
		end
		-- construit un mur d'un edge (avec ouverture eventuelle)
		local function buildEdge(orient, line, a, b, sa, sb, ext, opening, extendA, extendB)
			local H = wallHeight(sa, sb)
			local aa, bb = a - (extendA and 0.49 or 0), b + (extendB and 0.49 or 0)
			local rects
			if opening then
				local cx, w, oy0, oy1 = (a + b) / 2, opening.w, opening.y0, opening.y1
				rects = { { aa, cx - w, 0, H, true }, { cx + w, bb, 0, H, true }, { cx - w, cx + w, oy1, H, false } }
				if oy0 > 0 then rects[#rects + 1] = { cx - w, cx + w, 0, oy0, true } end
			else
				rects = { { aa, bb, 0, H, true } }
			end
			for _, rc in ipairs(rects) do
				face(orient, line, rc[1], rc[2], rc[3], rc[4], -1, sa, H, rc[5])
				face(orient, line, rc[1], rc[2], rc[3], rc[4], 1, sb, H, rc[5])
			end
		end
		local SINGLE = { w = 3.8, y0 = 0, y1 = 10.9 }
		local DOUBLE = { w = 5.9, y0 = 0, y1 = 11.8 }
		local WINDOW = { w = 3.45, y0 = 4.25, y1 = 10.95 }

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
			return leaf
		end
		local function buildDoor(info, cf, isEntrance)
			local door = Instance.new("Model"); door.Name = "Door"
			door:SetAttribute("Door", true)
			door:SetAttribute("StartOpen", (not isEntrance) and rng:NextNumber() < 0.3)
			if isEntrance then door:SetAttribute("Locked", true) end
			if info.big or isEntrance then
				place("DoorFrame_Double", cf, door)
				local Lc = cf * CFrame.new(-5.6, 0, 0)
				local Rc = cf * CFrame.new(5.6, 0, 0) * CFrame.Angles(0, math.pi, 0)
				makeLeaf("DoorLeaf_Double", Lc, Lc * CFrame.Angles(0, math.rad(-95), 0), door)
				makeLeaf("DoorLeaf_Double", Rc, Rc * CFrame.Angles(0, math.rad(95), 0), door)
			else
				place("DoorFrame_Single", cf, door)
				local Lc = cf * CFrame.new(-3.6, 0, 0)
				makeLeaf("DoorLeaf_Single", Lc, Lc * CFrame.Angles(0, math.rad(-95), 0), door)
			end
			door.Parent = fDoors
			stats.doors += 1
		end
		local function sign(info, center, out)
			local room = info.room
			if not room or room.label == "" then return end
			local along = Vector3.new(out.Z, 0, -out.X)
			local w = info.big and 7.4 or 5.2
			local pos = center + out * 0.53 + along * w + Vector3.new(0, 6.6, 0)
			local p = Instance.new("Part")
			p.Name = "RoomSign"; p.Size = Vector3.new(3.4, 1.0, 0.05); p.Transparency = 1
			p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
			p.CFrame = CFrame.lookAt(pos, pos + out)
			local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front
			sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; sg.CanvasSize = Vector2.new(340, 100); sg.LightInfluence = 1
			sg.Parent = p
			local t = Instance.new("TextLabel"); t.BackgroundTransparency = 1; t.Size = UDim2.fromScale(1, 1)
			t.Text = room.label; t.Font = Enum.Font.GothamBold; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(58, 56, 50)
			t.TextTransparency = 0.12
			t.Parent = sg
			p.Parent = fSigns
		end

		-- parcours des lignes de murs, avec fusion des troncons identiques
		local function processLine(orient, idx, count, getSides, linePos, edgeKey, cellRange)
			local run = nil
			local function flush()
				if run then
					buildEdge(orient, linePos, run.a, run.b, run.sa, run.sb, run.ext, nil, true, true)
					run = nil
				end
			end
			for k = 0, count - 1 do
				local sa, sb = getSides(k)
				local same = (sa == sb) or (sa ~= nil and sb ~= nil and type(sa) == "table" and sa == sb)
				local info = edges[edgeKey(k)]
				local a, b = cellRange(k)
				if same or (info and info.kind == "open") then
					flush()
				else
					local ext = (sa == nil or sb == nil)
					local opening, special = nil, false
					if info and info.kind == "door" then opening = info.big and DOUBLE or SINGLE; special = true
					elseif info and info.kind == "entrance" then opening = DOUBLE; special = true
					elseif ext and lv >= 0 then
						local inside = sa or sb
						local isStair = type(inside) == "table" and (inside.kind == S or inside.kind == L or inside.kind == "closet")
						if not isStair and rng:NextNumber() < 0.85 then opening = WINDOW; special = true end
					end
					if special then
						flush()
						buildEdge(orient, linePos, a, b, sa, sb, ext, opening, true, true)
						local center = (orient == "H") and Vector3.new((a + b) / 2, y0, linePos) or Vector3.new(linePos, y0, (a + b) / 2)
						local nrm = (orient == "H") and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0) -- de sa vers sb
						if opening == WINDOW then
							local inward = (sa == nil) and nrm or -nrm
							place("WindowFrame", facing(center, inward), fW)
							if rng:NextNumber() > 0.18 then
								local g = newPart(fW, (orient == "H") and Vector3.new(6.9, 6.7, 0.08) or Vector3.new(0.08, 6.7, 6.9), CFrame.new(center + Vector3.new(0, 7.6, 0)), "", "Glass", Color3.fromRGB(70, 82, 80))
								g.Transparency = 0.55; g.Reflectance = 0.08
							end
							local inside = sa or sb
							if type(inside) == "table" and not (inside.kind == S) then
								local rp = center + inward * 0.95
								place("Prop_Radiator", backTo(rp, -inward), fP)
								inside.blocked[#inside.blocked + 1] = { rp.X - 2.6, rp.X + 2.6, rp.Z - 2.6, rp.Z + 2.6 }
							end
						else
							-- cote couloir (ou exterieur pour l'entree)
							local corridorDir
							if info.kind == "entrance" then corridorDir = (sb == nil) and nrm or -nrm
							elseif sa == "C" then corridorDir = -nrm elseif sb == "C" then corridorDir = nrm else corridorDir = nrm end
							local cf = facing(center, corridorDir)
							if info.kind == "lift" then
								-- (pas d'ouverture pour l'ascenseur)
							else
								buildDoor(info, cf, info.kind == "entrance")
								-- (panneaux de nom retires)
							end
						end
					elseif info and info.kind == "lift" then
						flush()
						buildEdge(orient, linePos, a, b, sa, sb, false, nil, true, true)
						local center = (orient == "H") and Vector3.new((a + b) / 2, y0, linePos) or Vector3.new(linePos, y0, (a + b) / 2)
						local nrm = (orient == "H") and Vector3.new(0, 0, 1) or Vector3.new(1, 0, 0)
						local corridorDir = (sa == "C") and -nrm or nrm
						place("ElevatorDoors", facing(center, corridorDir), fW)
					else
						local key = spaceKey(sa) .. "|" .. spaceKey(sb) .. "|" .. wallHeight(sa, sb)
						if run and run.key == key and math.abs(run.b - a) < 0.01 then
							run.b = b
						else
							flush()
							run = { a = a, b = b, sa = sa, sb = sb, key = key, ext = ext }
						end
					end
				end
			end
			flush()
		end
		for r = 0, NR do
			processLine("H", r, NC, function(c) return at(c, r - 1), at(c, r) end, Z0 + r * CELL,
				function(c) return "H" .. c .. "," .. r end, function(c) return X0 + c * CELL, X0 + (c + 1) * CELL end)
			task.wait()
		end
		for c = 0, NC do
			processLine("V", c, NR, function(r) return at(c - 1, r), at(c, r) end, X0 + c * CELL,
				function(r) return "V" .. c .. "," .. r end, function(r) return Z0 + r * CELL, Z0 + (r + 1) * CELL end)
			task.wait()
		end

		-- sols et plafonds
		local function floorMat(space)
			if lv < 0 then
				if type(space) == "table" and TILE[space.kind] then return "COC_FloorTile", "CeramicTiles" end
				return "COC_FloorConcrete", "Concrete"
			end
			if space == "C" then return "COC_FloorVinyl", "SmoothPlastic" end
			if OPEN[space.kind] then return "COC_FloorVinyl", "SmoothPlastic" end
			if TILE[space.kind] then return "COC_FloorTile", "CeramicTiles" end
			if space.kind == S or space.kind == "closet" or space.kind == L then return "COC_FloorConcrete", "Concrete" end
			return "COC_FloorVinyl2", "SmoothPlastic"
		end
		local function slabRect(xa, xb, za, zb, space)
			local mv, mat = floorMat(space)
			newPart(fF, Vector3.new(xb - xa, 1, zb - za), CFrame.new((xa + xb) / 2, y0 - 0.5, (za + zb) / 2), mv, mat)
		end
		local function ceilRect(xa, xb, za, zb)
			if lv < 0 then
				newPart(fC, Vector3.new(xb - xa, 0.4, zb - za), CFrame.new((xa + xb) / 2, y0 + CEIL + 0.2, (za + zb) / 2), "COC_FloorConcrete", "Concrete", Color3.fromRGB(200, 200, 200))
			else
				newPart(fC, Vector3.new(xb - xa, 0.4, zb - za), CFrame.new((xa + xb) / 2, y0 + CEIL + 0.2, (za + zb) / 2), "COC_Ceiling", "Fabric")
			end
		end
		for _, room in ipairs(rooms) do
			local xa, xb = X0 + room.c0 * CELL, X0 + (room.c1 + 1) * CELL
			local za, zb = Z0 + room.r0 * CELL, Z0 + (room.r1 + 1) * CELL
			room.x1, room.x2, room.z1, room.z2 = xa + 0.5, xb - 0.5, za + 0.5, zb - 0.5
			if room.kind == S then
				if lv == LEVELS[1] then slabRect(xa, xb, za, zb, room) else slabRect(xa, xb, za, za + 6, room) end
				if lv == TOP then ceilRect(xa, xb, za, zb) end
				if lv < TOP then
					place("Prop_StairU", CFrame.new((xa + xb) / 2, y0, (za + zb) / 2) * CFrame.Angles(0, math.pi, 0), fP)
				end
			else
				slabRect(xa, xb, za, zb, room)
				ceilRect(xa, xb, za, zb)
			end
		end
		-- couloirs : rectangles fusionnes
		local used = {}
		for r = 0, NR - 1 do
			for c = 0, NC - 1 do
				if grid[c][r] == "C" and not used[c .. "," .. r] then
					local c1 = c
					while c1 + 1 < NC and grid[c1 + 1][r] == "C" and not used[(c1 + 1) .. "," .. r] do c1 += 1 end
					local r1 = r
					while r1 + 1 < NR do
						local ok = true
						for cc = c, c1 do if grid[cc][r1 + 1] ~= "C" or used[cc .. "," .. (r1 + 1)] then ok = false break end end
						if not ok then break end
						r1 += 1
					end
					for cc = c, c1 do for rr = r, r1 do used[cc .. "," .. rr] = true end end
					local xa, xb, za, zb = X0 + c * CELL, X0 + (c1 + 1) * CELL, Z0 + r * CELL, Z0 + (r1 + 1) * CELL
					slabRect(xa, xb, za, zb, "C")
					ceilRect(xa, xb, za, zb)
				end
			end
		end
		task.wait()

		-- eclairage : plafonnier par case
		for c = 0, NC - 1 do
			for r = 0, NR - 1 do
				local sp = grid[c][r]
				local isC = sp == "C"
				if sp and (isC or (sp.kind ~= S and sp.kind ~= L)) then
					local pos = Vector3.new(X0 + c * CELL + CELL / 2, y0 + CEIL, Z0 + r * CELL + CELL / 2)
					local horiz = isC and CORR_ROWS[r] and not CORR_COLS[c]
					local cf = CFrame.new(pos) * CFrame.Angles(0, horiz and math.pi / 2 or 0, 0)
					local skip = (not isC) and sp.kind == "surgery" and c == math.floor((sp.c0 + sp.c1) / 2) and r == math.floor((sp.r0 + sp.r1) / 2)
					if not skip then
						local fx = place("Prop_CeilingLight", cf, fP)
						local pOn = (lv < 0) and 0.28 or (isC and 0.55 or 0.4)
						if fx and rng:NextNumber() < pOn then
							local diff
							for _, d in ipairs(fx:GetDescendants()) do if d:GetAttribute("Diffuser") then diff = d end end
							if diff then
								local flicker = rng:NextNumber() < 0.3
								diff.Material = Enum.Material.Neon
								diff.Color = (lv < 0) and Color3.fromRGB(170, 160, 128) or Color3.fromRGB(150, 168, 160)
								local lp = Instance.new("Part")
								lp.Name = flicker and "FlickerLight" or "Light"
								lp.Size = Vector3.new(0.2, 0.2, 0.2); lp.Transparency = 1
								lp.Anchored = true; lp.CanCollide = false; lp.CanQuery = false; lp.CanTouch = false
								lp.CFrame = CFrame.new(pos - Vector3.new(0, 0.6, 0))
								local pl = Instance.new("PointLight")
								pl.Color = (lv < 0) and Color3.fromRGB(235, 214, 170) or Color3.fromRGB(205, 232, 220)
								pl.Brightness = flicker and 1.5 or 0.95
								pl.Range = 24
								pl.Shadows = true
								pl.Parent = lp
								lp:SetAttribute("Flicker", flicker)
								lp:SetAttribute("BaseBrightness", pl.Brightness)
								local ov = Instance.new("ObjectValue"); ov.Name = "Diffuser"; ov.Value = diff; ov.Parent = lp
								-- halo visible autour du neon (cache par les murs, suit le gresillement)
								local bb = Instance.new("BillboardGui"); bb.Name = "Halo"
								bb.Size = UDim2.new(9, 0, 6, 0); bb.LightInfluence = 0; bb.Brightness = (lv < 0) and 1.2 or 1.6
								bb.AlwaysOnTop = false; bb.MaxDistance = 140; bb.StudsOffsetWorldSpace = Vector3.new(0, 0.5, 0)
								local gi = Instance.new("ImageLabel"); gi.BackgroundTransparency = 1; gi.Size = UDim2.fromScale(1, 1)
								gi.Image = "rbxassetid://83700123583844"; gi.ImageTransparency = 0.45
								gi.ImageColor3 = (lv < 0) and Color3.fromRGB(240, 220, 170) or Color3.fromRGB(215, 238, 228)
								gi.Parent = bb; bb.Parent = lp
								lp.Parent = fLights
								stats.lights += 1
							end
						end
					end
				end
			end
		end
		task.wait()

		-- mobilier
		for _, room in ipairs(rooms) do
			local keep = {}
			for _, e in ipairs(room.doors) do
				local cx = X0 + e[1] * CELL + CELL / 2
				local cz = Z0 + e[2] * CELL + CELL / 2
				local dir = e[3]
				if dir == "N" then keep[#keep + 1] = { cx - 7.5, cx + 7.5, room.z1 - 1, room.z1 + 9 }
				elseif dir == "S" then keep[#keep + 1] = { cx - 7.5, cx + 7.5, room.z2 - 9, room.z2 + 1 }
				elseif dir == "W" then keep[#keep + 1] = { room.x1 - 1, room.x1 + 9, cz - 7.5, cz + 7.5 }
				else keep[#keep + 1] = { room.x2 - 9, room.x2 + 1, cz - 7.5, cz + 7.5 } end
			end
			for _, b in ipairs(room.blocked) do keep[#keep + 1] = b end
			local rf = Instance.new("Folder"); rf.Name = (room.label ~= "" and room.label or room.kind); rf.Parent = fP
			stats.props += Furnish.furnish(room, {
				x1 = room.x1, x2 = room.x2, z1 = room.z1, z2 = room.z2, y = y0, lv = lv, keep = keep, folder = rf, rng = rng,
				place = place, KIT = KIT, facing = facing, backTo = backTo, lights = fLights,
			})
			task.wait()
		end
		-- objets abandonnes dans les couloirs (contre un mur sans porte)
		for c = 0, NC - 1 do
			for r = 0, NR - 1 do
				if grid[c][r] == "C" and rng:NextNumber() < 0.2 then
					local cx, cz = X0 + c * CELL + CELL / 2, Z0 + r * CELL + CELL / 2
					local horiz = CORR_ROWS[r] and not CORR_COLS[c]
					local vert = CORR_COLS[c] and not CORR_ROWS[r]
					if horiz or vert then
						local side = (rng:NextNumber() < 0.5) and -1 or 1
						local key = horiz and ("H" .. c .. "," .. (side < 0 and r or r + 1)) or ("V" .. (side < 0 and c or c + 1) .. "," .. r)
						if not edges[key] then
							local wd = horiz and Vector3.new(0, 0, side) or Vector3.new(side, 0, 0)
							local along = horiz and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
							local what = pick({ "Prop_Gurney", "Prop_Wheelchair", "Prop_IVStand", "Prop_LaundryCart", "Prop_Gurney", "Prop_MonitorStand", "Prop_Boxes", "Prop_TrashBags", "Prop_Bin", "Prop_StackedChairs", "Prop_OxygenTanks", (lv < 0) and "Prop_BodyGurney" or "Prop_Bin", "Prop_BoxStack" })
							if not KIT:FindFirstChild(what) then what = "Prop_Gurney" end
							local pos = Vector3.new(cx, y0, cz) + wd * ((what == "Prop_Gurney") and 5.6 or 5.8) + along * R(-3, 3)
							local cf
							if what == "Prop_Gurney" then cf = CFrame.lookAt(pos, pos + along) * CFrame.Angles(0, R(-0.12, 0.12), 0)
							else cf = backTo(pos, wd) * CFrame.Angles(0, R(-0.5, 0.5), 0) end
							place(what, cf, fP)
						end
					end
				end
				if grid[c][r] and rng:NextNumber() < 0.1 then
					local sp = grid[c][r]
					if sp == "C" or (sp.kind ~= S and sp.kind ~= L) then
						place((rng:NextNumber() < 0.5 and KIT:FindFirstChild("Prop_Papers")) and "Prop_Papers" or ((KIT:FindFirstChild("Prop_Rubble") and rng:NextNumber() < 0.5) and "Prop_Rubble" or "Prop_CeilingDebris"), CFrame.new(X0 + c * CELL + CELL / 2 + R(-3, 3), y0 + 0.02, Z0 + r * CELL + CELL / 2 + R(-3, 3)) * CFrame.Angles(0, R(0, 6.28), 0), fP)
					end
				end
			end
		end
		-- ===== salete : decalques sur murs, sols et plafonds =====
		local okD, DEC = pcall(function() return require(script.Parent.DecalIds) end)
		if okD and DEC then
			local fD = folder("Decals", fl)
			local function decal(pos, normal, w, h, name, transp, up)
				local id = DEC[name]
				if not id then return end
				local p = Instance.new("Part")
				p.Name = "Grime"; p.Size = Vector3.new(w, h, 0.05); p.Transparency = 1
				p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false; p.CastShadow = false
				p.CFrame = CFrame.lookAt(pos, pos + normal, up or Vector3.yAxis)
				local d = Instance.new("Decal"); d.Face = Enum.NormalId.Front; d.Texture = "rbxassetid://" .. id
				d.Transparency = transp or 0; d.Parent = p
				p.Parent = fD
			end
			local function nearDoor(room, x, z)
				for _, e in ipairs(room.doors) do
					local cx, cz = X0 + e[1] * CELL + CELL / 2, Z0 + e[2] * CELL + CELL / 2
					if e[3] == "N" or e[3] == "S" then if math.abs(x - cx) < 8.5 then return true end
					else if math.abs(z - cz) < 8.5 then return true end end
				end
				return false
			end
			local WALLSET = {
				basement = { "D_Mold", "D_Mold2", "D_Soot", "D_Dirt", "D_Crack" },
				gore = { "D_Blood", "D_BloodTrail", "D_Mold", "D_Crack", "D_Dirt" },
				normal = { "D_Mold", "D_Peel", "D_Dirt", "D_Crack", "D_Mold2", "D_Blood" },
			}
			local GORE = { surgery = true, morgue = true, autopsy = true, er = true, icu = true, isolation = true }
			for _, room in ipairs(rooms) do
				if room.kind ~= S and room.kind ~= L then
					local set = (lv < 0) and WALLSET.basement or (GORE[room.kind] and WALLSET.gore or WALLSET.normal)
					local area = (room.x2 - room.x1) * (room.z2 - room.z1)
					local n = math.clamp(math.floor(area / 260), 2, 9)
					for _ = 1, n do
						-- mur interieur uniquement (pas exterieur : fenetres)
						local sides = {}
						if at(room.c0, room.r0 - 1) ~= nil then sides[#sides + 1] = "N" end
						if at(room.c0, room.r1 + 1) ~= nil then sides[#sides + 1] = "S" end
						if at(room.c0 - 1, room.r0) ~= nil then sides[#sides + 1] = "W" end
						if at(room.c1 + 1, room.r0) ~= nil then sides[#sides + 1] = "E" end
						if #sides > 0 then
							local sd = sides[rng:NextInteger(1, #sides)]
							local name = set[rng:NextInteger(1, #set)]
							local w, h, yc
							if name == "D_Streak" or name == "D_Streak2" then w, h = R(3, 6), R(5, 9); yc = CEIL - h / 2 - R(0, 1)
							elseif name == "D_Mold" or name == "D_Mold2" then w, h = R(4, 9), R(3, 6); yc = (rng:NextNumber() < 0.5) and (h / 2 + R(0, 0.5)) or (CEIL - h / 2)
							elseif name == "D_Blood" then w, h = R(3, 6), R(1.8, 3.6); yc = R(1.5, 5)
							elseif name == "D_BloodTrail" then w, h = R(1.5, 2.5), R(4, 7); yc = R(2.5, 5)
							elseif name == "D_Soot" then w, h = R(4, 8), R(4, 8); yc = CEIL - h / 2
							else w, h = R(3, 7), R(3, 6); yc = R(h / 2, CEIL - h / 2) end
							local pos, nrm
							if sd == "N" or sd == "S" then
								local x = R(room.x1 + w / 2 + 0.5, room.x2 - w / 2 - 0.5)
								local z = (sd == "N") and room.z1 + 0.03 or room.z2 - 0.03
								if not nearDoor(room, x, z) then pos = Vector3.new(x, y0 + yc, z); nrm = Vector3.new(0, 0, sd == "N" and 1 or -1) end
							else
								local z = R(room.z1 + w / 2 + 0.5, room.z2 - w / 2 - 0.5)
								local x = (sd == "W") and room.x1 + 0.03 or room.x2 - 0.03
								if not nearDoor(room, x, z) then pos = Vector3.new(x, y0 + yc, z); nrm = Vector3.new(sd == "W" and 1 or -1, 0, 0) end
							end
							if pos and (room.x2 - room.x1 > w + 1) and (room.z2 - room.z1 > w + 1) then decal(pos, nrm, w, h, name, R(0, 0.25)) end
						end
					end
					-- plafond : aureoles d'eau
					local nc = math.clamp(math.floor(area / 400), 1, 5)
					for _ = 1, nc do
						if rng:NextNumber() < 0.7 then
							local sz = R(3, 8)
							decal(Vector3.new(R(room.x1 + 3, room.x2 - 3), y0 + CEIL - 0.03, R(room.z1 + 3, room.z2 - 3)), Vector3.new(0, -1, 0), sz, sz, "D_CeilStain", R(0, 0.3), Vector3.new(math.cos(R(0, 6)), 0, math.sin(R(0, 6))))
						end
					end
					-- sol : salete, sang traine
					local nf = math.clamp(math.floor(area / 350), 1, 5)
					for _ = 1, nf do
						local name = (GORE[room.kind] and rng:NextNumber() < 0.6) and pick({ "D_Blood", "D_BloodTrail" }) or "D_Dirt"
						local w, h = (name == "D_BloodTrail") and R(2, 3) or R(4, 8), (name == "D_BloodTrail") and R(6, 12) or R(4, 8)
						local rad = math.sqrt(w * w + h * h) / 2 + 0.5
						if room.x2 - room.x1 > 2 * rad and room.z2 - room.z1 > 2 * rad then decal(Vector3.new(R(room.x1 + rad, room.x2 - rad), y0 + 0.03, R(room.z1 + rad, room.z2 - rad)), Vector3.new(0, 1, 0), w, h, name, R(0.05, 0.35), Vector3.new(math.cos(R(0, 6)), 0, math.sin(R(0, 6)))) end
					end
				end
			end
			-- couloirs : coulures et moisissures sur les murs sans porte, salete au sol
			for c = 0, NC - 1 do
				for r = 0, NR - 1 do
					if grid[c][r] == "C" then
						local cx, cz = X0 + c * CELL + CELL / 2, Z0 + r * CELL + CELL / 2
						for _, side in ipairs({ { "H", c, r, 0, -1 }, { "H", c, r + 1, 0, 1 }, { "V", c, r, -1, 0 }, { "V", c + 1, r, 1, 0 } }) do
							local key = side[1] .. side[2] .. "," .. side[3]
							local nb = at(c + side[4], r + side[5])
							if nb ~= "C" and nb ~= nil and not edges[key] and rng:NextNumber() < 0.3 then
								local set = (lv < 0) and WALLSET.basement or WALLSET.normal
								local name = set[rng:NextInteger(1, #set)]
								local w, h = R(3, 6), R(3, 8)
								local yc = (name == "D_Streak" or name == "D_Streak2") and (CEIL - h / 2) or R(h / 2, CEIL - h / 2)
								local off = R(-8 + w / 2 + 0.5, 8 - w / 2 - 0.5)
								local pos = Vector3.new(cx + side[4] * 7.47 + (side[4] == 0 and off or 0), y0 + yc, cz + side[5] * 7.47 + (side[5] == 0 and off or 0))
								decal(pos, Vector3.new(-side[4], 0, -side[5]), w, h, name, R(0, 0.3))
							end
						end
						if rng:NextNumber() < 0.25 then
							local name = (lv < 0 and rng:NextNumber() < 0.4) and "D_BloodTrail" or "D_Dirt"
							decal(Vector3.new(cx + R(-2, 2), y0 + 0.03, cz + R(-2, 2)), Vector3.new(0, 1, 0), R(3, 6), R(3, 6), name, R(0.1, 0.4), Vector3.new(math.cos(R(0, 6)), 0, math.sin(R(0, 6))))
						end
						if rng:NextNumber() < 0.2 then
							local sz = R(3, 7)
							decal(Vector3.new(cx + R(-4, 4), y0 + CEIL - 0.03, cz + R(-4, 4)), Vector3.new(0, -1, 0), sz, sz, "D_CeilStain", R(0, 0.3), Vector3.new(1, 0, 0))
						end
					end
				end
			end
		end
		-- flaques (sols mouilles, beaucoup plus au sous-sol)
		for c = 0, NC - 1 do
			for r = 0, NR - 1 do
				local sp = grid[c][r]
				if sp and (sp == "C" or (sp.kind ~= S and sp.kind ~= L)) then
					local pr = (lv < 0) and 0.22 or ((sp == "C") and 0.1 or 0.05)
					if rng:NextNumber() < pr then
						local nm = "Prop_Puddle" .. rng:NextInteger(1, 3)
						if KIT:FindFirstChild(nm) then
							place(nm, CFrame.new(X0 + c * CELL + CELL / 2 + R(-4, 4), y0 + 0.005, Z0 + r * CELL + CELL / 2 + R(-4, 4)) * CFrame.Angles(0, R(0, 6.28), 0), fP)
						end
					end
				end
			end
		end
		-- spawns (rez-de-chaussee, hall)
		if lv == 0 then
			local sp = folder("Spawns")
			for _, room in ipairs(rooms) do
				if room.kind == "hall" then
					local ex = X0 + room.entranceC * CELL + CELL / 2
					for i = 1, 10 do
						local x = ex - 9 + ((i - 1) % 5) * 4.5
						local z = room.z2 - 12 - math.floor((i - 1) / 5) * 4.5
						local p = Instance.new("Part")
						p.Name = string.format("Spawn%02d", i); p.Size = Vector3.new(2, 0.2, 2); p.Transparency = 1
						p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
						p.CFrame = CFrame.lookAt(Vector3.new(x, 0.1, z), Vector3.new(x, 0.1, z - 10))
						p.Parent = sp
					end
				end
			end
		end
		task.wait()
	end

	-- toit et sol exterieur
	local fo = folder("Outside")
	local W, D = NC * CELL, NR * CELL
	newPart(fo, Vector3.new(W + 1, 1, D + 1), CFrame.new(0, base(TOP) + FH - 0.5, 0), "COC_FloorConcrete", "Concrete")
	for _, g in ipairs({ { 0, -(D / 2 + 300) }, { 0, D / 2 + 300 } }) do
		newPart(fo, Vector3.new(W + 1200, 2, 600), CFrame.new(g[1], -1.05, g[2]), "", "Mud", Color3.fromRGB(30, 31, 26))
	end
	for _, g in ipairs({ { -(W / 2 + 300), 0 }, { W / 2 + 300, 0 } }) do
		newPart(fo, Vector3.new(600, 2, D), CFrame.new(g[1], -1.05, g[2]), "", "Mud", Color3.fromRGB(30, 31, 26))
	end
	-- parvis devant l'entree
	newPart(fo, Vector3.new(60, 0.2, 30), CFrame.new(0, -0.02, D / 2 + 15.5), "COC_FloorConcrete", "Concrete")
	model:SetAttribute("Layout", string.format("%dx%d studs, %d niveaux, %d salles, %d portes", W, D, #LEVELS, stats.rooms, stats.doors))
	return model, stats
end

return B
