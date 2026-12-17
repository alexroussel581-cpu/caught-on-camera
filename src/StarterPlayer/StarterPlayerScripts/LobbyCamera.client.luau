-- LobbyCamera : dans le lobby (salon), camera normale a la 3e personne.
-- Les joueurs se deplacent librement. Dans une map, MapClient gere la camera.
local Players = game:GetService("Players")
local player = Players.LocalPlayer
if require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("ServerMode")).isMatch() then return end

local function refresh()
	local cam = workspace.CurrentCamera
	if player:GetAttribute("InMap") == nil and cam then
		cam.CameraType = Enum.CameraType.Custom
		cam.FieldOfView = 70
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMaxZoomDistance = 18
		player.CameraMinZoomDistance = 2
	end
end
player:GetAttributeChangedSignal("InMap"):Connect(function() task.defer(refresh) end)
player.CharacterAdded:Connect(function() task.defer(refresh) end)
refresh()
