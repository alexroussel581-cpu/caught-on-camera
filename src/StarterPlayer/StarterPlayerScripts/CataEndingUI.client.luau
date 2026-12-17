-- Fin des Catacombes : pas de happy ending.
-- La plaque se souleve, la lumiere orange de la rue, les bruits de la ville... puis on est arrache vers le bas.
-- La cassette est retrouvee plus tard : le proprietaire de la camera n'a jamais ete retrouve.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local ev = RS:WaitForChild("CataEnding")

local SND = { street = 9112759541, scrape = 9119387133, slam = 9120256647, fall = 9125932544, static = 133315589251772 }

local function sound(gui, id, vol, pitch)
	local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. id; s.Volume = vol; s.PlaybackSpeed = pitch or 1
	s.Parent = gui; s:Play(); return s
end

ev.OnClientEvent:Connect(function(kind)
	local cam = workspace.CurrentCamera
	local gui = Instance.new("ScreenGui"); gui.Name = "CataEnding"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 50; gui.ResetOnSpawn = false
	local glow = Instance.new("Frame"); glow.Size = UDim2.fromScale(1, 1); glow.BackgroundColor3 = Color3.fromRGB(255, 165, 80); glow.BackgroundTransparency = 1; glow.BorderSizePixel = 0; glow.Parent = gui
	local black = Instance.new("Frame"); black.Size = UDim2.fromScale(1, 1); black.BackgroundColor3 = Color3.new(0, 0, 0); black.BackgroundTransparency = 1; black.BorderSizePixel = 0; black.Parent = gui
	-- neige d'image (bandes) pour la coupure de la camera
	local snow = Instance.new("Frame"); snow.Size = UDim2.fromScale(1, 1); snow.BackgroundTransparency = 1; snow.ClipsDescendants = true; snow.Parent = black
	local bars = {}
	for i = 1, 40 do
		local b = Instance.new("Frame"); b.BorderSizePixel = 0; b.Size = UDim2.new(1, 0, 1 / 40, 1); b.Position = UDim2.fromScale(0, (i - 1) / 40)
		b.BackgroundTransparency = 1; b.Parent = snow; bars[i] = b
	end
	local function label(txt, y, size, font, col)
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.new(1, 0, 0, size + 10); l.Position = UDim2.new(0, 0, y, 0)
		l.Text = txt; l.TextSize = size; l.Font = font; l.TextColor3 = col or Color3.fromRGB(225, 222, 214); l.TextTransparency = 1; l.ZIndex = 5; l.Parent = black
		return l
	end
	gui.Parent = player:WaitForChild("PlayerGui")

	-- 1. l'espoir : la plaque bouge, lumiere de la rue, la ville au-dessus
	local street = sound(gui, SND.street, 0, 1)
	TweenService:Create(street, TweenInfo.new(1.5), { Volume = 0.55 }):Play()
	sound(gui, SND.scrape, 0.5, 1.5)
	TweenService:Create(glow, TweenInfo.new(1.6, Enum.EasingStyle.Quad), { BackgroundTransparency = 0.72 }):Play()
	local c0 = cam.CFrame
	cam.CameraType = Enum.CameraType.Scriptable
	TweenService:Create(cam, TweenInfo.new(2.2, Enum.EasingStyle.Sine), { CFrame = c0 * CFrame.new(0, 1.2, 0) * CFrame.Angles(0.5, 0, 0) }):Play()
	task.wait(2.4)

	-- 2. quelque chose agrippe la jambe : on est arrache vers le bas, la plaque retombe
	sound(gui, SND.slam, 1, 0.8)
	sound(gui, SND.fall, 0.9, 0.7)
	street:Stop()
	glow.BackgroundTransparency = 1
	local start = cam.CFrame
	local t0 = os.clock()
	local con = RunService.RenderStepped:Connect(function()
		local t = math.min(1, (os.clock() - t0) / 0.9)
		local drop = t * t * 28
		cam.CFrame = start * CFrame.new(math.sin(t * 60) * 0.4, -drop, 0) * CFrame.Angles(t * 1.6, math.sin(t * 40) * 0.3, t * 2.2)
	end)
	task.wait(0.85)
	con:Disconnect()

	-- 3. coupure : neige, puis noir
	black.BackgroundTransparency = 0
	local st = sound(gui, SND.static, 0.7, 1)
	local t1 = os.clock()
	while os.clock() - t1 < 1.3 do
		for _, b in ipairs(bars) do
			local v = math.random(20, 230)
			b.BackgroundColor3 = Color3.fromRGB(v, v, v); b.BackgroundTransparency = math.random() * 0.4
		end
		task.wait(0.03)
	end
	for _, b in ipairs(bars) do b.BackgroundTransparency = 1 end
	st:Stop()
	task.wait(1.5)

	-- 4. la cassette retrouvee
	local lines = {
		label("TAPE RECOVERED", 0.36, 40, Enum.Font.Code),
		label("14 NOV 1998  -  bottom of a service well, Rue Remy-Dumoncel, Paris 14e", 0.45, 18, Enum.Font.Code),
		label("The camera was found switched on. Its owner was never found.", 0.5, 18, Enum.Font.Code),
		label("The manhole cover had been welded shut from the outside.", 0.58, 18, Enum.Font.Code, Color3.fromRGB(190, 60, 55)),
	}
	for _, l in ipairs(lines) do
		TweenService:Create(l, TweenInfo.new(1.2), { TextTransparency = 0 }):Play()
		task.wait(1.6)
	end
	task.wait(3)
	ev:FireServer("Done")
	local ma = RS:FindFirstChild("MapAction", true)
	if ma then ma:FireServer("Exit") end
	task.wait(1.2)
	cam.CameraType = Enum.CameraType.Custom
	TweenService:Create(black, TweenInfo.new(1.2), { BackgroundTransparency = 1 }):Play()
	for _, l in ipairs(lines) do TweenService:Create(l, TweenInfo.new(1), { TextTransparency = 1 }):Play() end
	task.wait(1.3)
	gui:Destroy()
end)
