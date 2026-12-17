-- Optimisation : fusionne les murs invisibles alignes (boites qui se touchent et ont la meme section)
-- La forme de collision reste exactement la meme, avec ~5x moins de pieces.
return function(folder)
	local function r(x) return math.floor(x * 100 + 0.5) / 100 end
	local tpl = folder:GetChildren()[1]
	if not tpl then return 0 end
	local boxes, keep = {}, {}
	for _, p in ipairs(folder:GetChildren()) do
		local c = { select(4, p.CFrame:GetComponents()) }
		local ok = true
		for _, v in ipairs(c) do if math.abs(v) > 1e-3 and math.abs(math.abs(v) - 1) > 1e-3 then ok = false end end
		if ok then
			local h = p.CFrame:VectorToWorldSpace(p.Size / 2); h = Vector3.new(math.abs(h.X), math.abs(h.Y), math.abs(h.Z))
			local q = p.Position
			boxes[#boxes + 1] = { mn = { r(q.X - h.X), r(q.Y - h.Y), r(q.Z - h.Z) }, mx = { r(q.X + h.X), r(q.Y + h.Y), r(q.Z + h.Z) } }
		else
			keep[#keep + 1] = p
		end
	end
	local changed = true
	while changed do
		changed = false
		for a = 1, 3 do
			local b1, b2 = a % 3 + 1, (a + 1) % 3 + 1
			local groups = {}
			for _, b in ipairs(boxes) do
				local k = b.mn[b1] .. "," .. b.mx[b1] .. "," .. b.mn[b2] .. "," .. b.mx[b2]
				groups[k] = groups[k] or {}; table.insert(groups[k], b)
			end
			local nb = {}
			for _, g in pairs(groups) do
				table.sort(g, function(x, y) return x.mn[a] < y.mn[a] end)
				local cur = g[1]
				for i = 2, #g do
					local b = g[i]
					if b.mn[a] <= cur.mx[a] + 0.02 then
						cur = { mn = table.clone(cur.mn), mx = table.clone(cur.mx) }
						cur.mn[a] = math.min(cur.mn[a], b.mn[a]); cur.mx[a] = math.max(cur.mx[a], b.mx[a]); changed = true
					else
						nb[#nb + 1] = cur; cur = b
					end
				end
				nb[#nb + 1] = cur
			end
			boxes = nb
		end
	end
	local parts = {}
	for _, b in ipairs(boxes) do
		local p = tpl:Clone()
		p.Size = Vector3.new(b.mx[1] - b.mn[1], b.mx[2] - b.mn[2], b.mx[3] - b.mn[3])
		p.CFrame = CFrame.new((b.mn[1] + b.mx[1]) / 2, (b.mn[2] + b.mx[2]) / 2, (b.mn[3] + b.mx[3]) / 2)
		parts[#parts + 1] = p
	end
	for _, p in ipairs(folder:GetChildren()) do if not table.find(keep, p) then p:Destroy() end end
	for _, p in ipairs(parts) do p.Parent = folder end
	for _, p in ipairs(folder:GetChildren()) do
		p.CanTouch = false; p.CanQuery = true; p.CastShadow = false; p.CollisionGroup = "MapCollider"
	end
	return #folder:GetChildren()
end
