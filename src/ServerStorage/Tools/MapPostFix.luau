-- MapPostFix : corrections appliquees apres HospitalBuilder2.build (decalques, murs superposes, flaques, seuils, sorties condamnees)
local P = {}
function P.run(map)
	local KIT = game:GetService("ServerStorage").Assets.Kit
	local st = { dec = 0, trim = 0, pud = 0, thr = 0 }
	for _, lv in ipairs({ "Level-1", "Level0", "Level1" }) do
		local L = map[lv]
		local walls = {}
		for _, p in ipairs(L.Walls:GetChildren()) do if p:IsA("BasePart") and p.Size.Y > 5 then table.insert(walls, p) end end
		local kept = {}
		if L:FindFirstChild("Decals") then
			for _, g in ipairs(L.Decals:GetChildren()) do
				local lk = g.CFrame.LookVector
				local del = false
				if math.abs(lk.Y) > 0.9 then
					local hw, hh = g.Size.X / 2, g.Size.Y / 2
					local rv, uv = g.CFrame.RightVector, g.CFrame.UpVector
					local c = g.Position
					local ex = Vector3.new(math.abs(hw * rv.X) + math.abs(hh * uv.X), 0, math.abs(hw * rv.Z) + math.abs(hh * uv.Z))
					for _, w in ipairs(walls) do
						local wp, ws = w.Position, w.Size
						if math.abs(c.X - wp.X) < ex.X + ws.X / 2 - 0.05 and math.abs(c.Z - wp.Z) < ex.Z + ws.Z / 2 - 0.05 and c.Y > wp.Y - ws.Y / 2 - 1 and c.Y < wp.Y + ws.Y / 2 + 1 then del = true break end
					end
				end
				if not del then
					for _, o in ipairs(kept) do
						if o.CFrame.LookVector:Dot(lk) > 0.99 and math.abs((o.Position - g.Position):Dot(lk)) < 0.2 and (o.Position - g.Position).Magnitude < (math.max(o.Size.X, o.Size.Y) + math.max(g.Size.X, g.Size.Y)) / 2 then del = true break end
					end
				end
				if del then g:Destroy(); st.dec += 1 else
					table.insert(kept, g)
					local d = g:FindFirstChildOfClass("Decal")
					if d then d.Transparency = math.min(0.6, d.Transparency + 0.15) end
				end
			end
		end
		task.wait()
	end
	local function span(p, ax) if ax then return p.Position.Z - p.Size.Z / 2, p.Position.Z + p.Size.Z / 2 else return p.Position.X - p.Size.X / 2, p.Position.X + p.Size.X / 2 end end
	local function setSpan(p, ax, s0, s1)
		local len, c = s1 - s0, (s0 + s1) / 2
		if ax then p.Size = Vector3.new(p.Size.X, p.Size.Y, len); p.Position = Vector3.new(p.Position.X, p.Position.Y, c)
		else p.Size = Vector3.new(len, p.Size.Y, p.Size.Z); p.Position = Vector3.new(c, p.Position.Y, p.Position.Z) end
	end
	for _, lv in ipairs({ "Level-1", "Level0", "Level1" }) do
		local groups = {}
		for _, p in ipairs(map[lv].Walls:GetChildren()) do
			if p:IsA("BasePart") and p.Transparency < 1 then
				local s = p.Size
				local thinX = s.X < s.Z
				local key = (thinX and "X" or "Z") .. string.format("%.2f|%.2f", thinX and p.Position.X or p.Position.Z, thinX and s.X or s.Z)
				groups[key] = groups[key] or {}
				table.insert(groups[key], p)
			end
		end
		for k, g in pairs(groups) do
			local ax = k:sub(1, 1) == "X"
			for i = 1, #g do for j = 1, #g do if i ~= j then
				local a, b = g[i], g[j]
				local yov = math.min(a.Position.Y + a.Size.Y / 2, b.Position.Y + b.Size.Y / 2) - math.max(a.Position.Y - a.Size.Y / 2, b.Position.Y - b.Size.Y / 2)
				if yov > 0.02 then
					local a0, a1 = span(a, ax)
					local b0, b1 = span(b, ax)
					if b0 > a0 + 0.001 and b0 < a1 - 0.02 and b1 > a1 + 0.02 then setSpan(b, ax, a1, b1); st.trim += 1 end
				end
			end end end
		end
		task.wait()
	end
	local rng = Random.new(5)
	for _, m in ipairs(map:GetDescendants()) do
		if m:IsA("Model") and m.Name:find("Puddle") and m.Parent and rng:NextNumber() < 0.5 then m:Destroy(); st.pud += 1 end
	end
	for _, d in ipairs(map.Doors:GetChildren()) do
		local fr = d:FindFirstChild("DoorFrame_Double") or d:FindFirstChild("DoorFrame_Single")
		if fr and fr.PrimaryPart and not d:FindFirstChild("Threshold") then
			local w = fr.Name == "DoorFrame_Double" and 11.6 or 7.4
			local p = Instance.new("Part"); p.Name = "Threshold"; p.Anchored = true; p.CanCollide = false; p.CastShadow = false
			p.Size = Vector3.new(w, 0.06, 1.05); p.CFrame = fr.PrimaryPart.CFrame * CFrame.new(0, 0.03, 0)
			p.Material = Enum.Material.DiamondPlate; p.Color = Color3.fromRGB(112, 110, 104); p.Parent = d
			st.thr += 1
		end
	end
	local L = map["Level-1"]
	local f = Instance.new("Folder"); f.Name = "DeadEnds"
	local ends = {}
	for _, x in ipairs({ -104, 24, 104 }) do table.insert(ends, { Vector3.new(x, -17, -120), Vector3.new(0, 0, 1) }); table.insert(ends, { Vector3.new(x, -17, 120), Vector3.new(0, 0, -1) }) end
	for _, z in ipairs({ -64, 0, 64 }) do table.insert(ends, { Vector3.new(-192, -17, z), Vector3.new(1, 0, 0) }); table.insert(ends, { Vector3.new(192, -17, z), Vector3.new(-1, 0, 0) }) end
	for _, e in ipairs(ends) do
		local c = e[1] + e[2] * 0.62
		local cf = CFrame.lookAt(c, c + e[2])
		local m = Instance.new("Model"); m.Name = "ExitDoor"
		local function pl(n, cf2) local x = KIT[n]:Clone(); x:PivotTo(cf2); x.Parent = m end
		pl("DoorFrame_Double", cf); pl("DoorLeaf_Double", cf * CFrame.new(-5.6, 0, 0)); pl("DoorLeaf_Double", cf * CFrame.new(5.6, 0, 0) * CFrame.Angles(0, math.pi, 0))
		local pos = c + e[2] * 0.3 + Vector3.new(0, 12.25, 0)
		local p = Instance.new("Part"); p.Name = "ExitSign"; p.Size = Vector3.new(2.6, 0.9, 0.25); p.Anchored = true
		p.Material = Enum.Material.SmoothPlastic; p.Color = Color3.fromRGB(30, 32, 30); p.CanCollide = false
		p.CFrame = CFrame.lookAt(pos, pos + e[2]); p.Parent = m
		local sg = Instance.new("SurfaceGui"); sg.Face = Enum.NormalId.Front; sg.LightInfluence = 0; sg.Brightness = 1.4
		sg.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize; sg.CanvasSize = Vector2.new(260, 90); sg.Parent = p
		local t = Instance.new("TextLabel"); t.Size = UDim2.fromScale(1, 1); t.BackgroundColor3 = Color3.fromRGB(20, 110, 60); t.BorderSizePixel = 0
		t.Text = "EXIT"; t.Font = Enum.Font.GothamBold; t.TextScaled = true; t.TextColor3 = Color3.fromRGB(225, 255, 230); t.Parent = sg
		local l = Instance.new("PointLight"); l.Color = Color3.fromRGB(60, 255, 120); l.Range = 9; l.Brightness = 0.6; l.Parent = p
		m.Parent = f
	end
	f.Parent = L.Props
	return st
end
return P
