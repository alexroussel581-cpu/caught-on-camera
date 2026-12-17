-- CameraFX : rendu "camera trouvee" (cote client)
-- camera a la main (tremblement, balancement), mise au point qui respire, eblouissement des lampes,
-- reflets d'objectif, poussiere sur l'objectif, grain, vignette, incrustation camescope (REC + time code)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local FX = {}
FX.Images = { grain = "137988130041364", vignette = "114686873701197", glow = "83700123583844", streak = "79886489380629", lensdirt = "117301552969284" }

local player = Players.LocalPlayer
local running = false
local gui, parts, saved = nil, {}, nil
local t0 = 0
local walkPhase = 0
local smoothRot = CFrame.identity
local focus = 20
local glares = {}
local applied = CFrame.identity
local BASE_FOV = 75                        -- x1 .. x4
local zoomLevel, zoomShown = 1, 1          -- facteur demande / affiche
local zoomUntil = 0                        -- affichage de la barre
local refocus = 0                          -- flou de remise au point apres un zoom
local CAS = game:GetService("ContextActionService")
local MAX_GLARE = 5
local lagRot = nil                          -- orientation lissee (inertie quand on tourne)
local lastYaw = nil
local bank = 0
local runShown = 0
-- bruits de pas (par matiere du sol)
FX.Steps = {
	concrete = { "104345504554799", "70639393862430", "108290664490396", "96955798612091", "120195545352847", "78982375383648", "112000835797556", "106961831442199" },
	tile = { "112733259097591", "118048499719068", "85601232131360", "126965755395879", "133063162472741", "72966441854333", "139267724392327", "107732044493047" },
}
local stepSounds = {}
local lastStepSign = 0
local stepFolder = nil
local function buildSteps()
	local SS = game:GetService("SoundService")
	stepFolder = Instance.new("Folder"); stepFolder.Name = "MapFootsteps"; stepFolder.Parent = SS
	-- sons perso : SoundService > Footsteps > Concrete / Tile / Vinyl (des Sound dedans) remplacent ceux par defaut
	local custom = SS:FindFirstChild("Footsteps")
	local function addSound(kind, snd)
		stepSounds[kind] = stepSounds[kind] or {}
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain = 1.5; eq.MidGain = 0; eq.HighGain = (kind == "vinyl") and -9 or -3; eq.Parent = snd
		local rv = Instance.new("ReverbSoundEffect")
		rv.DecayTime = (kind == "tile") and 1.6 or 1.1; rv.Density = 0.9; rv.Diffusion = 0.9; rv.DryLevel = -1; rv.WetLevel = (kind == "tile") and -12 or -16; rv.Parent = snd
		snd.Parent = stepFolder
		table.insert(stepSounds[kind], snd)
	end
	for _, kind in ipairs({ "concrete", "tile", "vinyl" }) do
		local f = custom and (custom:FindFirstChild(kind) or custom:FindFirstChild(kind:sub(1, 1):upper() .. kind:sub(2)))
		if f then
			for _, c in ipairs(f:GetChildren()) do if c:IsA("Sound") then addSound(kind, c:Clone()) end end
		end
	end
	for kind, ids in pairs(FX.Steps) do
		if not stepSounds[kind] then
			for i, id in ipairs(ids) do
				local snd = Instance.new("Sound"); snd.Name = kind .. i; snd.SoundId = "rbxassetid://" .. id; snd.Volume = 0.5
				addSound(kind, snd)
			end
		end
	end
	if not stepSounds.vinyl then
		for i, id in ipairs(FX.Steps.concrete) do
			local snd = Instance.new("Sound"); snd.Name = "vinyl" .. i; snd.SoundId = "rbxassetid://" .. id; snd.Volume = 0.5
			addSound("vinyl", snd)
		end
	end
end
local function floorKind(root, char)
	local p = RaycastParams.new(); p.FilterType = Enum.RaycastFilterType.Exclude; p.FilterDescendantsInstances = { char, workspace.CurrentCamera }; p.CollisionGroup = "CamRay" -- ignore les murs invisibles des maps
	local r = workspace:Raycast(root.Position, Vector3.new(0, -6, 0), p)
	if not r then return nil end
	local inst = r.Instance
	local mv = inst:IsA("BasePart") and inst.MaterialVariant or ""
	if mv:find("Tile") or r.Material == Enum.Material.CeramicTiles or r.Material == Enum.Material.Marble then return "tile", 1 end
	if mv:find("Vinyl") then return "vinyl", 0.8 end
	return "concrete", 1
