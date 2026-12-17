-- HospitalFurnish : amenagement logique de chaque salle (aligne sur les murs, allees degagees, portes libres)
local F = {}
local sizeCache = {}

local function tplSize(ctx, name)
	if sizeCache[name] then return sizeCache[name] end
	local t = ctx.KIT:FindFirstChild(name) or ctx.AI:FindFirstChild(name)
	if not t then return nil end
	local cf, s = t:GetBoundingBox()
	sizeCache[name] = s
	return s
end

function F.furnish(room, ctx)
	local rng = ctx.rng
	local count = 0
	local placed = {}
	local function overlap(a, b) return a[1] < b[2] and a[2] > b[1] and a[3] < b[4] and a[4] > b[3] end
	local function boxFor(name, cf, pad)
		local s = tplSize(ctx, name) or Vector3.new(2, 2, 2)
		local alongX = math.abs(cf.XVector.X) > 0.7
		local w, d = (alongX and s.X or s.Z), (alongX and s.Z or s.X)
		local p = cf.Position
		pad = pad or 0.4
		return { p.X - w / 2 - pad, p.X + w / 2 + pad, p.Z - d / 2 - pad, p.Z + d / 2 + pad }
	end
	local function fits(box)
		if box[1] < ctx.x1 - 0.7 or box[2] > ctx.x2 + 0.7 or box[3] < ctx.z1 - 0.7 or box[4] > ctx.z2 + 0.7 then return false end
		for _, k in ipairs(ctx.keep) do if overlap(box, k) then return false end end
		for _, p in ipairs(placed) do if overlap(box, p) then return false end end
		return true
	end
	local function put(name, cf, force, pad)
		local box = boxFor(name, cf, pad)
		if not force and not fits(box) then return nil end
		local from = ctx.KIT:FindFirstChild(name) and ctx.KIT or ctx.AI
		local m = ctx.place(name, cf, ctx.folder, from)
		if m then
			placed[#placed + 1] = box
			count += 1
		end
		return m
	end
	local y = ctx.y
	local W = { N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), W = Vector3.new(-1, 0, 0), E = Vector3.new(1, 0, 0) }
	-- positions le long d'un mur : renvoie liste {pos, wallDir, alongDir}
	local function along(side, depth, spacing, margin)
		local list = {}
		margin = margin or 1.5
		if side == "N" or side == "S" then
			local z = (side == "N") and (ctx.z1 + depth / 2) or (ctx.z2 - depth / 2)
			local x = ctx.x1 + margin + spacing / 2
			while x <= ctx.x2 - margin - spacing / 2 + 0.01 do
				list[#list + 1] = { Vector3.new(x, y, z), W[side], Vector3.new(1, 0, 0) }
				x += spacing
			end
		else
			local x = (side == "W") and (ctx.x1 + depth / 2) or (ctx.x2 - depth / 2)
			local z = ctx.z1 + margin + spacing / 2
			while z <= ctx.z2 - margin - spacing / 2 + 0.01 do
				list[#list + 1] = { Vector3.new(x, y, z), W[side], Vector3.new(0, 0, 1) }
				z += spacing
			end
		end
		return list
	end
	local function backTo(pos, d) return CFrame.lookAt(pos, pos - d) end
	local function facing(pos, d) return CFrame.lookAt(pos, pos + d) end
	local wNS = ctx.x2 - ctx.x1
	local wWE = ctx.z2 - ctx.z1
	local longSides = (wNS >= wWE) and { "N", "S" } or { "W", "E" }
	local shortSides = (wNS >= wWE) and { "W", "E" } or { "N", "S" }
	local cx, cz = (ctx.x1 + ctx.x2) / 2, (ctx.z1 + ctx.z2) / 2
	local kind = room.kind

	local function bedRow(spacing, curtains, extras)
		for _, side in ipairs(longSides) do
			for i, s in ipairs(along(side, 8.4, spacing, 1.0)) do
				local pos, wd, ad = s[1], s[2], s[3]
				local bedCF = backTo(pos, wd)
				if put("Prop_HospitalBed", bedCF) then
					local head = pos + wd * 2.6
					put("Prop_BedsideTable", backTo(head + ad * 3.2, wd), false, 0.1)
					if extras and rng:NextNumber() < 0.6 then
						put("IVStand", backTo(head - ad * 3.0 - wd * 1.0, wd) * CFrame.Angles(0, rng:NextNumber() * 2, 0), false, 0.1)
					end
					if curtains then
						-- rideau entre deux lits, perpendiculaire au mur
						local cpos = pos + ad * (spacing / 2) + wd * 0.2
						local cf = CFrame.lookAt(cpos, cpos + ad) -- axe local X le long de wd
						put((rng:NextNumber() < 0.4) and "Prop_CurtainTorn" or "Prop_Curtain", cf, false, 0.0)
					end
				end
			end
		end
	end

	if kind == "ward" then
		bedRow(10.5, true, true)
		if rng:NextNumber() < 0.5 then put("Wheelchair", backTo(Vector3.new(cx + 4, y, cz), W[shortSides[1]]) * CFrame.Angles(0, 0.7, 0)) end
		put("Trolley", CFrame.new(cx - 3, y, cz) * CFrame.Angles(0, rng:NextNumber() * 3, 0))
	elseif kind == "icu" or kind == "er" then
		bedRow(12, true, true)
		put("Prop_NurseStation", facing(Vector3.new(cx, y, cz), W[longSides[1]]))
		for i = 1, 3 do put("Trolley", CFrame.new(cx + (i - 2) * 9, y, cz + 9) * CFrame.Angles(0, rng:NextNumber() * 3, 0)) end
		put("Prop_Gurney", CFrame.new(cx - 14, y, cz) * CFrame.Angles(0, 1.4, 0))
	elseif kind == "isolation" then
		bedRow(14, true, true)
	elseif kind == "exam" then
		local s = along(longSides[1], 8.4, 10, 2)[1]
		if s then put("Prop_HospitalBed", backTo(s[1], s[2])) end
		for _, t in ipairs(along(longSides[2], 2.2, 4.5, 2)) do
			if rng:NextNumber() < 0.5 then put("Sink", backTo(t[1], t[2])) else put("FilingCabinet", backTo(t[1], t[2])) end
		end
		put("OfficeDesk", backTo(Vector3.new(cx, y, cz), W[shortSides[1]]))
		put("OfficeChair", CFrame.new(cx + 2.5, y, cz) * CFrame.Angles(0, rng:NextNumber() * 6, 0))
	elseif kind == "office" or kind == "nurses" then
		if kind == "nurses" then put("Prop_NurseStation", facing(Vector3.new(cx, y, cz), W[longSides[2]])) end
		local d = put("OfficeDesk", backTo(Vector3.new(cx, y, cz - 2), W.N))
		put("OfficeChair", CFrame.new(cx, y, cz - 5.5) * CFrame.Angles(0, rng:NextNumber() * 6, 0))
		for _, side in ipairs({ longSides[1], shortSides[2] }) do
			for _, t in ipairs(along(side, 2.7, 3.2, 1.5)) do
				if rng:NextNumber() < 0.75 then put("FilingCabinet", backTo(t[1], t[2])) end
			end
		end
		local sh = along(longSides[2], 2.3, 8, 2)[1]
		if sh then put("Prop_MetalShelf", backTo(sh[1], sh[2])) end
	elseif kind == "storage" then
		-- rangees d'etageres paralleles avec allees
		local horizontal = wNS >= wWE
		if horizontal then
			local z = ctx.z1 + 2
			while z < ctx.z2 - 2 do
				local x = ctx.x1 + 5
				while x < ctx.x2 - 4 do put("Prop_MetalShelf", CFrame.new(x, y, z)); x += 8.2 end
				z += 6.5
			end
		else
			local x = ctx.x1 + 2
			while x < ctx.x2 - 2 do
				local z = ctx.z1 + 5
				while z < ctx.z2 - 4 do put("Prop_MetalShelf", CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 2, 0)); z += 8.2 end
				x += 6.5
			end
		end
	elseif kind == "pharmacy" then
		for _, side in ipairs({ longSides[1], shortSides[1], shortSides[2] }) do
			for _, t in ipairs(along(side, 2.3, 8, 1.5)) do put("Prop_MetalShelf", backTo(t[1], t[2])) end
		end
		put("Prop_NurseStation", facing(Vector3.new(cx, y, cz + 2), W[longSides[2]]))
	elseif kind == "morgue" then
		for _, t in ipairs(along(longSides[1], 3.4, 9.6, 1)) do put("Prop_MorgueFridge", backTo(t[1], t[2])) end
		local nz = 0
		for i = -1, 1, 2 do
			put("SteelTable", CFrame.new(cx + i * 5, y, cz + 3))
		end
		put("Trolley", CFrame.new(cx, y, cz + 9) * CFrame.Angles(0, 0.4, 0))
		put("Prop_Gurney", CFrame.new(cx + 9, y, cz - 3) * CFrame.Angles(0, 0.2, 0))
	elseif kind == "lab" then
		for _, side in ipairs(longSides) do
			for _, t in ipairs(along(side, 4.0, 13, 1)) do put("Prop_NurseStation", backTo(t[1], t[2])) end
		end
		put("SteelTable", CFrame.new(cx, y, cz))
		local sh = along(shortSides[1], 2.3, 8, 2)[1]
		if sh then put("Prop_MetalShelf", backTo(sh[1], sh[2])) end
		put("OfficeChair", CFrame.new(cx + 4, y, cz + 3) * CFrame.Angles(0, rng:NextNumber() * 6, 0))
	elseif kind == "radiology" then
		put("CTScanner", CFrame.new(cx, y, cz) * CFrame.Angles(0, (wNS >= wWE) and math.pi / 2 or 0, 0))
		local s = along(shortSides[2], 3.8, 9, 2)[1]
		if s then put("OfficeDesk", backTo(s[1], s[2])) end
		for _, t in ipairs(along(longSides[1], 2.7, 3.2, 3)) do if rng:NextNumber() < 0.5 then put("FilingCabinet", backTo(t[1], t[2])) end end
	elseif kind == "waiting" or kind == "lounge" then
		for _, side in ipairs(longSides) do
			for _, t in ipairs(along(side, 2.2, 7.2, 2)) do put("WaitingBench", backTo(t[1], t[2])) end
		end
		local v = along(shortSides[1], 2.8, 3.4, 3)
		for i = 1, math.min(2, #v) do put("VendingMachine", backTo(v[i][1], v[i][2])) end
	elseif kind == "hall" then
		-- banque d'accueil face a l'entree (sud), bancs en rangees, distributeurs
		put("Prop_ReceptionDesk", facing(Vector3.new(cx - 18, y, cz - 6), W.S), true)
		for row = 0, 2 do
			for col = 0, 3 do
				put("WaitingBench", facing(Vector3.new(cx + 12 + col * 7.5, y, cz - 14 + row * 7), W.N))
			end
		end
		local v = along("N", 2.8, 3.4, 30)
		for i = 1, math.min(3, #v) do put("VendingMachine", backTo(v[i][1], v[i][2])) end
		put("Wheelchair", CFrame.new(cx - 6, y, cz + 10) * CFrame.Angles(0, 2.2, 0))
		put("Prop_Gurney", CFrame.new(cx + 30, y, cz + 14) * CFrame.Angles(0, 0.3, 0))
	elseif kind == "cafeteria" then
		local s = along(shortSides[1], 4.0, 13, 2)
		for _, t in ipairs(s) do put("Prop_NurseStation", backTo(t[1], t[2])) end
		local x = ctx.x1 + 12
		while x < ctx.x2 - 6 do
			local z = ctx.z1 + 7
			while z < ctx.z2 - 6 do
				if put("SteelTable", CFrame.new(x, y, z)) then
					for _, o in ipairs({ { 0, -2.6 }, { 0, 2.6 } }) do
						if rng:NextNumber() < 0.7 then put("OfficeChair", CFrame.new(x + o[1] + rng:NextNumber() - 0.5, y, z + o[2]) * CFrame.Angles(0, rng:NextNumber() * 6, 0), false, 0.0) end
					end
				end
				z += 10
			end
			x += 11
		end
	elseif kind == "kitchen" then
		for _, side in ipairs(longSides) do
			for _, t in ipairs(along(side, 4.0, 13, 1)) do put("Prop_NurseStation", backTo(t[1], t[2])) end
		end
		put("SteelTable", CFrame.new(cx - 6, y, cz)); put("SteelTable", CFrame.new(cx + 6, y, cz))
		for _, t in ipairs(along(shortSides[2], 2.3, 8, 2)) do put("Prop_MetalShelf", backTo(t[1], t[2])) end
	elseif kind == "chapel" then
		local z = ctx.z1 + 9
		while z < ctx.z2 - 3 do
			put("Pew", facing(Vector3.new(cx - 5, y, z), W.N)); put("Pew", facing(Vector3.new(cx + 5, y, z), W.N))
			z += 4.5
		end
	elseif kind == "toilets" then
		for _, t in ipairs(along(longSides[1], 3.0, 4.6, 2)) do put("Toilet", backTo(t[1], t[2])) end
		for _, t in ipairs(along(longSides[2], 2.2, 4.2, 3)) do put("Sink", backTo(t[1], t[2])) end
	elseif kind == "surgery" then
		local t = put("SteelTable", CFrame.new(cx, y, cz) * CFrame.Angles(0, math.pi / 2, 0), true)
		local lp = Instance.new("Part")
		lp.Name = "SurgicalLight"; lp.Size = Vector3.new(3.6, 0.3, 3.6); lp.Anchored = true; lp.CanCollide = false
		lp.Material = Enum.Material.Neon; lp.Color = Color3.fromRGB(255, 236, 210)
		lp.CFrame = CFrame.new(cx, y + 11.5, cz)
		local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Bottom; sl.Angle = 60; sl.Range = 18; sl.Brightness = 1.8
		sl.Color = Color3.fromRGB(255, 232, 200); sl.Shadows = true; sl.Parent = lp
		lp:SetAttribute("Flicker", true); lp:SetAttribute("BaseBrightness", 1.8)
		lp.Parent = ctx.folder
		put("Trolley", CFrame.new(cx + 6, y, cz - 2) * CFrame.Angles(0, 0.3, 0))
		put("Trolley", CFrame.new(cx - 6, y, cz + 3) * CFrame.Angles(0, -0.5, 0))
		put("IVStand", CFrame.new(cx + 3, y, cz + 5))
		for _, s in ipairs(along(longSides[1], 2.7, 3.2, 4)) do if rng:NextNumber() < 0.6 then put("FilingCabinet", backTo(s[1], s[2])) end end
	end
	return count
end

return F
