-- Inventário: espelho do servidor (InventoryService). O client só mostra e pede.
-- Visual no editor: StarterGui.HUD.InventoryButton / InventoryPanel (List.ItemTemplate: Color, ItemName, Where)
-- e StarterGui.StarterPick (escolha do 1º dragão: Panel.Options.<species>).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared").Data
local Species = require(Shared.Species)
local Elements = require(Shared.Elements)
local Buildings = require(Shared.Buildings)
local Eggs = require(Shared.Eggs)
local Window = require(script.Parent.Parent.Classes.Window)

local player = Players.LocalPlayer
local M = {}
M.dragons = {} -- [uid] = { species, obtainedAt } (espelho)
M.eggs = {} -- [uid] = { tier, progress, incubator? } (espelho)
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

	local function rebuild()
		for _, c in panel.List:GetChildren() do
			if c:IsA("GuiButton") and c ~= template then c:Destroy() end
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
			item.LayoutOrder = 1000 -- ovos depois dos dragões
			item.ItemName.Text = tier.name
			item.Color.BackgroundColor3 = tier.color
			item.Where.Text = if egg.incubator then "Incubator" else "Free"
			item.Visible = true
			item.Parent = panel.List
		end
	end

	local function set(inv)
		M.dragons = inv.dragons or {}
		M.eggs = inv.eggs or {}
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