end
local function playStep(root, char, speed)
	local kind, mul = floorKind(root, char)
	if not kind or not stepSounds[kind] then return end
	local list = stepSounds[kind]
	local i = math.random(1, #list)
	if list.last == i and #list > 1 then i = (i % #list) + 1 end
	list.last = i
	local snd = list[i]
	snd.PlaybackSpeed = (kind == "vinyl" and 1.08 or 1) * (0.92 + math.random() * 0.14)
	snd.Volume = (0.32 + math.clamp(speed / 16, 0, 1.5) * 0.22) * mul
	snd.TimePosition = 0
	snd:Play()
end
local function muteDefault(char)
	if not char then return end
	local root = char:FindFirstChild("HumanoidRootPart")
	if not root then return end
	for _, d in ipairs(root:GetChildren()) do
		if d:IsA("Sound") and (d.Name == "Running" or d.Name == "Landing" or d.Name == "Jumping" or d.Name == "FreeFalling") then d.Volume = 0 end
	end
end

local function img(name)
	local id = FX.Images[name]
	return (id and id ~= "") and ("rbxassetid://" .. id) or ""
end

local function make(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function buildGui()
	gui = make("ScreenGui", { Name = "CameraFX", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 15, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	-- eblouissements (sous les autres calques)
	for i = 1, MAX_GLARE do
		local g = make("ImageLabel", { Name = "Glow" .. i, BackgroundTransparency = 1, Image = img("glow"), ImageColor3 = Color3.fromRGB(225, 240, 235), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 1 }, gui)
		local s = make("ImageLabel", { Name = "Streak" .. i, BackgroundTransparency = 1, Image = img("streak"), ImageColor3 = Color3.fromRGB(190, 215, 255), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 1 }, gui)
		glares[i] = { glow = g, streak = s }
	end
	parts.dirt = make("ImageLabel", { Name = "LensDirt", BackgroundTransparency = 1, Image = img("lensdirt"), Size = UDim2.fromScale(1, 1), ImageTransparency = 1, ZIndex = 2, ScaleType = Enum.ScaleType.Crop }, gui)
	parts.vignette = make("ImageLabel", { Name = "Vignette", BackgroundTransparency = 1, Image = img("vignette"), Size = UDim2.fromScale(1, 1), ImageTransparency = 0.05, ZIndex = 3 }, gui)
	parts.grain = make("ImageLabel", { Name = "Grain", BackgroundTransparency = 1, Image = img("grain"), Size = UDim2.new(1, 256, 1, 256), Position = UDim2.fromOffset(-128, -128),
		ScaleType = Enum.ScaleType.Tile, TileSize = UDim2.fromOffset(300, 300), ImageTransparency = 0.86, ZIndex = 4 }, gui)
	-- incrustation camescope
	local font = Enum.Font.Code
	parts.rec = make("TextLabel", { Name = "Rec", BackgroundTransparency = 1, Position = UDim2.fromOffset(34, 28), Size = UDim2.fromOffset(120, 26), Font = font, TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Color3.fromRGB(235, 235, 235), Text = "REC", ZIndex = 5, TextStrokeTransparency = 0.6 }, gui)
	parts.dot = make("Frame", { Name = "Dot", BackgroundColor3 = Color3.fromRGB(220, 30, 30), Position = UDim2.fromOffset(16, 35), Size = UDim2.fromOffset(12, 12), BorderSizePixel = 0, ZIndex = 5 }, gui)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, parts.dot)
	parts.tc = make("TextLabel", { Name = "TimeCode", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -24), Size = UDim2.fromOffset(240, 26), Font = font, TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(235, 235, 235), Text = "00:00:00:00", ZIndex = 5, TextStrokeTransparency = 0.6 }, gui)
	parts.date = make("TextLabel", { Name = "Date", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -28, 1, -52), Size = UDim2.fromOffset(240, 22), Font = font, TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(220, 220, 220), Text = "NOV 03 1998  02:47 AM", ZIndex = 5, TextStrokeTransparency = 0.6 }, gui)
	parts.bat = make("TextLabel", { Name = "Battery", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 28), Size = UDim2.fromOffset(120, 26), Font = font, TextSize = 22,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Color3.fromRGB(235, 235, 235), Text = "[|||  ]", ZIndex = 5, TextStrokeTransparency = 0.6 }, gui)
	-- barre de zoom W ---- T
	parts.zoom = make("Frame", { Name = "Zoom", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -40), Size = UDim2.fromOffset(300, 30), ZIndex = 5, Visible = false }, gui)
	make("TextLabel", { BackgroundTransparency = 1, Size = UDim2.fromOffset(24, 30), Font = font, TextSize = 20, Text = "W", TextColor3 = Color3.fromRGB(235, 235, 235), ZIndex = 5, TextStrokeTransparency = 0.6 }, parts.zoom)
	make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(24, 30), Font = font, TextSize = 20, Text = "T", TextColor3 = Color3.fromRGB(235, 235, 235), ZIndex = 5, TextStrokeTransparency = 0.6 }, parts.zoom)
	local track = make("Frame", { BackgroundColor3 = Color3.fromRGB(235, 235, 235), BackgroundTransparency = 0.6, BorderSizePixel = 0, Position = UDim2.fromOffset(32, 14), Size = UDim2.new(1, -64, 0, 2), ZIndex = 5 }, parts.zoom)
	parts.zoomFill = make("Frame", { BackgroundColor3 = Color3.fromRGB(235, 235, 235), BorderSizePixel = 0, Position = UDim2.fromOffset(0, -4), Size = UDim2.new(0, 0, 0, 10), ZIndex = 5 }, track)
	parts.zoomTxt = make("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -2), Size = UDim2.fromOffset(120, 22), Font = font, TextSize = 18, Text = "x1.0", TextColor3 = Color3.fromRGB(235, 235, 235), ZIndex = 5, TextStrokeTransparency = 0.6 }, parts.zoom)
	-- coins du viseur
	for _, c in ipairs({ { 0, 0, 1, 1 }, { 1, 0, -1, 1 }, { 0, 1, 1, -1 }, { 1, 1, -1, -1 } }) do
		local ax, ay, sx, sy = c[1], c[2], c[3], c[4]
		local base = UDim2.new(ax, sx * 70, ay, sy * 70)
		make("Frame", { BackgroundColor3 = Color3.fromRGB(230, 230, 230), BackgroundTransparency = 0.35, BorderSizePixel = 0, AnchorPoint = Vector2.new(ax, ay), Position = base, Size = UDim2.fromOffset(34, 2), ZIndex = 5 }, gui)
		make("Frame", { BackgroundColor3 = Color3.fromRGB(230, 230, 230), BackgroundTransparency = 0.35, BorderSizePixel = 0, AnchorPoint = Vector2.new(ax, ay), Position = base, Size = UDim2.fromOffset(2, 34), ZIndex = 5 }, gui)
	end
end

local function buildPost()
	saved = { exposure = Lighting.ExposureCompensation }
	parts.bloom = make("BloomEffect", { Name = "MapFX_Bloom", Intensity = 1.1, Size = 36, Threshold = 0.92 }, Lighting)
	local cata = (player:GetAttribute("PendingMap") == "map02") -- Catacombes : calcaire ocre, lumiere chaude des lampes
	parts.cc = make("ColorCorrectionEffect", { Name = "MapFX_Grade", Brightness = -0.02, Contrast = cata and 0.22 or 0.26, Saturation = cata and -0.08 or -0.4, TintColor = cata and Color3.fromRGB(255, 238, 212) or Color3.fromRGB(218, 230, 236) }, Lighting)
	parts.dof = make("DepthOfFieldEffect", { Name = "MapFX_Focus", FarIntensity = 0.32, NearIntensity = 0, FocusDistance = 20, InFocusRadius = 16 }, Lighting)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		saved.atm = { Density = atm.Density, Haze = atm.Haze, Color = atm.Color, Decay = atm.Decay, Glare = atm.Glare, Offset = atm.Offset }
		atm.Density = 0.3; atm.Haze = 0.8; atm.Color = (player:GetAttribute("PendingMap") == "map02") and Color3.fromRGB(66, 60, 52) or Color3.fromRGB(60, 66, 66); atm.Decay = Color3.fromRGB(20, 22, 24); atm.Glare = 0; atm.Offset = 0
	else
		parts.atm = make("Atmosphere", { Name = "MapFX_Atmosphere", Density = 0.3, Haze = 0.8, Color = (player:GetAttribute("PendingMap") == "map02") and Color3.fromRGB(66, 60, 52) or Color3.fromRGB(60, 66, 66), Decay = Color3.fromRGB(20, 22, 24), Glare = 0, Offset = 0 }, Lighting)
	end
end

-- liste des lampes allumees de la map active
local lampCache, lampCacheT = {}, 0
local function lamps(root)
	if os.clock() - lampCacheT < 1.5 then return lampCache end
	lampCacheT = os.clock(); lampCache = {}
	if root then
		for _, d in ipairs(root:GetDescendants()) do
			if (d:IsA("PointLight") or d:IsA("SpotLight")) and d.Parent and d.Parent:IsA("BasePart") then lampCache[#lampCache + 1] = d end
		end
	end
	return lampCache
end

local function step(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	local t = os.clock() - t0
	-- 1) camera a la main
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local speed = 0
	if hum and hum.RootPart then speed = Vector3.new(hum.RootPart.AssemblyLinearVelocity.X, 0, hum.RootPart.AssemblyLinearVelocity.Z).Magnitude end
	local moving = math.clamp(speed / 14, 0, 1.25)
	local run = math.clamp((speed - 16) / 7, 0, 1)
	runShown += (run - runShown) * math.clamp(dt * 4, 0, 1)
	walkPhase += dt * math.pi * math.max(speed, 6) / (4.6 + runShown * 2.2) * (moving > 0.05 and 1 or 0)
	local n = math.noise
	local idleA = math.rad(0.08) * (1 + (zoomShown - 1) * 0.6)
	local rx = n(t * 0.55, 1.3) * idleA + n(t * 2.3, 7.1) * idleA * 0.25
	local ry = n(t * 0.45, 4.7) * idleA + n(t * 1.9, 2.2) * idleA * 0.25
	local rz = n(t * 0.35, 9.9) * idleA * 0.5
	-- secousses de marche / course facon camera a l'epaule : la camera plonge a chaque pas,
	-- se balance de gauche a droite et penche un peu ; en courant c'est plus fort et plus nerveux
	local step = math.abs(math.sin(walkPhase))
	local k = moving * (1 + runShown * 1.1)
	local bob = -step * 0.13 * k + 0.06 * k
	local side = math.sin(walkPhase) * 0.07 * k
	local roll = math.sin(walkPhase) * math.rad(0.6) * k
	local pitch = (step - 0.5) * math.rad(0.55) * k
	local yawSw = math.sin(walkPhase + 0.6) * math.rad(0.3) * k
	local jit = runShown * moving
	local jx = (n(t * 11, 3.3) * math.rad(0.35) + n(t * 23, 8.1) * math.rad(0.12)) * jit
	local jy = (n(t * 9, 5.7) * math.rad(0.3)) * jit
	local target = CFrame.new(side, bob, 0) * CFrame.Angles(rx + pitch + jx, ry + yawSw + jy, rz + roll)
	smoothRot = smoothRot:Lerp(target, math.clamp(dt * 12, 0, 1))
	-- inertie de la camera : l'image suit la souris avec un leger retard + petite inclinaison dans les virages
	local baseRot = cam.CFrame.Rotation
	if not lagRot then lagRot = baseRot end
	lagRot = lagRot:Lerp(baseRot, math.clamp(dt * 13, 0, 1))
	local lv = baseRot.LookVector
	local yaw = math.atan2(-lv.X, -lv.Z)
	local yawVel = 0
	if lastYaw then
		local d = yaw - lastYaw
		if d > math.pi then d -= 2 * math.pi elseif d < -math.pi then d += 2 * math.pi end
		yawVel = d / math.max(dt, 1 / 240)
	end
	lastYaw = yaw
	bank += (math.clamp(-yawVel * 0.012, -math.rad(2.2), math.rad(2.2)) - bank) * math.clamp(dt * 6, 0, 1)
	local lagOff = baseRot:Inverse() * lagRot
	local extra = lagOff * CFrame.Angles(0, 0, bank) * smoothRot
	cam.CFrame = cam.CFrame * extra
	applied = extra
	-- pas : un son a chaque appui (synchronise avec le balancement)
	if hum and hum.RootPart and hum.FloorMaterial ~= Enum.Material.Air then
		local sgn = math.sin(walkPhase) >= 0 and 1 or -1
		if moving > 0.15 and sgn ~= lastStepSign and lastStepSign ~= 0 then playStep(hum.RootPart, char, speed) end
		lastStepSign = sgn
		muteDefault(char)
	end
	-- zoom optique (molette), progressif comme un moteur de zoom
	zoomShown += (zoomLevel - zoomShown) * math.clamp(dt * 4.5, 0, 1)
	cam.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(BASE_FOV + runShown * 7) / 2) / zoomShown))
	if parts.zoom then
		parts.zoom.Visible = os.clock() < zoomUntil
		parts.zoomFill.Size = UDim2.new((zoomShown - 1) / 3, 0, 0, 10)
		parts.zoomTxt.Text = "x" .. string.format("%.1f", zoomShown)
	end
	-- 2) mise au point qui respire
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char, cam }
	params.CollisionGroup = "CamRay" -- ignore les murs invisibles des maps
	local hit = workspace:Raycast(cam.CFrame.Position, cam.CFrame.LookVector * 120, params)
	local want = hit and (hit.Position - cam.CFrame.Position).Magnitude or 80
	focus += (want - focus) * math.clamp(dt * 2.2, 0, 1)
	refocus = math.max(0, refocus - dt * 1.6)
	if parts.dof then
		parts.dof.FocusDistance = focus
		parts.dof.InFocusRadius = math.clamp(focus * 0.8, 6, 30) * (1 - 0.85 * refocus) / zoomShown ^ 0.4
		parts.dof.FarIntensity = math.clamp(0.32 + 0.5 * refocus + 0.08 * (zoomShown - 1), 0, 1)
		-- les murs proches restent nets (sinon ils paraissent gris et sans texture) ; flou proche seulement pendant la mise au point du zoom
		parts.dof.NearIntensity = math.clamp(0.5 * refocus, 0, 1)
	end
	-- 3) grain et petites variations d'exposition
	if parts.grain then
		parts.grain.Position = UDim2.fromOffset(-math.random(0, 255), -math.random(0, 255))
		parts.grain.ImageTransparency = 0.84 + math.random() * 0.04
	end
	-- 4) eblouissement des lampes
	local vp = cam.ViewportSize
	local root = workspace:FindFirstChild("ActiveMaps")
	local cands = {}
	for _, l in ipairs(lamps(root)) do
		if l.Parent and l.Enabled and l.Brightness > 0.05 then
			local pos = l.Parent.Position
			local d = (pos - cam.CFrame.Position).Magnitude
			if d < 75 then
				local sp, onScreen = cam:WorldToViewportPoint(pos)
				if onScreen and sp.Z > 0 then
					local centre = 1 - math.clamp((Vector2.new(sp.X, sp.Y) - vp / 2).Magnitude / (vp.Magnitude * 0.55), 0, 1)
					cands[#cands + 1] = { l = l, d = d, sp = sp, w = l.Brightness * (1 - d / 75) * (0.35 + 0.65 * centre) }
				end
			end
		end
	end
	table.sort(cands, function(a, b) return a.w > b.w end)
	local totalGlare = 0
	for i = 1, MAX_GLARE do
		local g = glares[i]
		local c = cands[i]
		local vis = false
		if c then
			local dir = c.l.Parent.Position - cam.CFrame.Position
			local occ = workspace:Raycast(cam.CFrame.Position, dir * 0.97, params)
			if not occ or occ.Instance:IsDescendantOf(c.l.Parent.Parent) then
				vis = true
				local s = math.clamp(900 / math.max(c.d, 4), 40, 420) * (0.6 + c.l.Brightness * 0.3)
				g.glow.Size = UDim2.fromOffset(s, s)
				g.glow.Position = UDim2.fromOffset(c.sp.X, c.sp.Y)
				g.glow.ImageTransparency = math.clamp(1 - c.w * 0.55, 0.25, 0.95)
				g.streak.Size = UDim2.fromOffset(s * 4.2, s * 0.22)
				g.streak.Position = g.glow.Position
				g.streak.ImageTransparency = math.clamp(1 - c.w * 0.35, 0.45, 0.97)
				totalGlare += c.w
			end
		end
		g.glow.Visible = vis; g.streak.Visible = vis
	end
	if parts.dirt then parts.dirt.ImageTransparency = math.clamp(1 - totalGlare * 0.05, 0.9, 1) end
	if parts.bloom then parts.bloom.Intensity = 0.9 + math.clamp(totalGlare * 0.2, 0, 0.7) end
	-- 5) incrustation
	local ft = t
	if parts.tc then
		parts.tc.Text = string.format("%02d:%02d:%02d:%02d", math.floor(ft / 3600), math.floor(ft / 60) % 60, math.floor(ft) % 60, math.floor(ft * 25) % 25)
	end
	if parts.dot then parts.dot.Visible = (math.floor(t * 1.6) % 2) == 0 end
