-- Inventário: espelho do servidor (InventoryService). O client só mostra e pede.
-- Visual no editor: StarterGui.HUD.InventoryButton / InventoryPanel (Tabs.Dragons/Items/Boosts/Passes, List.ItemTemplate: Color, ItemName, Where)
-- e StarterGui.StarterPick (escolha do 1º dragão: Panel.Options.<species>).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared").Data
local Species = require(Shared.Species)
local Elements = require(Shared.Elements)
local Buildings = require(Shared.Buildings)
local Eggs = require(Shared.Eggs)
local Premium = require(Shared.Premium)
local Window = require(script.Parent.Parent.Classes.Window)
local Card = require(script.Parent.Parent.Classes.Card)

local player = Players.LocalPlayer
local M = {}
M.dragons = {} -- [uid] = { species, obtainedAt } (espelho)
M.eggs = {} -- [uid] = { tier, progress, incubator? } (espelho)
M.items = {} -- [chave] = quantidade: itens de Robux (espelho)
local listeners = {}

function M.OnChanged(fn)
	table.insert(listeners, fn)
end

-- placa do próprio plot onde o dragão está (ou nil)
function M.WhereIs(uid: string): BasePart?
	local index = player:GetAttribute("PlotIndex")
	local plot = index and workspace.Plots:FindFirstChild("Plot" .. index)
	for _, slot in plot and plot.Slots:GetChildren() or {} do
		if slot:GetAttribute("DragonUid") == uid then return slot end
	end
	return nil
end

-- nome do ovo na lista: ovo comprado com Robux vem com 💎 (e fica num grupo separado)
function M.EggLabel(egg): string
	return (if egg.source == "robux" then "💎 " else "") .. Eggs.label(egg)
end

-- nome pra mostrar: "Fire Dragon ★★ ✨" (estrelas = qualidade, ✨ = shiny)
function M.Label(dragon): string
	return Species[dragon.species].name .. " " .. string.rep("★", Eggs.stars(dragon)) .. (if dragon.shiny then " ✨" else "")
end

function M.Init(_all) end

