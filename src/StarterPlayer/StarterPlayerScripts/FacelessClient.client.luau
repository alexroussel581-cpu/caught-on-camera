-- Cote joueur : etre attrape, la coupure "SIGNAL LOST", puis spectateur ; tremblement quand il hurle pres de nous.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local player = Players.LocalPlayer
local ev = RS:WaitForChild("FacelessEvent")

local shakeUntil, shakeAmp = 0, 0
RunService:BindToRenderStep("FacelessShake", Enum.RenderPriority.Camera.Value + 5, function()
	if os.clock() < shakeUntil then
		local k = (shakeUntil - os.clock())
		local c = workspace.CurrentCamera
		c.CFrame = c.CFrame * CFrame.Angles(math.noise(os.clock() * 25) * shakeAmp * k, math.noise(os.clock() * 25, 3) * shakeAmp * k, math.noise(os.clock() * 25, 7) * shakeAmp * k * 0.5)
	end
end)
local function shake(t, a) shakeUntil = os.clock() + t; shakeAmp = a end

local gui
local function screen()
	if gui then gui:Destroy() end
	gui = Instance.new("ScreenGui"); gui.Name = "FacelessDeath"; gui.IgnoreGuiInset = true; gui.DisplayOrder = 60; gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

-- spectateur : on suit un survivant (clic / touche pour changer)
-- remet la camera a l'horizontale (sinon la camera Roblox plante apres la vrille)
local function levelCam()
	local cam = workspace.CurrentCamera
	local p = cam.CFrame.Position
	local lv = cam.CFrame.LookVector
	local flat = Vector3.new(lv.X, 0, lv.Z)
	if flat.Magnitude < 0.05 then flat = Vector3.new(0, 0, -1) end
	cam.CFrame = CFrame.lookAt(p, p + flat.Unit)
end

