-- Boutique du lobby : objets achetes avec l'argent gagne en fin de partie
local ShopConfig = {}

ShopConfig.Items = {
	{ id = "Halogen", price = 400, kind = "perm",
		name = { en = "Halogen flashlight", fr = "Lampe halogène" },
		desc = { en = "Brighter beam that reaches further down the galleries.", fr = "Faisceau plus fort qui porte plus loin dans les galeries." } },
	{ id = "Stamina", price = 500, kind = "perm",
		name = { en = "Running shoes", fr = "Baskets de course" },
		desc = { en = "Sprint 50% longer and catch your breath faster.", fr = "Sprint 50 % plus long, souffle repris plus vite." } },
	{ id = "NightVision", price = 900, kind = "perm",
		name = { en = "NightShot camcorder", fr = "Caméscope NightShot" },
		desc = { en = "Press N: infrared night vision. Drains the battery twice as fast.", fr = "Touche N : vision de nuit infrarouge. Vide la batterie deux fois plus vite." } },
	{ id = "Battery", price = 40, kind = "stack", max = 3,
		name = { en = "Spare battery", fr = "Batterie de rechange" },
		desc = { en = "Press R when your camcorder battery runs low (max 3).", fr = "Touche R quand la batterie du caméscope faiblit (3 max)." } },
}

function ShopConfig.get(id)
	for _, it in ipairs(ShopConfig.Items) do if it.id == id then return it end end
end

-- gains de fin de partie
ShopConfig.Reward = {
	base = 25,          -- juste pour y etre alle
	perTenSec = 2,      -- par tranche de 10 s en vie
	surviveCap = 200,
	perTape = 20,       -- par cassette trouvee par l'equipe
	grate = 100,        -- la grille du puits a ete ouverte
}

-- batterie du camescope (lampe comprise) : duree d'une batterie pleine, en secondes
ShopConfig.BatterySeconds = 300

return ShopConfig
