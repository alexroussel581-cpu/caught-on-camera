-- Boutique du lobby + recapitulatif des gains a la fin d'une partie.
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local ShopConfig = require(RS:WaitForChild("Shared"):WaitForChild("ShopConfig"))
local Remotes = RS:WaitForChild("Remotes")
local ShopBuy = Remotes:WaitForChild("ShopBuy")
local RunReward = Remotes:WaitForChild("RunReward")

local player = Players.LocalPlayer
local C = {
	panel = Color3.fromRGB(18, 18, 22), panel2 = Color3.fromRGB(32, 32, 38), red = Color3.fromRGB(185, 28, 28),
	text = Color3.fromRGB(236, 236, 236), dim = Color3.fromRGB(150, 150, 160), green = Color3.fromRGB(80, 200, 100),
	gold = Color3.fromRGB(230, 190, 70), off = Color3.fromRGB(62, 62, 70),
}
local function L() local l = player:GetAttribute("Lang") or (string.sub(player.LocaleId, 1, 2) == "fr" and "fr" or "en"); return l == "fr" and "fr" or "en" end
local TXT = {
	fr = { shop = "BOUTIQUE", close = "Fermer", buy = "Acheter", owned = "Acquis", max = "Max", money = "Pas assez d'argent",
		youhave = "Tu en as %d", reward = "FIN DE L'ENREGISTREMENT", base = "Participation", survive = "En vie pendant %d s", tapes = "Cassettes trouvées (%d)",
		grate = "Grille ouverte", total = "TOTAL", ok = "Continuer", hint = "Gagne de l'argent en fin de partie : reste en vie, trouve les cassettes, ouvre la grille." },
	en = { shop = "SHOP", close = "Close", buy = "Buy", owned = "Owned", max = "Max", money = "Not enough money",
		youhave = "You have %d", reward = "END OF RECORDING", base = "Showed up", survive = "Alive for %d s", tapes = "Tapes found (%d)",
		grate = "Grate opened", total = "TOTAL", ok = "Continue", hint = "Earn money at the end of each run: stay alive, find tapes, open the grate." },
}
local function T(k) return TXT[L()][k] end
local function new(class, props, parent)
	local o = Instance.new(class); for k, v in pairs(props) do o[k] = v end; o.Parent = parent; return o
end
local function corner(p, r) new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, p) end

local gui = new("ScreenGui", { Name = "ShopGui", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 12 }, player:WaitForChild("PlayerGui"))

-- bouton + argent (en bas a gauche du lobby)
local btn = new("TextButton", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 24, 1, -24), Size = UDim2.fromOffset(230, 48),
	BackgroundColor3 = C.panel, BackgroundTransparency = 0.1, AutoButtonColor = true, Text = "", BorderSizePixel = 0 }, gui)
corner(btn); new("UIStroke", { Color = C.red, Transparency = 0.45, Thickness = 1.5, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, btn)
local btnTxt = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(0.5, 0, 1, 0), Font = Enum.Font.GothamBold,
	TextSize = 16, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left }, btn)
local moneyTxt = new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 0), Size = UDim2.new(0.5, 0, 1, 0),
	Font = Enum.Font.GothamBold, TextSize = 18, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right }, btn)

-- panneau
local panel = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(560, 470),
	BackgroundColor3 = C.panel, BackgroundTransparency = 0.04, Visible = false, BorderSizePixel = 0 }, gui)
corner(panel, 10); new("UIStroke", { Color = C.red, Transparency = 0.45, Thickness = 1.5 }, panel)
new("UISizeConstraint", { MaxSize = Vector2.new(560, 470) }, panel)
local title = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 14), Size = UDim2.new(1, -44, 0, 30), Font = Enum.Font.GothamBold,
	TextSize = 22, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left }, panel)
local hint = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 44), Size = UDim2.new(1, -44, 0, 34), Font = Enum.Font.Gotham,
	TextSize = 13, TextWrapped = true, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, panel)
local closeB = new("TextButton", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 14), Size = UDim2.fromOffset(90, 30), BackgroundColor3 = C.panel2,
	Font = Enum.Font.GothamBold, TextSize = 14, TextColor3 = C.text, BorderSizePixel = 0 }, panel)