local specList, specI, specOn = {}, 1, false
local specLabel
local function alive()
	local t = {}
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p:GetAttribute("InMap") ~= nil and tostring(p:GetAttribute("InMap")) == tostring(player:GetAttribute("InMap")) and not p:GetAttribute("Dead") and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then
			t[#t + 1] = p
		end
	end
	return t
end
local function spectate(step)
	specList = alive()
	if #specList == 0 then if specLabel then specLabel.Text = "" end return end
	specI = ((specI - 1 + (step or 0)) % #specList) + 1
	local p = specList[specI]
	local cam = workspace.CurrentCamera
	levelCam()
	cam.CameraType = Enum.CameraType.Custom
	cam.CameraSubject = p.Character:FindFirstChildOfClass("Humanoid")
	if specLabel then specLabel.Text = "SPECTATING  " .. string.upper(p.DisplayName) .. "   [click]" end
end
UIS.InputBegan:Connect(function(i, gp)
	if specOn and not gp and (i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch) then spectate(1) end
end)

ev.OnClientEvent:Connect(function(kind, arg)
	if kind == "Scream" then
		local c = player.Character; local hrp = c and c:FindFirstChild("HumanoidRootPart")
		if hrp then
			local d = (hrp.Position - arg).Magnitude
			if d < 45 then shake(1.6, 0.05 * (1 - d / 45)) end
		end
	elseif kind == "Grabbed" then
		pcall(function() StarterGui:SetCore("ResetButtonCallback", false) end)
		shake(2.2, 0.06)
		local cam = workspace.CurrentCamera
		local head = arg
		-- on fixe la camera sur le visage du monstre, tout pres
		cam.CameraType = Enum.CameraType.Scriptable
		local t0 = os.clock()
		RunService:BindToRenderStep("FacelessGrab", Enum.RenderPriority.Camera.Value + 1, function()
			local c = player.Character; local h = c and c:FindFirstChild("Head")
			if h and head and head.Parent then
				cam.CFrame = CFrame.lookAt(h.Position + Vector3.new(0, 0.4, 0), head.Position)
			end
		end)
		local g = screen()
		local red = Instance.new("Frame"); red.Size = UDim2.fromScale(1, 1); red.BackgroundColor3 = Color3.fromRGB(120, 0, 0); red.BackgroundTransparency = 1; red.BorderSizePixel = 0; red.Parent = g
		TweenService:Create(red, TweenInfo.new(1.2), { BackgroundTransparency = 0.75 }):Play()
	elseif kind == "Ripped" then
		RunService:UnbindFromRenderStep("FacelessGrab")
		local g = gui or screen()
		local cam = workspace.CurrentCamera
		-- la camera est arrachee vers le haut et tournoie
		local c0 = cam.CFrame
		local t0 = os.clock()
		RunService:BindToRenderStep("FacelessRip", Enum.RenderPriority.Camera.Value + 1, function()
			local t = math.min(1, (os.clock() - t0) / 0.5)
			cam.CFrame = c0 * CFrame.new(0, t * 3, 0) * CFrame.Angles(t * 2.2, t * 1.4, t * 3)
		end)
		task.wait(0.45)
		RunService:UnbindFromRenderStep("FacelessRip")
		levelCam()
		-- coupure : neige puis SIGNAL LOST
		local black = Instance.new("Frame"); black.Size = UDim2.fromScale(1, 1); black.BackgroundColor3 = Color3.new(0, 0, 0); black.BorderSizePixel = 0; black.Parent = g
		local bars = {}
		for i = 1, 36 do
			local b = Instance.new("Frame"); b.BorderSizePixel = 0; b.Size = UDim2.new(1, 0, 1 / 36, 1); b.Position = UDim2.fromScale(0, (i - 1) / 36); b.Parent = black; bars[i] = b
		end
		local st = Instance.new("Sound"); st.SoundId = "rbxassetid://133315589251772"; st.Volume = 0.6; st.Parent = g; st:Play()
		local t1 = os.clock()
		while os.clock() - t1 < 1.1 do
			for _, b in ipairs(bars) do local v = math.random(15, 220); b.BackgroundColor3 = Color3.fromRGB(v, v, v); b.BackgroundTransparency = math.random() * 0.4 end
			task.wait(0.03)
		end
		for _, b in ipairs(bars) do b:Destroy() end
		st:Stop()
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.new(1, 0, 0, 60); l.Position = UDim2.fromScale(0, 0.42)
		l.Text = "SIGNAL LOST"; l.Font = Enum.Font.Code; l.TextSize = 46; l.TextColor3 = Color3.fromRGB(220, 220, 215); l.Parent = black
		local l2 = l:Clone(); l2.Position = UDim2.fromScale(0, 0.52); l2.TextSize = 18; l2.Text = "REC  " .. os.date("!%H:%M:%S") .. "  -  CAMERA " .. string.upper(player.DisplayName); l2.Parent = black
		task.wait(3)
		TweenService:Create(black, TweenInfo.new(1.5), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(l, TweenInfo.new(1.5), { TextTransparency = 1 }):Play()
		TweenService:Create(l2, TweenInfo.new(1.5), { TextTransparency = 1 }):Play()
		specLabel = Instance.new("TextLabel"); specLabel.BackgroundTransparency = 1; specLabel.Size = UDim2.new(1, 0, 0, 30); specLabel.Position = UDim2.new(0, 0, 1, -70)
		specLabel.Font = Enum.Font.Code; specLabel.TextSize = 18; specLabel.TextColor3 = Color3.fromRGB(200, 60, 55); specLabel.Text = ""; specLabel.Parent = g
		specOn = true
		spectate(0)
	elseif kind == "AllDead" then
		local g = gui or screen()
		local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Size = UDim2.new(1, 0, 0, 60); l.Position = UDim2.fromScale(0, 0.3)
		l.Text = "NO SIGNAL FROM ANY CAMERA"; l.Font = Enum.Font.Code; l.TextSize = 30; l.TextColor3 = Color3.fromRGB(200, 60, 55); l.Parent = g
		task.wait(5)
		local ma = RS:FindFirstChild("MapAction", true)
		if ma then ma:FireServer("Exit") end
	end
end)

-- sortie de la map : on remet tout en ordre
player:GetAttributeChangedSignal("InMap"):Connect(function()
	if player:GetAttribute("InMap") == nil then
		specOn = false
		RunService:UnbindFromRenderStep("FacelessGrab"); RunService:UnbindFromRenderStep("FacelessRip")
		if gui then gui:Destroy(); gui = nil end
		pcall(function() StarterGui:SetCore("ResetButtonCallback", true) end)
		levelCam()
		local cam = workspace.CurrentCamera; cam.CameraType = Enum.CameraType.Custom
		local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if hum then cam.CameraSubject = hum end
		player.CharacterAdded:Once(function(c) cam.CameraSubject = c:WaitForChild("Humanoid") end)
	end
end)
