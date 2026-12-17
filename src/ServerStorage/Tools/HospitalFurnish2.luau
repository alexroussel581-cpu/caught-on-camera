-- HospitalFurnish2 : amenagement realiste de chaque salle (objets Blender uniquement)
local F = {}
local sizeCache = {}
local function tplSize(ctx, name)
	if sizeCache[name] then return sizeCache[name] end
	local t = ctx.KIT:FindFirstChild(name)
	if not t then return nil end
	local _, s = t:GetBoundingBox()
	sizeCache[name] = s
	return s
end

function F.furnish(room, ctx)
	local rng = ctx.rng
	local function R(a, b) return a + rng:NextNumber() * (b - a) end
	local count, placed = 0, {}
	local function overlap(a, b) return a[1] < b[2] and a[2] > b[1] and a[3] < b[4] and a[4] > b[3] end
	local function boxFor(name, cf, pad)
		local s = tplSize(ctx, name) or Vector3.new(2, 2, 2)
		local alongX = math.abs(cf.XVector.X) > 0.7
		local w, d = (alongX and s.X or s.Z), (alongX and s.Z or s.X)
		local p = cf.Position
		pad = pad or 0.35
		return { p.X - w / 2 - pad, p.X + w / 2 + pad, p.Z - d / 2 - pad, p.Z + d / 2 + pad }
	end
	local function fits(box, pad)
		pad = pad or 0.35
		if box[1] + pad < ctx.x1 - 0.15 or box[2] - pad > ctx.x2 + 0.15 or box[3] + pad < ctx.z1 - 0.15 or box[4] - pad > ctx.z2 + 0.15 then return false end
		for _, k in ipairs(ctx.keep) do if overlap(box, k) then return false end end
		for _, p in ipairs(placed) do if overlap(box, p) then return false end end
		return true
	end
	local function put(name, cf, force, pad)
		local box = boxFor(name, cf, pad)
		if not force and not fits(box, pad) then return nil end
		local m = ctx.place(name, cf, ctx.folder)
		if m then placed[#placed + 1] = box; count += 1 end
		return m
	end
	local y = ctx.y
	local W = { N = Vector3.new(0, 0, -1), S = Vector3.new(0, 0, 1), W = Vector3.new(-1, 0, 0), E = Vector3.new(1, 0, 0) }
	local function along(side, depth, spacing, margin)
		local list = {}
		margin = margin or 1.2
		if side == "N" or side == "S" then
			local z = (side == "N") and (ctx.z1 + depth / 2) or (ctx.z2 - depth / 2)
			local n = math.floor((ctx.x2 - ctx.x1 - 2 * margin) / spacing)
			local start = (ctx.x1 + ctx.x2) / 2 - (n - 1) * spacing / 2
			for i = 0, n - 1 do list[#list + 1] = { Vector3.new(start + i * spacing, y, z), W[side], Vector3.new(1, 0, 0) } end
		else
			local x = (side == "W") and (ctx.x1 + depth / 2) or (ctx.x2 - depth / 2)
			local n = math.floor((ctx.z2 - ctx.z1 - 2 * margin) / spacing)
			local start = (ctx.z1 + ctx.z2) / 2 - (n - 1) * spacing / 2
			for i = 0, n - 1 do list[#list + 1] = { Vector3.new(x, y, start + i * spacing), W[side], Vector3.new(0, 0, 1) } end
		end
		return list
	end
	local backTo, facing = ctx.backTo, ctx.facing
	local wX, wZ = ctx.x2 - ctx.x1, ctx.z2 - ctx.z1
	local longS = (wX >= wZ) and { "N", "S" } or { "W", "E" }
	local shortS = (wX >= wZ) and { "W", "E" } or { "N", "S" }
	local cx, cz = (ctx.x1 + ctx.x2) / 2, (ctx.z1 + ctx.z2) / 2
	local C = Vector3.new(cx, y, cz)
	local longDir = (wX >= wZ) and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
	local k = room.kind

	local function wallRow(name, sides, depth, spacing, chance, margin)
		for _, sd in ipairs(sides) do
			for _, t in ipairs(along(sd, depth, spacing, margin)) do
				if not chance or rng:NextNumber() < chance then put(name, backTo(t[1], t[2])) end
			end
		end
	end
	local function bedRow(spacing, curtains, monitors)
		for _, sd in ipairs(longS) do
			for _, s in ipairs(along(sd, 8.6, spacing, 0.8)) do
				local pos, wd, ad = s[1], s[2], s[3]
				if put("Prop_HospitalBed", backTo(pos, wd) * CFrame.Angles(0, R(-0.04, 0.04), 0)) then
					local head = pos + wd * 2.8
					put("Prop_BedsideTable", backTo(head + ad * 3.0, wd), false, 0.1)
					if monitors and rng:NextNumber() < 0.8 then put("Prop_MonitorStand", backTo(head - ad * 3.1 - wd * 0.6, wd) * CFrame.Angles(0, R(-0.4, 0.4), 0), false, 0.05)
					elseif rng:NextNumber() < 0.6 then put("Prop_IVStand", backTo(head - ad * 2.9 - wd * 0.6, wd) * CFrame.Angles(0, R(0, 6), 0), false, 0.05) end
					if curtains then
						local cpos = pos + ad * (spacing / 2) + wd * 0.3
						put((rng:NextNumber() < 0.45) and "Prop_CurtainTorn" or "Prop_Curtain", CFrame.lookAt(cpos, cpos + ad), false, 0.0)
					end
				end
			end
		end
	end
	local function corner(name, sideA, sideB, depth)
		local p = Vector3.new(sideA == "W" and ctx.x1 + 3 or ctx.x2 - 3, y, sideB == "N" and ctx.z1 + depth / 2 or ctx.z2 - depth / 2)
		return put(name, backTo(p, W[sideB]))
	end

	if k == "ward" or k == "nursery" then
		bedRow(k == "nursery" and 8.5 or 10.5, true, false)
		put("Prop_InstrumentTrolley", CFrame.new(cx + R(-4, 4), y, cz) * CFrame.Angles(0, R(0, 6), 0))
		if rng:NextNumber() < 0.6 then put("Prop_Wheelchair", CFrame.new(cx + R(-8, 8), y, cz + R(-3, 3)) * CFrame.Angles(0, R(0, 6), 0)) end
	elseif k == "icu" or k == "recovery" or k == "er" then
		bedRow(12, true, true)
		put("Prop_NurseStation", facing(C, W[longS[1]]))
		put("Prop_InstrumentTrolley", CFrame.new(cx + 9, y, cz + R(-2, 2)) * CFrame.Angles(0, R(0, 6), 0))
		put("Prop_Gurney", CFrame.lookAt(C - longDir * 12, C - longDir * 12 + longDir) * CFrame.Angles(0, R(-0.3, 0.3), 0))
		put("Prop_Anesthesia", CFrame.new(cx - 8, y, cz + R(-3, 3)) * CFrame.Angles(0, R(0, 6), 0))
	elseif k == "isolation" then
		local s = along(longS[1], 8.6, 12, 2)[1]
		if s then
			put("Prop_HospitalBed", backTo(s[1], s[2]))
			put("Prop_MonitorStand", backTo(s[1] + s[2] * 2.2 + s[3] * 3.4, s[2]))
			put("Prop_IVStand", backTo(s[1] + s[2] * 2.2 - s[3] * 3.2, s[2]))
		end
		local t = along(longS[2], 1.4, 6, 2)[1]
		if t then put("Prop_Sink", backTo(t[1], t[2])) end
		put("Prop_GlassCabinet", backTo(Vector3.new(cx, y, cz) + W[shortS[1]] * ((shortS[1] == "W" or shortS[1] == "E") and wX / 2 - 0.9 or wZ / 2 - 0.9), W[shortS[1]]))
	elseif k == "surgery" then
		put("Prop_OpTable", CFrame.lookAt(C, C + longDir), true)
		ctx.place("Prop_SurgicalLamp", CFrame.lookAt(C, C + longDir), ctx.folder)
		-- spot chirurgical (gresille)
		local lp = Instance.new("Part")
		lp.Name = "FlickerLight"; lp.Size = Vector3.new(0.2, 0.2, 0.2); lp.Transparency = 1
		lp.Anchored = true; lp.CanCollide = false; lp.CanQuery = false; lp.CanTouch = false
		lp.CFrame = CFrame.lookAt(C + Vector3.new(0, 9.5, 0), C)
		local sl = Instance.new("SpotLight"); sl.Face = Enum.NormalId.Front; sl.Angle = 70; sl.Range = 20; sl.Brightness = 2.2
		sl.Color = Color3.fromRGB(255, 236, 210); sl.Shadows = true; sl.Parent = lp
		lp:SetAttribute("Flicker", true); lp:SetAttribute("BaseBrightness", 2.2)
		lp.Parent = ctx.lights
		put("Prop_Anesthesia", backTo(C - longDir * 6.5 + Vector3.new(0, 0, 0), -longDir) * CFrame.new(0, 0, 0) * CFrame.Angles(0, 0.3, 0))
		put("Prop_MonitorStand", CFrame.new(C - longDir * 5 + Vector3.new(longDir.Z, 0, longDir.X) * 4) * CFrame.Angles(0, R(0, 6), 0))
		put("Prop_InstrumentTrolley", CFrame.new(C + longDir * 3 + Vector3.new(longDir.Z, 0, longDir.X) * 4.6) * CFrame.Angles(0, R(-0.4, 0.4), 0))
		put("Prop_InstrumentTrolley", CFrame.new(C + longDir * 6 - Vector3.new(longDir.Z, 0, longDir.X) * 4.6) * CFrame.Angles(0, R(-0.4, 0.4), 0))
		put("Prop_IVStand", CFrame.new(C - longDir * 2 - Vector3.new(longDir.Z, 0, longDir.X) * 4))
		wallRow("Prop_GlassCabinet", { longS[1] }, 1.7, 6, 0.9, 2)
		wallRow("Prop_ScrubSink", { shortS[2] }, 2.1, 9, 0.7, 2)
		wallRow("Prop_MetalShelf", { shortS[1] }, 2.3, 8, 0.7, 2)
		local x = along(longS[2], 0.5, 9, 4)[1]
		if x then put("Prop_XRayViewer", backTo(x[1], x[2]), false, 0.0) end
		put("Prop_Gurney", CFrame.lookAt(C + longDir * 13, C + longDir * 14) * CFrame.Angles(0, 0.5, 0))
	elseif k == "scrub" then
		wallRow("Prop_ScrubSink", { longS[1] }, 2.1, 9, nil, 1)
		wallRow("Prop_Lockers", { longS[2] }, 1.9, 7.2, 0.8, 1)
		put("Prop_LaundryCart", CFrame.new(cx, y, cz) * CFrame.Angles(0, R(0, 6), 0))
	elseif k == "sterile" then
		wallRow("Prop_MetalShelf", { longS[1], longS[2] }, 2.3, 8, 0.9, 1)
		put("Prop_SteelTable", CFrame.lookAt(C, C + longDir))
		wallRow("Prop_GlassCabinet", { shortS[1] }, 1.7, 6, 0.8, 2)
	elseif k == "autopsy" then
		put("Prop_SteelTable", CFrame.lookAt(C, C + longDir), true)
		ctx.place("Prop_SurgicalLamp", CFrame.lookAt(C, C + longDir), ctx.folder)
		wallRow("Prop_ScrubSink", { longS[1] }, 2.1, 10, 0.8, 2)
		wallRow("Prop_GlassCabinet", { longS[2] }, 1.7, 7, 0.6, 2)
		put("Prop_InstrumentTrolley", CFrame.new(C + Vector3.new(longDir.Z, 0, longDir.X) * 4) * CFrame.Angles(0, R(0, 6), 0))
		put("Prop_Gurney", CFrame.lookAt(C + longDir * 10, C + longDir * 11) * CFrame.Angles(0, R(-0.3, 0.3), 0))
	elseif k == "morgue" then
		wallRow("Prop_MorgueFridge", { longS[1] }, 3.4, 9.6, nil, 0.6)
		if wX * wZ > 2500 then wallRow("Prop_MorgueFridge", { longS[2] }, 3.4, 9.6, 0.7, 0.6) end
		put("Prop_SteelTable", CFrame.lookAt(C, C + longDir))
		put("Prop_Gurney", CFrame.lookAt(C + longDir * 9, C + longDir * 10) * CFrame.Angles(0, R(-0.2, 0.2), 0))
		put("Prop_Gurney", CFrame.lookAt(C - longDir * 9, C - longDir * 8) * CFrame.Angles(0, R(-0.4, 0.4), 0))
	elseif k == "office" then
		local function desk(pos, wd, ad)
			if put("Prop_OfficeDesk", backTo(pos, wd)) then
				put("Prop_OfficeChair", CFrame.lookAt(pos - wd * 3.0, pos) * CFrame.Angles(0, R(-0.3, 0.3), 0), true)
				if ad then
					if rng:NextNumber() < 0.55 then put("Prop_FilingCabinet", backTo(pos + ad * 3.6 + wd * 0.1, wd), false, 0.05)
					elseif rng:NextNumber() < 0.6 then put("Prop_Bin", backTo(pos + ad * 3.1, wd), false, 0.05) end
				end
				return true
			end
		end
		if wX * wZ > 520 then
			for _, sd in ipairs(longS) do
				for _, t in ipairs(along(sd, 2.7, 9.5, 2.5)) do desk(t[1], t[2], t[3]) end
			end
			-- table de reunion au centre
			if put("Prop_CafeTable", CFrame.lookAt(C, C + longDir)) then
				for _, o in ipairs({ longDir * 2.6, -longDir * 2.6 }) do put("Prop_OfficeChair", CFrame.lookAt(C + o, C) * CFrame.Angles(0, R(-0.3, 0.3), 0), true) end
			end
			wallRow("Prop_FilingCabinet", { shortS[1] }, 2.5, 2.1, nil, 2)
			wallRow("Prop_MetalShelf", { shortS[2] }, 2.3, 8, 0.8, 3)
		else
			local t = along(longS[1], 2.7, 8, 3)
			local d = t[math.max(1, math.floor(#t / 2))]
			if d and desk(d[1], d[2], d[3]) then
				put("Prop_OfficeChair", CFrame.lookAt(d[1] - d[2] * 6, d[1]) * CFrame.Angles(0, R(-0.15, 0.15), 0), false, 0.1)
			end
			wallRow("Prop_FilingCabinet", { shortS[1] }, 2.5, 2.1, nil, 2.5)
			wallRow("Prop_MetalShelf", { longS[2] }, 2.3, 8, 0.7, 3)
			if rng:NextNumber() < 0.5 then wallRow("Prop_GlassCabinet", { shortS[2] }, 1.7, 6, 0.6, 3) end
		end
	elseif k == "exam" then
		local bb
		for _, sd in ipairs({ longS[1], longS[2], shortS[1], shortS[2] }) do
			for _, t in ipairs(along(sd, 8.6, 5, 1.5)) do
				if put("Prop_HospitalBed", backTo(t[1], t[2])) then bb = t break end
			end
			if bb then break end
		end
		if bb and rng:NextNumber() < 0.7 then put("Prop_FoldingScreen", CFrame.lookAt(bb[1] + bb[3] * 5.2 - bb[2] * 2, bb[1] + bb[3] * 5.2 - bb[2] * 2 + bb[3]) * CFrame.Angles(0, R(-0.2, 0.2), 0), false, 0.1) end
		local t = along(longS[2], 2.7, 8, 3)
		local d = t[1]
		if d and put("Prop_OfficeDesk", backTo(d[1], d[2])) then
			put("Prop_OfficeChair", CFrame.lookAt(d[1] - d[2] * 3.0, d[1]) * CFrame.Angles(0, R(-0.2, 0.2), 0), true)
		end
		if t[#t] and #t > 1 then put("Prop_Sink", backTo(t[#t][1] + t[#t][2] * 0.65, t[#t][2])) end
		local g = along(shortS[1], 1.7, 6, 3)[1]
		if g then put("Prop_GlassCabinet", backTo(g[1], g[2])) end
		local x = along(shortS[2], 0.5, 9, 3)[1]
		if x then put("Prop_XRayViewer", backTo(x[1], x[2]), false, 0.0) end
	elseif k == "radiology" then
		put("Prop_CTScanner", CFrame.lookAt(C, C + longDir), true)
		corner("Prop_OfficeDesk", "E", longS[1], 2.7)
		do local p = Vector3.new(ctx.x2 - 3, y, (longS[1] == "N") and ctx.z1 + 5.6 or ctx.z2 - 5.6); put("Prop_OfficeChair", CFrame.lookAt(p, p + W[longS[1]]) * CFrame.Angles(0, R(-0.3, 0.3), 0)) end
		wallRow("Prop_XRayViewer", { longS[2] }, 0.5, 8, 0.8, 4)
		wallRow("Prop_GlassCabinet", { shortS[1] }, 1.7, 7, 0.8, 3)
	elseif k == "waiting" or k == "hall" then
		local front = shortS[1]
		local f = W[front]
		local lat = Vector3.new(f.Z, 0, -f.X)
		local depth = (front == "N" or front == "S") and wZ or wX
		local width = (front == "N" or front == "S") and wX or wZ
		local frontPos = C + f * (depth / 2)
		put("Prop_ReceptionDesk", backTo(frontPos - f * 2.2 - lat * (width * 0.22), f), true)
		local rowD = 7.5
		local rows, maxRows = 0, (k == "hall") and 4 or 5
		while rowD < depth - 4 and rows < maxRows do
			rows += 1
			local n = math.min(math.floor((width - 6) / 8.6), 4)
			for c = 0, n - 1 do
				local off = (c - (n - 1) / 2) * 8.6
				if math.abs(off) > 3 then put("Prop_WaitingChairs", facing(frontPos - f * rowD + lat * off, f)) end
			end
			rowD += 6.2
		end
		wallRow("Prop_VendingMachine", { longS[2] }, 3.0, 3.8, 0.5, depth / 2 - 4)
		for _, t in ipairs(along(longS[1], 1.2, 12, 3)) do if rng:NextNumber() < 0.4 then put("Prop_Bin", backTo(t[1], t[2]), false, 0.1) end end
		if k == "hall" then
			-- bancs le long des murs du hall, face au centre
			wallRow("Prop_WaitingChairs", { longS[1], longS[2] }, 2.0, 9.5, 0.55, 8)
			put("Prop_Gurney", CFrame.lookAt(C - f * 6 + lat * 6, C - f * 6 + lat * 7) * CFrame.Angles(0, R(-0.3, 0.3), 0))
			put("Prop_Wheelchair", backTo(frontPos - f * 3 + lat * (width / 2 - 3), lat), false, 0.1)
			put("Prop_Wheelchair", backTo(frontPos - f * 6 + lat * (width / 2 - 3), lat), false, 0.1)
		end
	elseif k == "pharmacy" then
		wallRow("Prop_MetalShelf", { longS[1], shortS[1], shortS[2] }, 2.3, 8, 0.95, 1)
		wallRow("Prop_GlassCabinet", { longS[2] }, 1.7, 6, 0.5, 9)
		put("Prop_ReceptionDesk", CFrame.lookAt(C, C + W[longS[2]]))
	elseif k == "storage" or k == "closet" then
		if wX >= wZ then
			local z = ctx.z1 + 1.3
			while z < ctx.z2 - 1.2 do
				local x = ctx.x1 + 4.0
				while x < ctx.x2 - 3.8 do put("Prop_MetalShelf", CFrame.new(x, y, z) * CFrame.Angles(0, (math.floor(z) % 2 == 0) and 0 or math.pi, 0)); x += 7.6 end
				z += 6.2
			end
		else
			local x = ctx.x1 + 1.3
			while x < ctx.x2 - 1.2 do
				local z = ctx.z1 + 4.0
				while z < ctx.z2 - 3.8 do put("Prop_MetalShelf", CFrame.new(x, y, z) * CFrame.Angles(0, math.pi / 2, 0)); z += 7.6 end
				x += 6.2
			end
		end
		if rng:NextNumber() < 0.5 then put("Prop_LaundryCart", CFrame.new(cx, y, cz) * CFrame.Angles(0, R(0, 6), 0)) end
		if rng:NextNumber() < 0.4 then put("Prop_Wheelchair", CFrame.new(cx + R(-5, 5), y, cz + R(-5, 5)) * CFrame.Angles(0, R(0, 6), 0)) end
	elseif k == "toilets" then
		wallRow("Prop_ToiletStall", { longS[1] }, 6.0, 4.4, nil, 0.4)
		wallRow("Prop_Sink", { longS[2] }, 1.4, 3.6, 0.9, 2.5)
	elseif k == "chapel" then
		local dir = W.N
		local zf = ctx.z1 + 10
		while zf < ctx.z2 - 3 do
			put("Prop_Pew", facing(Vector3.new(cx - 6, y, zf), dir) * CFrame.Angles(0, R(-0.04, 0.04), 0))
			put("Prop_Pew", facing(Vector3.new(cx + 6, y, zf), dir) * CFrame.Angles(0, R(-0.04, 0.04), 0))
			zf += 4.8
		end
		put("Prop_SteelTable", facing(Vector3.new(cx, y, ctx.z1 + 3.5), W.S))
	elseif k == "cafeteria" then
		wallRow("Prop_KitchenCounter", { shortS[1] }, 2.7, 8.4, nil, 2)
		wallRow("Prop_VendingMachine", { longS[1] }, 3.0, 3.8, 0.4, 3)
		local x = ctx.x1 + 12
		while x < ctx.x2 - 6 do
			local z = ctx.z1 + 8
			while z < ctx.z2 - 7 do
				put("Prop_CafeTable", CFrame.new(x + R(-0.8, 0.8), y, z + R(-0.8, 0.8)) * CFrame.Angles(0, R(-0.25, 0.25), 0))
				z += 10
			end
			x += 10
		end
	elseif k == "kitchen" then
		wallRow("Prop_KitchenCounter", { longS[1] }, 2.7, 8.4, 0.9, 1)
		wallRow("Prop_Stove", { longS[2] }, 2.9, 5, 0.7, 2)
		put("Prop_SteelTable", CFrame.lookAt(C, C + longDir))
		put("Prop_SteelTable", CFrame.lookAt(C + longDir * 9, C + longDir * 10))
		wallRow("Prop_MetalShelf", { shortS[2] }, 2.3, 8, 0.9, 1)
	elseif k == "lab" then
		-- paillasses le long du grand mur, tabouret devant chacune
		for _, t in ipairs(along(longS[1], 2.6, 8.0, 1.4)) do
			if put("Prop_SteelTable", backTo(t[1], t[2])) and rng:NextNumber() < 0.85 then
				put("Prop_OfficeChair", CFrame.lookAt(t[1] - t[2] * 2.7, t[1]) * CFrame.Angles(0, R(-0.35, 0.35), 0), true)
			end
		end
		-- mur oppose : evier + armoires vitrees
		local o = along(longS[2], 1.7, 6, 2)
		if o[1] then put("Prop_Sink", backTo(o[1][1] + o[1][2] * 0.05, o[1][2])) end
		for i = 2, #o do if rng:NextNumber() < 0.8 then put("Prop_GlassCabinet", backTo(o[i][1], o[i][2])) end end
		-- ilot central si la salle est assez large
		local shortDim = math.min(wX, wZ)
		if shortDim >= 22 then
			local n = W[longS[1]]
			for _, off in ipairs({ -longDir * 4, longDir * 4 }) do
				local p = C + off
				if put("Prop_SteelTable", backTo(p - n * 1.35, n)) then put("Prop_OfficeChair", CFrame.lookAt(p - n * 4.2, p) * CFrame.Angles(0, R(-0.3, 0.3), 0), true) end
				if put("Prop_SteelTable", backTo(p + n * 1.35, -n)) then put("Prop_OfficeChair", CFrame.lookAt(p + n * 4.2, p) * CFrame.Angles(0, R(-0.3, 0.3), 0), true) end
			end
		end
		wallRow("Prop_MetalShelf", { shortS[1] }, 2.3, 8, 0.9, 2)
		local m = along(shortS[2], 2.3, 6, 2)[1]
		if m then put("Prop_MonitorStand", backTo(m[1], m[2]) * CFrame.Angles(0, R(-0.3, 0.3), 0)) end
	elseif k == "nurses" then
		put("Prop_NurseStation", facing(C, W[longS[2]]), true)
		for _, o in ipairs({ longDir * 2.5, -longDir * 2.5 }) do
			local p = C - W[longS[2]] * 4.2 + o
			put("Prop_OfficeChair", CFrame.lookAt(p, p + W[longS[2]]) * CFrame.Angles(0, R(-0.35, 0.35), 0), true)
		end
		wallRow("Prop_FilingCabinet", { longS[1] }, 2.5, 2.0, 0.8, 1.5)
		wallRow("Prop_GlassCabinet", { shortS[1] }, 1.7, 6, 0.9, 2)
	elseif k == "lounge" then
		wallRow("Prop_Lockers", { longS[1] }, 1.9, 7.2, nil, 1)
		put("Prop_CafeTable", CFrame.lookAt(C, C + longDir))
		wallRow("Prop_VendingMachine", { shortS[1] }, 3.0, 3.8, 0.7, 3)
		wallRow("Prop_KitchenCounter", { longS[2] }, 2.7, 8.4, 0.5, 3)
	elseif k == "boiler" then
		if wX * wZ > 3000 then
			put("Prop_Boiler", CFrame.lookAt(C - longDir * 12, C - longDir * 12 + longDir), true)
			put("Prop_Boiler", CFrame.lookAt(C + longDir * 12, C + longDir * 12 + longDir))
		else
			put("Prop_Boiler", CFrame.lookAt(C, C + longDir), true)
		end
		wallRow("Prop_MetalShelf", { longS[1] }, 2.3, 8, 0.6, 2)
	elseif k == "laundry" then
		for i = 1, 7 do put("Prop_LaundryCart", CFrame.new(cx + R(-wX / 2 + 3, wX / 2 - 3), y, cz + R(-wZ / 2 + 3, wZ / 2 - 3)) * CFrame.Angles(0, R(0, 6), 0)) end
		wallRow("Prop_MetalShelf", { longS[1] }, 2.3, 8, 0.9, 1)
		put("Prop_SteelTable", CFrame.lookAt(C, C + longDir))
	end
	-- ===== passe "vecu" : objets muraux + desordre au sol =====
	if k ~= "stairs" and k ~= "lift" then
		local sides = { "N", "S", "W", "E" }
		local function wallItem(name, chance)
			if rng:NextNumber() > chance then return end
			for _ = 1, 4 do
				local sd = sides[rng:NextInteger(1, 4)]
				local list = along(sd, 0, 5, 3)
				if #list > 0 then
					local t = list[rng:NextInteger(1, #list)]
					if put(name, backTo(t[1], t[2]), false, 0.1) then return end
				end
			end
		end
		local area = wX * wZ
		local office = (k == "office" or k == "nurses" or k == "lounge" or k == "exam")
		wallItem("Prop_WallClock", 0.55)
		wallItem("Prop_NoticeBoard", office and 0.8 or 0.3)
		wallItem("Prop_Extinguisher", 0.45)
		wallItem("Prop_WallPhone", office and 0.5 or 0.2)
		local pool
		if k == "morgue" or k == "autopsy" then pool = { "Prop_BodyGurney", "Prop_MedBoxes", "Prop_MopBucket", "Prop_Bin" }
		elseif k == "storage" or k == "closet" or k == "laundry" or k == "boiler" then pool = { "Prop_Boxes", "Prop_BoxStack", "Prop_BoxStack", "Prop_TrashBags", "Prop_StackedChairs", "Prop_MopBucket", "Prop_OxygenTanks" }
		elseif k == "office" or k == "nurses" then pool = { "Prop_Boxes", "Prop_Bin", "Prop_BoxStack" }
		elseif k == "lounge" then pool = { "Prop_Bin", "Prop_Boxes" }
		elseif k == "ward" or k == "icu" or k == "recovery" or k == "er" or k == "isolation" or k == "nursery" then pool = { "Prop_FoldingScreen", "Prop_OxygenTanks", "Prop_MedBoxes", "Prop_Bin", "Prop_Wheelchair", "Prop_IVStand" }
		elseif k == "surgery" or k == "scrub" or k == "sterile" or k == "lab" or k == "pharmacy" then pool = { "Prop_MedBoxes", "Prop_OxygenTanks", "Prop_Bin", "Prop_Boxes" }
		elseif k == "kitchen" or k == "cafeteria" then pool = { "Prop_Boxes", "Prop_Bin", "Prop_StackedChairs", "Prop_MopBucket" }
		elseif k == "waiting" or k == "hall" then pool = { "Prop_Bin", "Prop_Wheelchair" }
		elseif k == "toilets" then pool = { "Prop_MopBucket", "Prop_Bin" }
		else pool = { "Prop_Boxes", "Prop_Bin" } end
		local want = math.clamp(math.floor(area / 380), 1, 6)
		local got, tries = 0, 0
		while got < want and tries < want * 8 do
			tries += 1
			local name = pool[rng:NextInteger(1, #pool)]
			local sd = sides[rng:NextInteger(1, 4)]
			local list = along(sd, 2.6, 3.2, 1.6)
			if #list > 0 then
				local t = list[rng:NextInteger(1, #list)]
				if put(name, backTo(t[1], t[2]) * CFrame.Angles(0, R(-0.12, 0.12), 0), false, 0.25) then got += 1 end
			end
		end
		if k == "office" or k == "nurses" or k == "exam" or k == "pharmacy" or k == "lab" then
			for _ = 1, 2 do
				if rng:NextNumber() < 0.6 then put("Prop_Papers", CFrame.new(R(ctx.x1 + 3, ctx.x2 - 3), y, R(ctx.z1 + 3, ctx.z2 - 3)) * CFrame.Angles(0, R(0, 6.28), 0), false, -0.5) end
			end
		end
	end
	return count
end

return F