function M.Start()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local remote = remotes:WaitForChild("Inventory")
	local gui = player:WaitForChild("PlayerGui")
	local hud = gui:WaitForChild("HUD", math.huge)
	local panel = hud.InventoryPanel
	local template = panel.List.ItemTemplate
	local window = Window.new(panel)
	local tab = "Dragons"
	local pickElement

	-- ovo de elemento: escolhe o elemento (17 cards com o ícone) → vira ovo daquele dragão
	local picker = gui:WaitForChild("ConfirmGui").ElementPicker
	local pickerWindow = Window.new(picker)
	local pickerCards = {}
	picker.Close.Activated:Connect(function() pickerWindow:close() end)
	pickElement = function(key)
		for _, c in pickerCards do c:destroy() end
		table.clear(pickerCards)
		for i, element in Elements.list do
			local sp = Species[element]
			if not sp then continue end
			local card = Card.new(picker.Grid, { id = element, name = sp.name:gsub(" Dragon", ""), order = i,
				price = Eggs.tiers[sp.rarity].name:gsub(" Egg", ""), onClick = function()
					local ok, err = remote:InvokeServer("use", key, element)
					pickerWindow:close()
					if not ok then panel.Title.Text = err or "Error" task.delay(1.5, function() panel.Title.Text = "INVENTORY" end) end
				end })
			Elements.icon(card.frame.Button.Icon, element)
			table.insert(pickerCards, card)
		end
		pickerWindow:open()
	end

	local function rebuild()
		for _, c in panel.List:GetChildren() do
			if c:IsA("GuiButton") and c ~= template then c:Destroy() end
		end
		for _, b in panel.Tabs:GetChildren() do
			if b:IsA("GuiButton") then b.BackgroundTransparency = if b.Name == tab then 0 else 0.6 end
		end
		if tab ~= "Dragons" then -- abas de Robux: Items (aplicáveis), Boosts (ativa por tempo), Passes (permanentes)
			local rows = {} -- { nome, direita, ordem, ao clicar }
			if tab == "Passes" then
				local state = ReplicatedStorage.Remotes.Premium:InvokeServer("get")
				for key in typeof(state) == "table" and state.owned or {} do
					local def = Premium.passes[key]
					if not def.includes then table.insert(rows, { def.name, "Active", def.order }) end
				end
			else
				for key, n in M.items do
					local def = Premium.products[key]
					if n < 1 or (tab == "Boosts") ~= (def.boost ~= nil) then continue end
					local use = if def.boost then function()
						local ok, err = remote:InvokeServer("use", key)
						if not ok then panel.Title.Text = err or "Error" task.delay(1.5, function() panel.Title.Text = "INVENTORY" end) end
					end elseif def.eggPick then function() pickElement(key) end else nil
					table.insert(rows, { def.name, (if use then "Use · x" else "x") .. n, def.order, use })
				end
			end
			if #rows == 0 then table.insert(rows, { "Nothing here yet", "", 0 }) end
			for _, r in rows do
				local item = template:Clone()
				item.Name = "Row"
				item.ItemName.Text, item.Where.Text, item.LayoutOrder = r[1], r[2], r[3]
				item.Color.BackgroundColor3 = Color3.fromRGB(80, 200, 255)
				if r[4] then item.Activated:Connect(r[4]) end
				item.Visible = true
				item.Parent = panel.List
			end
			return
		end
		for uid, dragon in M.dragons do
			local sp = Species[dragon.species]
			local item = template:Clone()
			item.Name = uid
			item.ItemName.Text = M.Label(dragon)
			item.Color.BackgroundColor3 = Elements.color(sp.elements[1])
			local slot = M.WhereIs(uid)
			item.Where.Text = if slot then Buildings.list[slot:GetAttribute("Building")].name else "Free"
			item.Visible = true
			item.Parent = panel.List
		end
		for uid, egg in M.eggs do
			local tier = Eggs.tiers[egg.tier]
			local item = template:Clone()
			item.Name = uid
			item.LayoutOrder = if egg.source == "robux" then 2000 else 1000 -- ovos depois dos dragões; os de Robux por último
			item.ItemName.Text = M.EggLabel(egg)
			item.Color.BackgroundColor3 = if egg.species then Elements.color(egg.species) else tier.color
			item.Where.Text = if egg.incubator then "Incubator" else "Free"
			item.Visible = true
			item.Parent = panel.List
		end
	end

	local function set(inv)
		M.dragons = inv.dragons or {}
		M.eggs = inv.eggs or {}
		M.items = inv.items or {}
		if panel.Visible then rebuild() end
		for _, fn in listeners do task.spawn(fn) end
	end
	remotes:WaitForChild("InventoryChanged").OnClientEvent:Connect(set)
	local first
	repeat -- o servidor pode ainda estar carregando o save
		first = remote:InvokeServer("get")
		if first == nil then task.wait(1) end
	until first ~= nil
	set(first)

	function M.Toggle()
		if window:toggle() then rebuild() end
	end
	hud.InventoryButton.Activated:Connect(M.Toggle)
	for _, b in panel.Tabs:GetChildren() do
		if b:IsA("GuiButton") then b.Activated:Connect(function() tab = b.Name rebuild() end) end
	end
	panel.Close.Activated:Connect(function()
		panel.Visible = false
	end)

	-- 1º dragão: sem nenhum dragão → escolhe um dos 4 comuns
	if next(M.dragons) == nil and next(M.eggs) == nil then
		local pick = gui:WaitForChild("StarterPick", math.huge)
		Window.new(pick.Panel, { onClose = function() end }) -- obrigatório escolher: o B não fecha
		pick.Enabled = true
		for _, b in pick.Panel.Options:GetChildren() do
			if not b:IsA("GuiButton") then continue end
			b.Activated:Connect(function()
				if remote:InvokeServer("starter", b.Name) then pick.Enabled = false end
			end)
		end
	end
end

return M
