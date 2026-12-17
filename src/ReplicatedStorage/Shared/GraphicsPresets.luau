-- GraphicsPresets : niveaux de qualité graphique (côté client)
-- Chaque niveau règle les effets lourds (ombres des lampes, flou de profondeur, bloom, poussière, etc.)
-- pour que le jeu reste fluide sur les petits appareils tout en étant très beau sur les gros.
-- Utilisé par le lobby ; à réutiliser pour les maps (appeler Graphics.apply(niveau) après le chargement).

local Lighting = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local Graphics = {}
local detailStash = nil -- dossier de details de végétation retiré en qualité basse

Graphics.Levels = { "low", "medium", "high", "ultra" }

local PRESETS = {
	low = { bloom = false, dof = false, atmosphere = 0.08, globalShadows = false, tubeShadows = 0, deskShadows = false, moonLights = 0, moonShadows = false, screenLights = false, dust = 0 },
	medium = { bloom = true, dof = false, atmosphere = 0.18, globalShadows = true, tubeShadows = 0, deskShadows = false, moonLights = 3, moonShadows = false, screenLights = true, dust = 12 },
	high = { bloom = true, dof = false, atmosphere = 0.26, globalShadows = true, tubeShadows = 3, deskShadows = true, moonLights = 3, moonShadows = true, screenLights = true, dust = 28 },
	ultra = { bloom = true, dof = true, atmosphere = 0.28, globalShadows = true, tubeShadows = 8, deskShadows = true, moonLights = 3, moonShadows = true, screenLights = true, dust = 45 },
}

local function setEffect(name, on)
	local e = Lighting:FindFirstChild(name)
	if e then
		e.Enabled = on
	end
end

function Graphics.apply(level)
	local p = PRESETS[level] or PRESETS.high

	setEffect("LobbyBloom", p.bloom)
	setEffect("LobbyDOF", p.dof)
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if atm then
		atm.Density = p.atmosphere
	end
	Lighting.GlobalShadows = p.globalShadows

	local lobby = workspace:FindFirstChild("Lobby")
	if not lobby then
		return false
	end

	local lights = lobby:FindFirstChild("Lights")
	if lights then
		local i = 0
		for _, tube in ipairs(lights:GetChildren()) do
			local pl = tube:FindFirstChildOfClass("PointLight")
			if pl then
				i += 1
				pl.Shadows = i <= p.tubeShadows
			end
		end
	end

	local windows = lobby:FindFirstChild("Windows")
	if windows then
		local n = 0
		for _, d in ipairs(windows:GetChildren()) do
			local sl = d:FindFirstChildOfClass("SpotLight")
			if sl then
				n += 1
				sl.Enabled = n <= p.moonLights
				sl.Shadows = p.moonShadows
			end
		end
	end

	local desk = lobby:FindFirstChild("Desk")
	if desk then
		for _, d in ipairs(desk:GetChildren()) do
			local sp = d:FindFirstChildOfClass("SpotLight")
			if sp then
				sp.Shadows = p.deskShadows
			end
		end
	end

	local monitors = lobby:FindFirstChild("Monitors")
	if monitors then
		for _, d in ipairs(monitors:GetChildren()) do
			local sl = d:FindFirstChildOfClass("SurfaceLight")
			if sl then
				sl.Enabled = p.screenLights
			end
		end
	end

	local decor = lobby:FindFirstChild("Decor")
	if decor then
		local dust = decor:FindFirstChild("DustVolume")
		local pe = dust and dust:FindFirstChildOfClass("ParticleEmitter")
		if pe then
			pe.Rate = math.max(p.dust, 1)
			pe.Enabled = p.dust > 0
		end
	end
	local veg = lobby:FindFirstChild("Vegetation")
	if veg then
		local d = veg:FindFirstChild("Detail") or detailStash
		if d then
			if level == "low" then
				detailStash = d
				d.Parent = nil
			else
				d.Parent = veg
			end
		end
	end
	return true
end

-- Niveau conseillé au premier lancement selon l'appareil
function Graphics.defaultLevel()
	if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
		return "medium"
	end
	return "ultra"
end

-- Niveau juste en dessous (utilisé quand les FPS sont trop bas)
function Graphics.lower(level)
	local idx = table.find(Graphics.Levels, level) or 3
	return Graphics.Levels[math.max(1, idx - 1)]
end

function Graphics.isValid(level)
	return table.find(Graphics.Levels, level) ~= nil
end

return Graphics
