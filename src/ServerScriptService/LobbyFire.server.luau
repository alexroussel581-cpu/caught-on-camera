-- feu de cheminee du lobby : la lumiere vacille doucement, le crepitement tourne en boucle
if require(game.ReplicatedStorage.Shared.ServerMode).isMatch() then return end
local lobby = workspace:WaitForChild("Lobby")
local lights = lobby:WaitForChild("Lights")
local fire = lights:WaitForChild("FireLight"):FindFirstChildOfClass("PointLight")
local snd = lights:WaitForChild("Flames"):FindFirstChild("Crackle")
if snd then snd:Play() end
local t = 0
while true do
	t += 0.05
	local n = math.noise(t * 1.7, 0.3) * 0.6 + math.noise(t * 6.1, 2.1) * 0.25
	fire.Brightness = 2.6 + n * 1.4
	fire.Range = 26 + n * 3
	task.wait(0.05)
end
