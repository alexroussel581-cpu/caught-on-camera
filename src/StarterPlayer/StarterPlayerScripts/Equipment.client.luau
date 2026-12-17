-- Materiel du joueur pendant une partie : batterie du camescope (la lampe la vide),
-- batteries de rechange (R), lampe halogene, vision de nuit NightShot (N).
-- La lampe elle-meme est dans MapClient : on lui passe un multiplicateur via l'attribut "FlashGear".
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CAS = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local ShopConfig = require(RS:WaitForChild("Shared"):WaitForChild("ShopConfig"))
local UseBattery = RS:WaitForChild("Remotes"):WaitForChild("UseBattery")

local player = Players.LocalPlayer
local battery = 1
local night = false
local nightFx, nightLight
local running = false
local lowWarned = false

local function fr()
	local l = player:GetAttribute("Lang") or (string.sub(player.LocaleId, 1, 2) == "fr" and "fr" or "en")
	return l == "fr"
end

local function flashOn()
	local cam = workspace.CurrentCamera
	local fp = cam and cam:FindFirstChild("Flashlight")
	local sl = fp and fp:FindFirstChildOfClass("SpotLight")
	return sl and sl.Enabled, fp
end

local function hud()
	local g = player.PlayerGui:FindFirstChild("CameraFX")
	return g and g:FindFirstChild("Battery"), g
end

local function setNight(on)
	night = on and battery > 0
	if night then
		if not nightFx then
			nightFx = Instance.new("ColorCorrectionEffect"); nightFx.Name = "NightShot"
			nightFx.TintColor = Color3.fromRGB(150, 255, 150); nightFx.Saturation = -0.85; nightFx.Contrast = 0.25; nightFx.Brightness = 0.12
		end
		nightFx.Parent = Lighting
		if not nightLight then
			nightLight = Instance.new("PointLight"); nightLight.Name = "IR"; nightLight.Range = 45; nightLight.Brightness = 1.4
			nightLight.Color = Color3.fromRGB(200, 255, 200); nightLight.Shadows = false
		end
		local _, fp = flashOn(); if fp then nightLight.Parent = fp end
	else
		if nightFx then nightFx.Parent = nil end
		if nightLight then nightLight.Parent = nil end
	end
	local b, g = hud()
	local tag = g and g:FindFirstChild("NightTag")
	if g and not tag then
		tag = Instance.new("TextLabel"); tag.Name = "NightTag"; tag.BackgroundTransparency = 1; tag.Font = Enum.Font.Code; tag.TextSize = 20
		tag.TextColor3 = Color3.fromRGB(190, 255, 190); tag.TextStrokeTransparency = 0.6; tag.AnchorPoint = Vector2.new(1, 0)
		tag.Position = UDim2.new(1, -28, 0, 56); tag.Size = UDim2.fromOffset(160, 22); tag.TextXAlignment = Enum.TextXAlignment.Right
		tag.Text = "NIGHTSHOT"; tag.ZIndex = 5; tag.Parent = g
	end
	if tag then tag.Visible = night end
end

local function onNight(_, state)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if player:GetAttribute("Own_NightVision") then setNight(not night) end
	return Enum.ContextActionResult.Sink
end

local function onReload(_, state)
	if state ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Pass end
	if (player:GetAttribute("Batteries") or 0) > 0 and battery < 0.95 then
		UseBattery:FireServer()
		battery = 1; lowWarned = false
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://9113941308"; s.Volume = 0.4; s.PlaybackSpeed = 0.6
		s.Parent = game:GetService("SoundService"); s:Play(); game:GetService("Debris"):AddItem(s, 3)
	end
	return Enum.ContextActionResult.Sink
end

local function step(dt)
	if player:GetAttribute("Intro") then return end
	local on = flashOn()
	local drain = (on and 1 or 0.15) + (night and 1 or 0)        -- le camescope consomme un peu meme lampe eteinte
	battery = math.max(0, battery - dt * drain / ShopConfig.BatterySeconds)
	if battery <= 0 and night then setNight(false) end
	-- lampe : halogene plus fort ; batterie faible = la lampe faiblit puis clignote
	local gear = player:GetAttribute("Own_Halogen") and 1.35 or 1
	if battery < 0.15 then
		gear *= 0.35 + battery / 0.15 * 0.5
		if math.random() < 0.05 then gear *= 0.1 end
	end
	if battery <= 0 then gear = 0 end
	player:SetAttribute("FlashGear", gear)
	local _, fp = flashOn()
	local sl = fp and fp:FindFirstChildOfClass("SpotLight")
	if sl then sl.Range = player:GetAttribute("Own_Halogen") and 92 or 70 end
	-- affichage [|||| ]
	local b = hud()
	if b then
		local n = math.ceil(battery * 4)
		local spare = player:GetAttribute("Batteries") or 0
		b.Text = "[" .. string.rep("|", n) .. string.rep(" ", 4 - n) .. "]" .. (spare > 0 and (" +" .. spare) or "")
		b.TextColor3 = battery < 0.15 and Color3.fromRGB(255, 90, 80) or Color3.fromRGB(235, 235, 235)
		if battery < 0.15 then b.Visible = (os.clock() % 1) < 0.6 else b.Visible = true end
	end
	if battery < 0.15 and not lowWarned then
		lowWarned = true
		local spare = player:GetAttribute("Batteries") or 0
		local msg = spare > 0 and (fr() and "Batterie faible — [R] pour changer" or "Battery low — press [R] to swap")
			or (fr() and "Batterie faible" or "Battery low")
		local g = player.PlayerGui:FindFirstChild("CameraFX")
		if g then
			local l = Instance.new("TextLabel"); l.BackgroundTransparency = 1; l.Font = Enum.Font.Code; l.TextSize = 20
			l.TextColor3 = Color3.fromRGB(255, 120, 100); l.TextStrokeTransparency = 0.5; l.AnchorPoint = Vector2.new(0.5, 0)
			l.Position = UDim2.new(0.5, 0, 0, 40); l.Size = UDim2.fromOffset(500, 24); l.Text = msg; l.ZIndex = 6; l.Parent = g
			game:GetService("Debris"):AddItem(l, 4)
		end
	end
end

local function start()
	if running then return end
	running = true; battery = 1; lowWarned = false; night = false
	CAS:BindAction("NightShot", onNight, true, Enum.KeyCode.N)
	CAS:BindAction("SwapBattery", onReload, true, Enum.KeyCode.R)
	pcall(function()
		CAS:SetTitle("NightShot", "IR"); CAS:SetTitle("SwapBattery", "Batt")
		CAS:SetPosition("NightShot", UDim2.new(1, -165, 1, -225)); CAS:SetPosition("SwapBattery", UDim2.new(1, -235, 1, -165))
	end)
	RunService:BindToRenderStep("Equipment", Enum.RenderPriority.Camera.Value + 1, step)
end

local function stop()
	if not running then return end
	running = false
	setNight(false)
	pcall(function() CAS:UnbindAction("NightShot"); CAS:UnbindAction("SwapBattery") end)
	pcall(function() RunService:UnbindFromRenderStep("Equipment") end)
	player:SetAttribute("FlashGear", nil)
end

player:GetAttributeChangedSignal("InMap"):Connect(function()
	if player:GetAttribute("InMap") ~= nil then start() else stop() end
end)
if player:GetAttribute("InMap") ~= nil then start() end
