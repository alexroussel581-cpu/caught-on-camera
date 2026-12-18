-- Effets des petits evenements (secousses de l'eboulement, chutes de pierres) et de la cachette.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local player = Players.LocalPlayer

---------------------------------------------------------------- secousses
local shakes = {}
RunService:BindToRenderStep("CataShake", Enum.RenderPriority.Camera.Value + 2, function()
	if #shakes == 0 then return end
	local cam = workspace.CurrentCamera
	local t = os.clock()
	local amp = 0
	for i = #shakes, 1, -1 do
		local s = shakes[i]
		local k = 1 - (t - s.t0) / s.dur
		if k <= 0 then table.remove(shakes, i) else amp += s.a * k * k end
	end
	if amp > 0 then
		local n = function(o) return math.noise(t * 18, o) end
		cam.CFrame = cam.CFrame * CFrame.Angles(n(1) * 0.05 * amp, n(2) * 0.05 * amp, n(3) * 0.03 * amp) * CFrame.new(n(4) * 0.15 * amp, n(5) * 0.15 * amp, 0)
	end
end)
RS:WaitForChild("CataFX").OnClientEvent:Connect(function(kind, a, dur)
	if kind == "Shake" then table.insert(shakes, { a = a, dur = dur or 1.5, t0 = os.clock() }) end
end)

---------------------------------------------------------------- cachette
local gui, veil, heart, breath
local function snd(id, vol, speed)
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = vol; s.PlaybackSpeed = speed or 1; s.Looped = true
	s.Parent = workspace.CurrentCamera; s:Play(); return s
end
local function out()
	if heart then heart:Destroy(); heart = nil end
	if breath then breath:Destroy(); breath = nil end
	if veil then
		local v = veil; veil = nil
		TweenService:Create(v, TweenInfo.new(0.6), { ImageTransparency = 1 }):Play()
		task.delay(0.7, function() if gui then gui:Destroy(); gui = nil end end)
	end
end
RS:WaitForChild("HideEvent").OnClientEvent:Connect(function(kind, cf)
	if kind == "In" then
		out()
		-- on se retourne : on regarde la galerie a travers les planches
		if cf then
			task.defer(function()
				local cam = workspace.CurrentCamera
				cam.CFrame = CFrame.lookAt(cam.CFrame.Position, cam.CFrame.Position + cf.LookVector)
			end)
		end
		gui = Instance.new("ScreenGui"); gui.Name = "HideVeil"; gui.IgnoreGuiInset = true; gui.ResetOnSpawn = false; gui.DisplayOrder = 3
		veil = Instance.new("ImageLabel"); veil.BackgroundTransparency = 1; veil.Size = UDim2.fromScale(1, 1)
		veil.Image = "rbxasset://textures/ui/TopBar/WhiteOverlayAsset.png"
		veil.ImageColor3 = Color3.new(0, 0, 0); veil.ImageTransparency = 1; veil.Parent = gui
		-- assombrit les bords : on voit a travers les interstices des planches
		local g = Instance.new("UIGradient"); g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.3, 0.75), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 0.1) })
		g.Parent = veil
		gui.Parent = player.PlayerGui
		TweenService:Create(veil, TweenInfo.new(0.5), { ImageTransparency = 0 }):Play()
		heart = snd(9043365842, 0.5, 1)
		breath = snd(2643071410, 0.25, 1.35)
	elseif kind == "Heard" then
		if heart then heart.PlaybackSpeed = 1.45; heart.Volume = 0.9 end
		if breath then breath.Volume = 0.6; breath.PlaybackSpeed = 1.6 end
	elseif kind == "Out" then
		out()
	end
end)
player.CharacterAdded:Connect(out)

---------------------------------------------------------------- le Sans-Visage : apparition et presence
local function burst(dur, strength)
	-- parasites du camescope : un voile de bruit qui claque puis s'eteint
	local g = Instance.new("ScreenGui"); g.Name = "SightStatic"; g.IgnoreGuiInset = true; g.DisplayOrder = 4; g.Parent = player.PlayerGui
	local f = Instance.new("ImageLabel"); f.BackgroundTransparency = 1; f.Size = UDim2.new(1, 200, 1, 200); f.Position = UDim2.fromOffset(-100, -100)
	f.Image = "rbxassetid://137988130041364"; f.ScaleType = Enum.ScaleType.Tile; f.TileSize = UDim2.fromOffset(180, 180); f.ImageTransparency = 1 - strength; f.Parent = g
	local t0 = os.clock()
	local c; c = RunService.RenderStepped:Connect(function()
		local k = (os.clock() - t0) / dur
		if k >= 1 then c:Disconnect(); g:Destroy(); return end
		f.Position = UDim2.fromOffset(-math.random(0, 180), -math.random(0, 180))
		f.ImageTransparency = 1 - strength * (1 - k) * (0.6 + math.random() * 0.4)
	end)
end
RS:WaitForChild("FacelessEvent").OnClientEvent:Connect(function(kind)
	if kind == "Sighting" then
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://1846887425"; s.Volume = 0.9; s.Parent = workspace.CurrentCamera; s:Play()
		game:GetService("Debris"):AddItem(s, 8)
		burst(0.9, 0.55)
		table.insert(shakes, { a = 0.35, dur = 0.8, t0 = os.clock() })
	end
end)
-- coeur qui s'emballe quand il est proche (sans le voir forcement)
local beat = Instance.new("Sound"); beat.SoundId = "rbxassetid://9043365842"; beat.Looped = true; beat.Volume = 0; beat.Parent = workspace.CurrentCamera
task.spawn(function()
	while true do
		task.wait(0.25)
		local near = math.huge
		local f = workspace:FindFirstChild("ActiveMaps")
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if f and hrp and player:GetAttribute("InMap") and not player:GetAttribute("Dead") then
			for _, map in ipairs(f:GetChildren()) do
				for _, m in ipairs(map:GetChildren()) do
					if m:IsA("Model") and m.Name:sub(1, 8) == "Faceless" then
						local r = m:FindFirstChild("HumanoidRootPart")
						if r then near = math.min(near, (r.Position - hrp.Position).Magnitude) end
					end
				end
			end
		end
		local k = math.clamp(1 - (near - 10) / 35, 0, 1)
		if k > 0 and not beat.IsPlaying then beat:Play() end
		beat.Volume = beat.Volume + (k * 0.85 - beat.Volume) * 0.3
		beat.PlaybackSpeed = 0.9 + k * 0.5
		if k == 0 and beat.Volume < 0.02 and beat.IsPlaying then beat:Stop() end
	end
end)