end

local pinchBase
local skyStash
local function onWheel(_, state, input)
	if state ~= Enum.UserInputState.Change then return Enum.ContextActionResult.Pass end
	local dz = input.Position.Z
	if dz == 0 then return Enum.ContextActionResult.Sink end
	local old = zoomLevel
	zoomLevel = math.clamp(zoomLevel + (dz > 0 and 0.35 or -0.35), 1, 4)
	if zoomLevel ~= old then zoomUntil = os.clock() + 2.2; refocus = 1 end
	return Enum.ContextActionResult.Sink
end

-- telephone / tablette : zoom en pincant l'ecran avec deux doigts
local pinchConn
local function onPinch(_, scale, _, state, gp)
	if state == Enum.UserInputState.Begin then pinchBase = zoomLevel; return end
	if state ~= Enum.UserInputState.Change or not pinchBase then return end
	local old = zoomLevel
	zoomLevel = math.clamp(pinchBase * scale, 1, 4)
	if math.abs(zoomLevel - old) > 0.01 then zoomUntil = os.clock() + 2.2; refocus = 1 end
end

function FX.start()
	if running then return end
	running = true
	zoomLevel, zoomShown, refocus = 1, 1, 0
	CAS:BindActionAtPriority("CameraZoom", onWheel, false, Enum.ContextActionPriority.High.Value, Enum.UserInputType.MouseWheel)
	if pinchConn then pinchConn:Disconnect() end
	pinchConn = game:GetService("UserInputService").TouchPinch:Connect(onPinch)
	t0 = os.clock()
	lagRot, lastYaw, bank, lastStepSign = nil, nil, 0, 0
	buildSteps()
	buildGui()
	buildPost()
	-- sous terre : pas de ciel (sinon le moindre interstice entre deux murs laisse voir du bleu)
	skyStash = {}
	for _, sk in ipairs(Lighting:GetChildren()) do
		if sk:IsA("Sky") then table.insert(skyStash, sk); sk.Parent = nil end
	end
	local black = Instance.new("Sky"); black.Name = "MapFX_NoSky"; black.CelestialBodiesShown = false; black.StarCount = 0
	for _, f in ipairs({ "SkyboxBk", "SkyboxDn", "SkyboxFt", "SkyboxLf", "SkyboxRt", "SkyboxUp" }) do black[f] = "rbxassetid://1" end
	black.Parent = Lighting
	RunService:BindToRenderStep("CameraFXUndo", Enum.RenderPriority.Camera.Value - 1, function()
		local cam = workspace.CurrentCamera
		if cam and applied ~= CFrame.identity then cam.CFrame = cam.CFrame * applied:Inverse(); applied = CFrame.identity end
	end)
	RunService:BindToRenderStep("CameraFX", Enum.RenderPriority.Camera.Value + 1, step)
