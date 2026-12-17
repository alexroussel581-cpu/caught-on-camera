-- LoadingBoot : affiche l'ecran de chargement des l'arrivee dans un serveur de partie
local TS = game:GetService("TeleportService")
local Players = game:GetService("Players")
local RF = game:GetService("ReplicatedFirst")
local data = TS:GetLocalPlayerTeleportData()
local arriving = TS:GetArrivingTeleportGui()
if not (type(data) == "table" and data.mapId) and not arriving then return end
local LS = require(script.Parent:WaitForChild("LoadingScreen"))
local player = Players.LocalPlayer
local lang = (string.sub(player.LocaleId, 1, 2) == "fr") and "fr" or "en"
LS.show({ lang = lang, mapName = "" })
if arriving then arriving:Destroy() end
RF:RemoveDefaultLoadingScreen()
if type(data) == "table" and data.mapId then player:SetAttribute("PendingMap", data.mapId) end
LS.finish(4)
