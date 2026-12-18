-- "E" nos espaços do PRÓPRIO plot + menu de construção. Só mostra e pede: o servidor (BuildService) decide.
-- Visual no editor: StarterGui.BuildMenu (Panel: Title, List.ItemTemplate, Demolish, Close)
-- e o ProximityPrompt "Prompt" de cada placa em PlotTemplate.Slots (Altar1.., Breeding1..; atributo Kind).
-- O menu só lista as construções do tipo da placa. Em um ninho construído, lista os dragões do
-- inventário que servem nele (mesmo elemento) pra colocar/trocar/tirar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Buildings = require(ReplicatedStorage:WaitForChild("Shared").Data.Buildings)
local Species = require(ReplicatedStorage.Shared.Data.Species)
local Eggs = require(ReplicatedStorage.Shared.Data.Eggs)
local Premium = require(ReplicatedStorage.Shared.Data.Premium)
local Config = require(ReplicatedStorage.Shared.Config)
local Window = require(script.Parent.Parent.Classes.Window)

local player = Players.LocalPlayer
local M = {}
local gui, panel, list, template
local current -- nome da placa com o menu aberto
local currentPart -- a placa em si
local Inventory -- InventoryController
local Premium_ -- PremiumController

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
	current, currentPart = slot.Name, slot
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
			dragonItem(Inventory.Label(dragon), state, count, if uid == here then nil else assign(uid))
		end
		if here then dragonItem("Remove dragon", "", 100, assign(nil)) end
		if count == 0 then dragonItem("No " .. def.element .. " dragon", "", 0) end
	elseif built == "incubator" then -- fila da incubadora + ovos livres do inventário
		local function act(action, uid)
			return function()
				local ok, err = ReplicatedStorage.Remotes.Hatch:InvokeServer(action, slot.Name, uid)
				if not ok then flash(err or "Error") else task.defer(open, slot) end
			end
		end
		local queue = string.split(slot:GetAttribute("EggQueue") or "", ",")
		local hatching = slot:GetAttribute("HatchSlots") or 1 -- os N primeiros chocam ao mesmo tempo
		for i, uid in queue do
			local egg = Inventory.eggs[uid]
			if not egg then continue end
			local name = Eggs.tiers[egg.tier].name
			if i > hatching then
				dragonItem(name, "Queued #" .. (i - hatching) .. " · take out", i * 2, act("take", uid))
				continue
			end
			local left = egg.startedAt and egg.startedAt + Eggs.tiers[egg.tier].hatch - egg.progress - workspace:GetServerTimeNow()
			local time = if left then string.format("%d:%02d", math.max(left, 0) // 60, math.max(left, 0) % 60) else ""
			dragonItem(name, "Hatching " .. time .. " · take out", i * 2, act("take", uid))
			local key = Premium.rushKey(egg.tier) -- item de Robux "chocar agora": a pessoa escolhe o ovo
			local have = Inventory.items[key] or 0
			if have > 0 then
				dragonItem("↳ Use Hatch now", "x" .. have, i * 2 + 1, act("rush", uid))
			elseif Config.premiumShop then -- não tem: compra (cai no inventário e a linha vira "Use")
				dragonItem("↳ Hatch now", "R$ " .. Premium.products[key].robux, i * 2 + 1, function()
					local ok, err = Premium_.Buy(key)
					if not ok then flash(err or "Error") end
				end)
			end
		end
		local free = 0
		for uid, egg in Inventory.eggs do
			if egg.incubator then continue end
			free += 1
			local name = Eggs.tiers[egg.tier].name
			dragonItem(name, "Hatch now", 100 + free * 2, act("hatch", uid))
			if queue[1] ~= "" then dragonItem(name, "Add to queue", 101 + free * 2, act("queue", uid)) end
		end
		if free == 0 and queue[1] == "" then dragonItem("No eggs", "", 0) end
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
	Premium_ = all.PremiumController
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
	Inventory.OnChanged(function() -- chegou ovo/dragão (ou chocou): atualiza o menu aberto
		if current and gui.Enabled then open(currentPart) end
	end)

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
