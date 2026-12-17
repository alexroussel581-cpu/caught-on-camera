-- LobbyEffects : fait vaciller les lampes du lobby pour l'ambiance horreur

local ServerMode = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ServerMode"))
if ServerMode.isMatch() then return end

local lights = workspace:WaitForChild("Lobby"):WaitForChild("Lights")

local lamps = {}
for _, lamp in ipairs(lights:GetChildren()) do
	local light = lamp:FindFirstChildOfClass("PointLight")
	if light then
		table.insert(lamps, { part = lamp, light = light, base = light.Brightness })
	end
end

if #lamps == 0 then
	return
end

while true do
	task.wait(math.random(15, 55) / 10)
	local entry = lamps[math.random(1, #lamps)]
	for _ = 1, math.random(2, 6) do
		local dim = math.random() < 0.5
		entry.light.Brightness = dim and 0 or entry.base * 0.35
		entry.part.Material = dim and Enum.Material.SmoothPlastic or Enum.Material.Neon
		task.wait(0.03 + math.random() * 0.07)
	end
	entry.light.Brightness = entry.base
	entry.part.Material = Enum.Material.Neon
end
