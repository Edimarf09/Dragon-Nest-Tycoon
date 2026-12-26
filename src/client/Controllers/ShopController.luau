-- Loja em ouro (ovos) e Upgrades: cada uma com seu botão e sua janela (não misturar pra não confundir).
-- Visual no editor: Hub.EggShop (ProximityPrompt)/HUD.ShopPanel e HUD.UpgradesButton/UpgradesPanel
-- (Title, Grid de cards — Classes/Card —, Odds na loja, Close). Clicar no card = comprar (ouro: sem
-- janela de confirmação). O servidor (ShopService) valida e cobra.
local Players = game:GetService("Players")
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Shared = ReplicatedStorage:WaitForChild("Shared").Data
local Shop = require(Shared.Shop)
local Upgrades = require(Shared.Upgrades)
local Eggs = require(Shared.Eggs)
local Species = require(Shared.Species)
local Window = require(script.Parent.Parent.Classes.Window)
local Card = require(script.Parent.Parent.Classes.Card)

local player = Players.LocalPlayer
local M = {}
local GOLD = Color3.fromRGB(255, 214, 64) -- preço em ouro
-- ícone de cada upgrade (os sem ícone ficam na cor)
local UPGRADE_IMG = {
	goldPerKill = "rbxassetid://81440480051223", xpPerKill = "rbxassetid://134561647599677",
	altarCap = "rbxassetid://84591482962961", incubatorQueue = "rbxassetid://73510150874876",
	nestSpeed = "rbxassetid://78172534016695", offlineTime = "rbxassetid://94250034729028",
}

local function clear(cards)
	for _, c in cards do c:destroy() end
	table.clear(cards)
end

local function flash(panel, title: string, text: string)
	panel.Title.Text = text
	task.delay(1.5, function() panel.Title.Text = title end)
end

-- chances de um ovo (mostradas ANTES de comprar: regra de item aleatório pago).
-- Agrupa as espécies com a mesma chance: "Fire, Grass 22.2% · Water, Air... 11.1%"
function M.OddsText(tier: string): string
	local groups, order = {}, {}
	-- com a sorte de chocar do jogador (atributo Luck_hatchRarity, LuckService): o que aparece é o que vale
	local luck = game:GetService("Players").LocalPlayer:GetAttribute("Luck_hatchRarity")
	for _, e in Eggs.odds(tier, string.split(workspace:GetAttribute("BossElements") or "", ","), luck) do
		local pct = string.format("%.1f%%", e[2])
		if not groups[pct] then groups[pct] = {} table.insert(order, pct) end
		table.insert(groups[pct], (Species[e[1]].name:gsub(" Dragon", "")))
	end
	local parts = {}
	for _, pct in order do
		local names = groups[pct]
		table.insert(parts, table.concat(names, ", ") .. " " .. pct .. (if #names > 1 then " each" else ""))
	end
	return Eggs.tiers[tier].name .. ": " .. table.concat(parts, " · ")
end

-- linha comum a todo ovo: qualidade e shiny
-- boosted = ovo de elemento (chances de Eggs.boosted)
function M.TraitsText(boosted: boolean?): string
	local q = {}
	for _, e in Eggs.quality do
		local chance = if boosted then Eggs.boosted.quality[e.id] else e.chance
		table.insert(q, string.rep("★", e.stars) .. " " .. string.format("%g", chance * 100) .. "%")
	end
	local shiny = if boosted then Eggs.boosted.shinyChance else Eggs.shinyChance
	return "Quality: " .. table.concat(q, " · ") .. " · Shiny " .. string.format("%g", shiny * 100) .. "%"
end

function M.Init(_all) end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Shop")

	-- loja: ovos por ouro (1 clique compra; as chances ficam visíveis embaixo)
	local shop = hud.ShopPanel
	local shopWindow = Window.new(shop)
	for i, tier in Shop.eggOrder do
		Card.new(shop.Grid, { id = tier, name = Eggs.tiers[tier].name, image = Eggs.tiers[tier].image,
			price = Format(Shop.eggs[tier]) .. " gold", priceColor = GOLD, order = i, onClick = function()
				local ok, result = remote:InvokeServer("egg", tier)
				flash(shop, "SHOP", if ok then "Bought " .. result .. "!" else result)
			end })
	end
	local function shopOdds()
		local lines = {}
		for _, tier in Shop.eggOrder do table.insert(lines, M.OddsText(tier)) end
		table.insert(lines, M.TraitsText())
		shop.Odds.Text = table.concat(lines, "\n")
	end
	workspace:GetAttributeChangedSignal("BossElements"):Connect(shopOdds) -- tipo do boss muda as chances
	shopOdds()
	-- abre na barraca da ilha central (ProximityPrompt "EggShop"); afastou = fecha
	ProximityPromptService.PromptTriggered:Connect(function(prompt) if prompt.Name == "EggShop" then shopWindow:open() end end)
	ProximityPromptService.PromptHidden:Connect(function(prompt) if prompt.Name == "EggShop" then shopWindow:close() end end)
	shop.Close.Activated:Connect(function() shopWindow:close() end)

	-- upgrades: nível atual e preço do próximo (cards refeitos a cada compra); no máximo = faixa MAX
	local up = hud.UpgradesPanel
	local upWindow = Window.new(up)
	local cards = {}
	local refresh
	refresh = function()
		clear(cards)
		local state = remote:InvokeServer("get") -- { upgrades } (ou false se o servidor estiver ocupado)
		local levels = if typeof(state) == "table" then state.upgrades else {}
		local ids = {}
		for id in Upgrades do table.insert(ids, id) end
		local CAT = { dragons = 1, mobs = 2, economy = 3 } -- Dragões, Bichos, Economia
		table.sort(ids, function(a, b)
			local x, y = Upgrades[a], Upgrades[b]
			if x.cat ~= y.cat then return CAT[x.cat] < CAT[y.cat] end
			return x.order < y.order
		end)
		for order, id in ids do
			local def = Upgrades[id]
			local level = levels[id] or 0
			local max = level >= def.maxLevel
			local card = Card.new(up.Grid, { id = id, name = def.name .. "  Lv " .. level .. "/" .. def.maxLevel,
				image = UPGRADE_IMG[id], color = Color3.fromRGB(70, 60, 30), order = order, priceColor = GOLD,
				price = if max then "" else Format(Shop.upgradeCost(def, level)) .. " gold", onClick = function()
					local bought, result = remote:InvokeServer("upgrade", id)
					if bought then refresh() else flash(up, "UPGRADES", result) end
				end })
			card:setOwned(max, "MAX")
			table.insert(cards, card)
		end
	end
	hud.UpgradesButton.Activated:Connect(function()
		if upWindow:toggle() then refresh() end
	end)
	up.Close.Activated:Connect(function() upWindow:close() end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt) if prompt.Name == "UpgradesBench" then upWindow:open() refresh() end end)
	ProximityPromptService.PromptHidden:Connect(function(prompt) if prompt.Name == "UpgradesBench" then upWindow:close() end end)
end

return M
