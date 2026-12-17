-- LobbyBuilder : place les meubles Blender (import LOBBY1) dans le salon du lobby
local B = {}
local IMP = game.ServerStorage.Assets.Imports.LOBBY1
-- position des objets dans la scene Blender (x, y) -> origine dans l'import : (-x, -128, y)
local ORIG = {
	Sofa = {0, 0}, Armchair = {20, 0}, CoffeeTable = {40, 0}, Rug = {60, 0}, FloorLamp = {80, 0}, SideTable = {100, 0},
	Bookshelf = {120, 0}, TV = {140, 0}, Fireplace = {160, 0}, CorkBoard = {180, 0}, Plant = {200, 0}, Frames = {220, 0},
	Window = {0, 40}, Door = {20, 40}, Wainscot = {40, 40}, Crown = {60, 40}, Beam = {80, 40}, Sconce = {100, 40},
}
local PI = math.pi
local N, S, E, W = PI, 0, PI / 2, -PI / 2 -- rotation pour coller le dos au mur nord/sud/est/ouest

function B.place(parent, name, pos, yaw, scaleX)
	local node = IMP:FindFirstChild("Lobby_" .. name .. "_Node")
	local o = ORIG[name]
	local origin = Vector3.new(-o[1], -128, o[2])
	local target = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local m = Instance.new("Model"); m.Name = name
	for _, p in ipairs(node:GetChildren()) do
		if p:IsA("BasePart") then
			local c = p:Clone()
			local loc = p.Position - origin
			if scaleX then
				c.Size = Vector3.new(c.Size.X * scaleX, c.Size.Y, c.Size.Z)
				loc = Vector3.new(loc.X * scaleX, loc.Y, loc.Z)
			end
			c.CFrame = target * CFrame.new(loc)
			c.Anchored = true
			c.Parent = m
		end
	end
	m.Parent = parent
	return m
end

-- remplit un mur de segments (lambris, corniche) entre a et b le long du mur
local function run(parent, name, wall, a, b, y, back, nominal)
	local len = b - a
	local n = math.max(1, math.floor(len / nominal + 0.5))
	local seg = len / n
	for i = 0, n - 1 do
		local c = a + seg * (i + 0.5)
		local pos, yaw
		if wall == "N" then pos, yaw = Vector3.new(c, y, -20 + back), N
		elseif wall == "S" then pos, yaw = Vector3.new(-c, y, 20 - back), S
		elseif wall == "E" then pos, yaw = Vector3.new(26 - back, y, c), E
		else pos, yaw = Vector3.new(-26 + back, y, -c), W end
		B.place(parent, name, pos, yaw, seg / nominal)
	end
end