end

function FX.stop()
	if not running then return end
	running = false
	pcall(function() CAS:UnbindAction("CameraZoom") end)
	if pinchConn then pinchConn:Disconnect(); pinchConn = nil end
	local cam = workspace.CurrentCamera
	if cam then cam.FieldOfView = 70 end
	pcall(function() RunService:UnbindFromRenderStep("CameraFX") end)
	pcall(function() RunService:UnbindFromRenderStep("CameraFXUndo") end)
	applied = CFrame.identity
	if gui then gui:Destroy(); gui = nil end
	if stepFolder then stepFolder:Destroy(); stepFolder = nil end
	stepSounds = {}
	local ch = player.Character
	local rt = ch and ch:FindFirstChild("HumanoidRootPart")
	if rt then for _, d in ipairs(rt:GetChildren()) do if d:IsA("Sound") and d.Name == "Running" then d.Volume = 0.65 end end end
	for _, k in ipairs({ "bloom", "cc", "dof", "atm" }) do if parts[k] then parts[k]:Destroy() end end
	parts = {}; glares = {}
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if saved and saved.atm and atm then for k, v in pairs(saved.atm) do atm[k] = v end end
	saved = nil
	local ns = Lighting:FindFirstChild("MapFX_NoSky"); if ns then ns:Destroy() end
	if skyStash then for _, sk in ipairs(skyStash) do sk.Parent = Lighting end; skyStash = nil end
end

return FX
