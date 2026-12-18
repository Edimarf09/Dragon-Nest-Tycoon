-- Loja em ouro (ovos) e Upgrades: cada uma com seu botão e sua janela (não misturar pra não confundir).
-- Visual no editor: HUD.ShopButton/ShopPanel e HUD.UpgradesButton/UpgradesPanel
-- (mesmo esqueleto do InventoryPanel: Title, List.ItemTemplate com Color/ItemName/Where, Close).
-- Clicar na linha = comprar. O servidor (ShopService) valida e cobra.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared").Data
local Shop = require(Shared.Shop)
local Upgrades = require(Shared.Upgrades)
local Eggs = require(Shared.Eggs)
local Species = require(Shared.Species)
local Window = require(script.Parent.Parent.Classes.Window)

local player = Players.LocalPlayer
local M = {}

local function row(panel, order: number, color: Color3, name: string, right: string, onClick)
	local item = panel.List.ItemTemplate:Clone()
	item.Name = "Row"
	item.LayoutOrder = order
	item.Color.BackgroundColor3 = color
	item.ItemName.Text = name
	item.Where.Text = right
	item.Visible = true
	if onClick then item.Activated:Connect(onClick) end
	item.Parent = panel.List
end

local function clear(panel)
	for _, c in panel.List:GetChildren() do
		if c.Name == "Row" then c:Destroy() end
	end
end

local function flash(panel, title: string, text: string)
	panel.Title.Text = text
	task.delay(1.5, function() panel.Title.Text = title end)
end

-- chances de um ovo (mostradas ANTES de comprar: regra de item aleatório pago).
-- Agrupa as espécies com a mesma chance: "Fire, Grass 22.2% · Water, Air... 11.1%"
function M.OddsText(tier: string): string
	local groups, order = {}, {}
	for _, e in Eggs.odds(tier, string.split(workspace:GetAttribute("BossElements") or "", ",")) do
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
function M.TraitsText(): string
	local q = {}
	for _, e in Eggs.quality do table.insert(q, string.rep("★", e.stars) .. " " .. string.format("%g", e.chance * 100) .. "%") end
	return "Quality: " .. table.concat(q, " · ") .. " · Shiny " .. string.format("%g", Eggs.shinyChance * 100) .. "%"
end

function M.Init(_all) end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Shop")

	-- loja: ovos por ouro
	local shop = hud.ShopPanel
	local shopWindow = Window.new(shop)
	for i, tier in Shop.eggOrder do
		row(shop, i, Eggs.tiers[tier].color, Eggs.tiers[tier].name, Shop.eggs[tier] .. " gold", function()
			local ok, result = remote:InvokeServer("egg", tier)
			flash(shop, "SHOP", if ok then "Bought " .. result .. "!" else result)
		end)
	end
	local function shopOdds()
		local lines = {}
		for _, tier in Shop.eggOrder do table.insert(lines, M.OddsText(tier)) end
		table.insert(lines, M.TraitsText())
		shop.Odds.Text = table.concat(lines, "\n")
	end
	workspace:GetAttributeChangedSignal("BossElements"):Connect(shopOdds) -- tipo do boss muda as chances
	shopOdds()
	hud.ShopButton.Activated:Connect(function() shopWindow:toggle() end)
	shop.Close.Activated:Connect(function() shopWindow:close() end)

	-- upgrades: nível atual e preço do próximo (lista refeita a cada compra)
	local up = hud.UpgradesPanel
	local upWindow = Window.new(up)
	local refresh
	refresh = function()
		clear(up)
		local state = remote:InvokeServer("get") -- { upgrades } (ou false se o servidor estiver ocupado)
		local levels = if typeof(state) == "table" then state.upgrades else {}
		local ids = {}
		for id, def in Upgrades do
			if not def.robux then table.insert(ids, id) end -- os de Robux ficam na loja premium
		end
		table.sort(ids, function(a, b) return Upgrades[a].name < Upgrades[b].name end) -- ordem fixa
		for order, id in ids do
			local def = Upgrades[id]
			local level = levels[id] or 0
			local right = if level >= def.maxLevel then "MAX" else Shop.upgradeCost(def, level) .. " gold"
			row(up, order, Color3.fromRGB(255, 205, 40), def.name .. "  Lv " .. level .. "/" .. def.maxLevel, right, function()
				local bought, result = remote:InvokeServer("upgrade", id)
				if bought then refresh() else flash(up, "UPGRADES", result) end
			end)
		end
	end
	hud.UpgradesButton.Activated:Connect(function()
		if upWindow:toggle() then refresh() end
	end)
	up.Close.Activated:Connect(function() upWindow:close() end)
end

return M