corner(closeB, 6)
local list = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(18, 86), Size = UDim2.new(1, -36, 1, -100) }, panel)
new("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)
local rows = {}
local refresh
for i, it in ipairs(ShopConfig.Items) do
	local row = new("Frame", { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 80), BackgroundColor3 = C.panel2, BorderSizePixel = 0 }, list)
	corner(row, 8)
	local nm = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 8), Size = UDim2.new(1, -170, 0, 22), Font = Enum.Font.GothamBold,
		TextSize = 16, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left }, row)
	local ds = new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -170, 0, 40), Font = Enum.Font.Gotham,
		TextSize = 13, TextWrapped = true, TextColor3 = C.dim, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top }, row)
	local b = new("TextButton", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(140, 44), BackgroundColor3 = C.red,
		Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = C.text, BorderSizePixel = 0, AutoButtonColor = true }, row)
	corner(b, 6)
	rows[it.id] = { it = it, nm = nm, ds = ds, b = b }
	b.MouseButton1Click:Connect(function()
		local ok, why = ShopBuy:InvokeServer(it.id)
		if not ok and why == "money" then
			b.Text = T("money"); b.BackgroundColor3 = C.off
			task.delay(1.3, function() refresh() end)
		else
			local s = Instance.new("Sound"); s.SoundId = "rbxassetid://9113941308"; s.Volume = 0.4; s.Parent = gui; s:Play(); game:GetService("Debris"):AddItem(s, 2)
		end
	end)
end

refresh = function()
	local lang = L()
	btnTxt.Text = T("shop"); moneyTxt.Text = "$ " .. tostring(player:GetAttribute("Money") or 0)
	title.Text = T("shop") .. "   —   $ " .. tostring(player:GetAttribute("Money") or 0)
	hint.Text = T("hint"); closeB.Text = T("close")
	for id, r in pairs(rows) do
		local it = r.it
		r.nm.Text = it.name[lang] .. "   $" .. it.price
		r.ds.Text = it.desc[lang]
		if it.kind == "perm" and player:GetAttribute("Own_" .. id) then
			r.b.Text = T("owned"); r.b.BackgroundColor3 = C.green; r.b.Active = false; r.b.AutoButtonColor = false
		elseif it.kind == "stack" then
			local n = player:GetAttribute("Batteries") or 0
			r.ds.Text = it.desc[lang] .. "  " .. string.format(T("youhave"), n)
			if n >= (it.max or 99) then r.b.Text = T("max"); r.b.BackgroundColor3 = C.off
			else r.b.Text = T("buy"); r.b.BackgroundColor3 = ((player:GetAttribute("Money") or 0) >= it.price) and C.red or C.off end
		else
			r.b.Text = T("buy"); r.b.Active = true
			r.b.BackgroundColor3 = ((player:GetAttribute("Money") or 0) >= it.price) and C.red or C.off
		end
	end
	btn.Visible = player:GetAttribute("InMap") == nil
	if not btn.Visible then panel.Visible = false end
end
btn.MouseButton1Click:Connect(function() panel.Visible = not panel.Visible; refresh() end)
closeB.MouseButton1Click:Connect(function() panel.Visible = false end)
player.AttributeChanged:Connect(function(a)
	if a == "Money" or a == "Batteries" or a == "InMap" or a == "Lang" or a:sub(1, 4) == "Own_" then refresh() end
end)
refresh()

---------------------------------------------------------------- gains de fin de partie
RunReward.OnClientEvent:Connect(function(r)
	task.wait(1.5)
	local f = new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 300),
		BackgroundColor3 = C.panel, BackgroundTransparency = 0.04, BorderSizePixel = 0 }, gui)
	corner(f, 10); new("UIStroke", { Color = C.red, Transparency = 0.45, Thickness = 1.5 }, f)
	new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 16), Size = UDim2.new(1, 0, 0, 28), Font = Enum.Font.Code, TextSize = 22,
		TextColor3 = C.text, Text = T("reward") }, f)
	local lines = { { T("base"), r.base }, { string.format(T("survive"), r.seconds), r.survive }, { string.format(T("tapes"), r.tapes), r.tapeMoney } }
	if (r.grate or 0) > 0 then lines[#lines + 1] = { T("grate"), r.grate } end
	lines[#lines + 1] = { T("total"), r.total }
	for i, ln in ipairs(lines) do
		local last = i == #lines
		local y = 62 + (i - 1) * 32 + (last and 10 or 0)
		new("TextLabel", { BackgroundTransparency = 1, Position = UDim2.fromOffset(30, y), Size = UDim2.new(0.65, 0, 0, 26), Font = last and Enum.Font.GothamBold or Enum.Font.Gotham,
			TextSize = 16, TextColor3 = last and C.text or C.dim, TextXAlignment = Enum.TextXAlignment.Left, Text = ln[1] }, f)
		new("TextLabel", { BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -30, 0, y), Size = UDim2.new(0.3, 0, 0, 26),
			Font = Enum.Font.GothamBold, TextSize = 16, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Right, Text = "+ $" .. ln[2] }, f)
	end
	local ok = new("TextButton", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -16), Size = UDim2.fromOffset(160, 38), BackgroundColor3 = C.red,
		Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = C.text, Text = T("ok"), BorderSizePixel = 0 }, f)
	corner(ok, 6)
	ok.MouseButton1Click:Connect(function() f:Destroy() end)
	task.delay(15, function() if f.Parent then f:Destroy() end end)
end)
