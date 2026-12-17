-- "E" nos espaços do PRÓPRIO plot + menu de construção. Só mostra e pede: o servidor (BuildService) decide.
-- Visual no editor: StarterGui.BuildMenu (Panel: Title, List.ItemTemplate, Demolish, Close)
-- e o ProximityPrompt "Prompt" de cada placa em PlotTemplate.Slots (Altar1.., Breeding1..; atributo Kind).
-- O menu só lista as construções do tipo da placa. Em um ninho construído, lista os dragões do
-- inventário que servem nele (mesmo elemento) pra colocar/trocar/tirar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Buildings = require(ReplicatedStorage:WaitForChild("Shared").Data.Buildings)
local Species = require(ReplicatedStorage.Shared.Data.Species)
local Window = require(script.Parent.Parent.Classes.Window)

local player = Players.LocalPlayer
local M = {}
local gui, panel, list, template
local current -- nome da placa com o menu aberto
local Inventory -- InventoryController

local function remote()
	return ReplicatedStorage.Remotes.Build
end

local function flash(text: string)
	panel.Title.Text = text
	task.delay(1.5, function() panel.Title.Text = "Build" end)
end

local function request(action: string, slotName: string, id: string?): boolean
	local ok, err = remote():InvokeServer(action, slotName, id)
	if not ok then flash(err or "Error") end
	return ok
end

local function close()
	gui.Enabled = false
	current = nil
end

-- botão de dragão no menu do ninho (gerado na hora)
local function dragonItem(text: string, right: string, order: number, onClick)
	local item = template:Clone()
	item.Name = "Dragon"
	item:SetAttribute("Dynamic", true)
	item.ItemName.Text, item.Cost.Text, item.LayoutOrder, item.Visible = text, right, order, true
	if onClick then item.Activated:Connect(onClick) end
	item.Parent = list
end

local open
open = function(slot: BasePart)
	current = slot.Name
	local built = slot:GetAttribute("Building")
	local kind = slot:GetAttribute("Kind")
	for _, item in list:GetChildren() do
		if item:GetAttribute("Dynamic") then
			item:Destroy()
		elseif item:IsA("GuiButton") and item ~= template then
			item.Visible = built == nil and Buildings.list[item.Name].slot == kind
		end
	end
	local def = built and Buildings.list[built]
	if def and def.station == "nest" then -- dragões do inventário que servem neste ninho
		local here = slot:GetAttribute("DragonUid")
		local function assign(uid)
			return function()
				if request("assign", slot.Name, uid) then task.defer(open, slot) end
			end
		end
		local count = 0
		for uid, dragon in Inventory.dragons do
			local sp = Species[dragon.species]
			if not table.find(sp.elements, def.element) then continue end
			count += 1
			local state = if uid == here then "In this nest" elseif Inventory.WhereIs(uid) then "Move here" else "Place"
			dragonItem(sp.name, state, count, if uid == here then nil else assign(uid))
		end
		if here then dragonItem("Remove dragon", "", 100, assign(nil)) end
		if count == 0 then dragonItem("No " .. def.element .. " dragon", "", 0) end
	end
	panel.Demolish.Visible = built ~= nil
	panel.Title.Text = if built then Buildings.list[built].name else "Build"
	gui.Enabled = true
end

-- texto do "E" conforme o estado da placa (atributos vindos do servidor)
local function refresh(slot: BasePart, slots: Folder)
	local prompt = slot:FindFirstChild("Prompt")
	local kind = Buildings.kinds[slot:GetAttribute("Kind")]
	if not prompt or not kind then return end
	local unlockedCount = 0 -- liberadas DESTE tipo (grátis + compradas)
	for _, s in slots:GetChildren() do
		if s:GetAttribute("Kind") == slot:GetAttribute("Kind") and s:GetAttribute("Unlocked") then unlockedCount += 1 end
	end
	local nextCost = kind.costs[unlockedCount - kind.start + 1] -- preço sobe conforme já comprou
	local built = slot:GetAttribute("Building")
	if slot:GetAttribute("Unlocked") then
		prompt.Enabled = true
		prompt.ObjectText = if built then Buildings.list[built].name else "Empty slot"
		if built and Buildings.list[built].station == "nest" and not slot:GetAttribute("DragonUid") then
			prompt.ObjectText ..= " (no dragon)"
		end
		prompt.ActionText = if built then "Manage" else "Build"
	elseif nextCost then
		prompt.Enabled = true -- qualquer placa bloqueada pode ser liberada
		prompt.ObjectText = "Locked slot"
		prompt.ActionText = "Unlock (" .. nextCost .. " gold)"
	else
		prompt.Enabled = false
	end
end

local function bindPlot(plotIndex: number)
	local plot = workspace:WaitForChild("Plots"):WaitForChild("Plot" .. plotIndex)
	local slots = plot:WaitForChild("Slots")
	local function refreshAll()
		for _, slot in slots:GetChildren() do
			refresh(slot, slots)
		end
	end
	for _, slot in slots:GetChildren() do
		slot:GetAttributeChangedSignal("Unlocked"):Connect(refreshAll)
		slot:GetAttributeChangedSignal("Building"):Connect(refreshAll)
		slot:GetAttributeChangedSignal("DragonUid"):Connect(refreshAll)
		slot:WaitForChild("Prompt").Triggered:Connect(function()
			if slot:GetAttribute("Unlocked") then
				open(slot)
			else
				request("unlock", slot.Name)
			end
		end)
	end
	refreshAll()
end

function M.Init(all)
	Inventory = all.InventoryController
end

function M.Start()
	gui = player:WaitForChild("PlayerGui"):WaitForChild("BuildMenu", math.huge) -- chega quando o personagem nasce (sem aviso de espera)
	panel = gui.Panel
	Window.new(panel, { onClose = close })
	list = panel.List
	template = list.ItemTemplate

	-- um botão por construção do catálogo
	for id, def in Buildings.list do
		local item = template:Clone()
		item.Name = id
		item.LayoutOrder = def.order
		item.ItemName.Text = def.name
		item.Cost.Text = def.cost .. " gold"
		item.Visible = true
		item.Activated:Connect(function()
			if current and request("build", current, id) then close() end
		end)
		item.Parent = list
	end
	panel.Demolish.Activated:Connect(function()
		if current and request("demolish", current) then close() end
	end)
	panel.Close.Activated:Connect(close)

	local plotIndex = player:GetAttribute("PlotIndex")
	if plotIndex then
		bindPlot(plotIndex)
	else
		player:GetAttributeChangedSignal("PlotIndex"):Once(function()
			bindPlot(player:GetAttribute("PlotIndex"))
		end)
	end
end

return M