function B.build()
	local lobby = workspace.Lobby
	local old = lobby:FindFirstChild("Furniture"); if old then old:Destroy() end
	local F = Instance.new("Folder"); F.Name = "Furniture"; F.Parent = lobby
	local P = B.place
	local XW, ZW, H = 26, 20, 13
	-- coin cheminee (mur nord, moitie ouest)
	local fx = -8
	P(F, "Fireplace", Vector3.new(fx, 0, -ZW + 1.1), N)
	P(F, "Bookshelf", Vector3.new(fx - 9.6, 0, -ZW + 0.78), N)
	P(F, "Bookshelf", Vector3.new(fx + 9.6, 0, -ZW + 0.78), N)
	P(F, "Rug", Vector3.new(fx, 0, -9.3), 0.04)
	P(F, "CoffeeTable", Vector3.new(fx + 0.3, 0.06, -9.0), 0.05)
	P(F, "Sofa", Vector3.new(fx, 0.02, -2.0), 0.02)
	P(F, "SideTable", Vector3.new(fx - 6.9, 0, -2.2), 0.1)
	P(F, "SideTable", Vector3.new(fx + 6.9, 0, -2.4), -0.07)
	P(F, "Armchair", Vector3.new(fx + 9.4, 0.02, -10.2), 1.2)
	P(F, "Armchair", Vector3.new(fx - 9.4, 0.02, -9.8), -1.15)
	P(F, "FloorLamp", Vector3.new(fx - 13.2, 0, -14.5), 0)
	P(F, "Frames", Vector3.new(14.5, 7.4, -ZW + 0.2), N)
	-- coin TV (mur est)
	P(F, "TV", Vector3.new(XW - 1.45, 0, -9), E)
	P(F, "Sofa", Vector3.new(12.5, 0.02, -9.5), W + 0.02)
	P(F, "Rug", Vector3.new(18.5, 0, -9), PI / 2 + 0.03)
	P(F, "FloorLamp", Vector3.new(11.8, 0, -16.2), 0)
	P(F, "CorkBoard", Vector3.new(XW - 0.2, 4.4, 9), E)
	P(F, "Armchair", Vector3.new(19.5, 0.02, 9.5), W + 0.25)
	-- coin lecture (mur ouest, entre les fenetres)
	P(F, "Window", Vector3.new(-XW - 0.5, 0, -8), W)
	P(F, "Window", Vector3.new(-XW - 0.5, 0, 8), W)
	P(F, "Armchair", Vector3.new(-21.2, 0.02, 0.4), W + 0.35)
	P(F, "SideTable", Vector3.new(-24.2, 0, -1.4), 0.3)
	P(F, "FloorLamp", Vector3.new(-24, 0, 3.6), 0)
	-- entree (mur sud)
	P(F, "Door", Vector3.new(0, 0, ZW + 0.5), S)
	P(F, "Frames", Vector3.new(-13, 7.2, ZW - 0.2), S)
	P(F, "Frames", Vector3.new(14, 7.0, ZW - 0.2), S)
	for _, c in ipairs({ { -23.2, -17.2 }, { 23.2, -17.2 }, { -23.2, 17.2 }, { 23.2, 17.2 }, { -5.4, 17.4 }, { 5.4, 17.4 } }) do
		P(F, "Plant", Vector3.new(c[1], 0, c[2]), math.random() * 6)
	end
	-- lambris + corniche + poutres + appliques
	local old2 = lobby:FindFirstChild("Trim"); if old2 then old2:Destroy() end
	local A = Instance.new("Folder"); A.Name = "Trim"; A.Parent = lobby
	local function runN(a, b) run(A, "Wainscot", "N", a, b, 0, 0.1, 16) end
	runN(-XW, fx - 5.4); runN(fx + 5.4, XW)
	for _, s in ipairs({ { -XW, -3.3 }, { 3.3, XW } }) do run(A, "Wainscot", "S", s[1], s[2], 0, 0.1, 16) end
	run(A, "Wainscot", "E", -ZW, ZW, 0, 0.1, 16)
	for _, s in ipairs({ { -ZW, -11.9 }, { -4.1, 4.1 }, { 11.9, ZW } }) do run(A, "Wainscot", "W", -s[2], -s[1], 0, 0.1, 16) end
	run(A, "Crown", "N", -XW, XW, H, 0, 16); run(A, "Crown", "S", -XW, XW, H, 0, 16)
	run(A, "Crown", "E", -ZW, ZW, H, 0, 16); run(A, "Crown", "W", -ZW, ZW, H, 0, 16)
	for _, x in ipairs({ -18, -6, 6, 18 }) do P(A, "Beam", Vector3.new(x, H, 0), PI / 2, 40 / 60) end
	for _, s in ipairs({ { "N", 6 }, { "N", 22 }, { "S", -8 }, { "S", 8 }, { "E", 0 }, { "E", 16 }, { "W", 0 }, { "W", 16 }, { "W", -16 } }) do
		local w, c = s[1], s[2]
		local pos, yaw
		local y = 8.3
		if w == "N" then pos, yaw = Vector3.new(c, y, -ZW), N
		elseif w == "S" then pos, yaw = Vector3.new(c, y, ZW), S
		elseif w == "E" then pos, yaw = Vector3.new(XW, y, c), E
		else pos, yaw = Vector3.new(-XW, y, c), W end
		P(A, "Sconce", pos, yaw)
	end
	return F
end

