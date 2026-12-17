-- Chatieres : on passe a quatre pattes. La camera descend au ras du sol, on avance lentement,
-- la camera tangue a chaque appui et on entend la roche racler.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local CRAWL_SPEED = 4
local EYE = 1.7            -- hauteur des yeux au-dessus du sol en rampant
local SCRAPES = { 9118633923, 9118770617, 9125932544 }

local zones = {}
local function scan()
	zones = {}
	local f = workspace:FindFirstChild("ActiveMaps")
	if not f then return end
	for _, d in ipairs(f:GetDescendants()) do
		if d:IsA("BasePart") and d:GetAttribute("Crawl") then zones[#zones + 1] = d end
	end
end
player:GetAttributeChangedSignal("InMap"):Connect(function() task.delay(2, scan) end)
task.spawn(function() while true do task.wait(5); if player:GetAttribute("InMap") then scan() end end end)

local function inZone(pos)
	for _, z in ipairs(zones) do
		if z.Parent then
			local l = z.CFrame:PointToObjectSpace(pos)
			if math.abs(l.X) <= z.Size.X / 2 and math.abs(l.Y) <= z.Size.Y / 2 + 6 and math.abs(l.Z) <= z.Size.Z / 2 then return z end
		end
	end
end

local crawling, normalSpeed, k, phase, nextScrape = false, nil, 0, 0, 0

RunService:BindToRenderStep("Crawl", Enum.RenderPriority.Input.Value + 3, function(dt)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local head = char and char:FindFirstChild("Head")
	if not (hum and hrp and head) then return end
	local z = (#zones > 0) and inZone(hrp.Position) or nil
	if z and not crawling then
		crawling = true
		normalSpeed = (hum.WalkSpeed ~= CRAWL_SPEED and not player:GetAttribute("Sprinting")) and hum.WalkSpeed or (normalSpeed or 10)
		player:SetAttribute("Crawling", true)
	elseif not z and crawling then
		crawling = false
		if hum.WalkSpeed == CRAWL_SPEED then hum.WalkSpeed = normalSpeed or 10 end
		player:SetAttribute("Crawling", false)
	end
	if crawling then hum.WalkSpeed = CRAWL_SPEED end
	-- camera : descente progressive vers le sol
	k += ((crawling and 1 or 0) - k) * math.clamp(dt * 4, 0, 1)
	if k < 0.002 and not crawling then
		if hum.CameraOffset ~= Vector3.zero then hum.CameraOffset = Vector3.zero end
		return
	end
	local floorY = hrp.Position.Y - hum.HipHeight - hrp.Size.Y / 2
	local drop = math.max(0, (head.Position.Y - floorY) - EYE)
	local moving = hum.MoveDirection.Magnitude > 0.1
	if moving and crawling then phase += dt * 5.5 end
	-- appuis mains / genoux : petit tangage
	local bob = crawling and moving and math.sin(phase) * 0.12 or 0
	local sway = crawling and moving and math.sin(phase * 0.5) * 0.18 or 0
	hum.CameraOffset = Vector3.new(sway * k, -drop * k + bob * k, 0)
	if crawling and moving and os.clock() > nextScrape then
		nextScrape = os.clock() + math.random(55, 110) / 100
		local s = Instance.new("Sound"); s.SoundId = "rbxassetid://" .. SCRAPES[math.random(1, #SCRAPES)]
		s.Volume = math.random(18, 32) / 100; s.PlaybackSpeed = math.random(80, 110) / 100; s.Parent = hrp; s:Play()
		game:GetService("Debris"):AddItem(s, 4)
	end
end)