-- lumieres chaudes, feu de cheminee, places assises
function B.lights()
	local lobby = workspace.Lobby
	local old = lobby:FindFirstChild("Lights"); if old then old:Destroy() end
	local Lf = Instance.new("Folder"); Lf.Name = "Lights"; Lf.Parent = lobby
	local WARM = Color3.fromRGB(255, 196, 140)
	local function anchor(name, pos)
		local p = Instance.new("Part"); p.Name = name; p.Anchored = true; p.CanCollide = false; p.CanQuery = false; p.CanTouch = false
		p.Transparency = 1; p.Size = Vector3.new(0.2, 0.2, 0.2); p.CFrame = CFrame.new(pos); p.CastShadow = false; p.Parent = Lf
		return p
	end
	local function point(name, pos, color, bright, range, shadows)
		local a = anchor(name, pos)
		local l = Instance.new("PointLight"); l.Color = color; l.Brightness = bright; l.Range = range; l.Shadows = shadows ~= false; l.Parent = a
		return a, l
	end
	local F = lobby.Furniture
	for _, m in ipairs(F:GetChildren()) do
		local cf = m:GetPivot()
		local mp = m:FindFirstChildWhichIsA("BasePart")
		if m.Name == "FloorLamp" then
			point("LampLight", mp.Position + Vector3.new(0, mp.Size.Y / 2 - 1.6, 0), WARM, 0.4, 12)
		elseif m.Name == "SideTable" then
			point("TableLampLight", mp.Position + Vector3.new(0, mp.Size.Y / 2 - 0.6, 0), WARM, 0.6, 12)
		end
	end
	for _, m in ipairs(lobby.Trim:GetChildren()) do
		if m.Name == "Sconce" then
			local mp = m:FindFirstChildWhichIsA("BasePart")
			point("SconceLight", mp.Position + Vector3.new(0, 0.2, 0), WARM, 0.35, 10, false)
		end
	end
	-- feu de cheminee : lumiere orange qui vacille + flammes
	local fire, fl = point("FireLight", Vector3.new(-8, 1.4, -17.6), Color3.fromRGB(255, 120, 45), 3, 28)
	fire:SetAttribute("Flicker", true)
	local f = Instance.new("Fire"); f.Size = 3.2; f.Heat = 5; f.Color = Color3.fromRGB(255, 120, 40); f.SecondaryColor = Color3.fromRGB(255, 200, 80)
	local fp = anchor("Flames", Vector3.new(-8, 0.9, -17.9)); f.Parent = fp
	local sm = Instance.new("Smoke"); sm.Opacity = 0.05; sm.RiseVelocity = 2; sm.Size = 1; sm.Color = Color3.fromRGB(40, 36, 32); sm.Parent = fp
	local snd = Instance.new("Sound"); snd.Name = "Crackle"; snd.SoundId = "rbxassetid://236387093"; snd.Looped = true; snd.Volume = 0.35
	snd.RollOffMaxDistance = 45; snd.RollOffMinDistance = 6; snd.Parent = fp
	-- clair de lune par les fenetres
	for _, z in ipairs({ -8, 8 }) do
		local a = anchor("Moon", Vector3.new(-33, 14, z - 4))
		a.CFrame = CFrame.lookAt(a.Position, Vector3.new(-16, 0, z + 2))
		local sl = Instance.new("SpotLight"); sl.Color = Color3.fromRGB(120, 150, 210); sl.Brightness = 1.2; sl.Range = 40; sl.Angle = 50; sl.Shadows = true; sl.Face = Enum.NormalId.Front; sl.Parent = a
	end
	point("Fill", Vector3.new(0, 10, 8), Color3.fromRGB(255, 200, 150), 0.25, 24, false)
	-- ecran TV : lueur bleutee
	local tv = F:FindFirstChild("TV")
	if tv then
		point("TVGlow", Vector3.new(23.2, 4.2, -9), Color3.fromRGB(120, 150, 255), 0.5, 10, false)
	end
	-- places assises (invisibles) sur les canapes et fauteuils
	for _, m in ipairs(F:GetChildren()) do
		local mp = m:FindFirstChildWhichIsA("BasePart")
		if m.Name == "Sofa" or m.Name == "Armchair" then
			local cf = mp.CFrame
			local offs = m.Name == "Sofa" and { -2.8, 0, 2.8 } or { 0 }
			for _, ox in ipairs(offs) do
				local seat = Instance.new("Seat"); seat.Name = "Seat"; seat.Anchored = true; seat.Transparency = 1; seat.CanCollide = false
				seat.Size = Vector3.new(2.4, 0.2, 2.2)
				local top = cf.Position.Y - mp.Size.Y / 2 + 2.0
				seat.CFrame = CFrame.new(cf.Position) * (cf - cf.Position) * CFrame.new(ox, 0, -0.5)
				seat.CFrame = CFrame.new(seat.Position.X, top, seat.Position.Z) * (cf - cf.Position)
				seat.Parent = m
			end
		end
		if m.Name == "Rug" then for _, p in ipairs(m:GetChildren()) do if p:IsA("BasePart") then p.CanCollide = false end end end
	end
end
return B