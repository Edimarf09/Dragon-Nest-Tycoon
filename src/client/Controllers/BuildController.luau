-- "E" nos espaços do PRÓPRIO plot + menu de construção. Só mostra e pede: o servidor (BuildService) decide.
-- Visual no editor: StarterGui.BuildMenu (Panel: Title, List.ItemTemplate, Demolish, Close)
-- e o ProximityPrompt "Prompt" de cada placa em PlotTemplate.Slots (Altar1.., Breeding1..; atributo Kind),
-- num Attachment da vaga, na frente da placa de madeira (Slot > PromptPoint > Prompt; Slot > Sign = só visual).
-- O menu só lista as construções do tipo da placa. Em um ninho construído, lista os dragões do
-- inventário que servem nele (mesmo elemento) pra colocar/trocar/tirar.
local Players = game:GetService("Players")
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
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
local picks = {} -- cruzamento: uids escolhidos (até 2)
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

-- texto de tempo "m:ss"
local function clock(s: number): string
	s = math.max(math.floor(s), 0)
	return string.format("%d:%02d", s // 60, s % 60)
end

-- Breeding Nest: escolhe 2 dragões → vê chances/custo → cruza.
-- Cruzando: tempo + chances (o sorteio é no fim) + usar/comprar Lucky Breed, Breed now e o pacote.
local function breedMenu(slot: BasePart)
	local function call(action, ...)
		local ok, err = ReplicatedStorage.Remotes.Breed:InvokeServer(action, slot.Name, ...)
		if not ok then flash(err or "Error") else table.clear(picks) task.defer(open, slot) end
	end
	local function useOrBuy(key, label, order, action)
		local have = Inventory.items[key] or 0
		if have > 0 then
			dragonItem("↳ Use " .. label, "x" .. have, order, function() call(action) end)
		elseif Config.premiumShop and not (Premium.products[key].randomItem and Premium_.restricted ~= false) then
			dragonItem("↳ " .. label, Premium_.PriceText(key), order, function()
				local ok, err = Premium_.Buy(key)
				if not ok then flash(err or "Error") end
			end)
		end
	end
	local ends = slot:GetAttribute("BreedEnds")
	if ends then
		local a, b = Inventory.dragons[slot:GetAttribute("BreedA")], Inventory.dragons[slot:GetAttribute("BreedB")]
		local lucky = slot:GetAttribute("BreedLucky")
		dragonItem((a and Inventory.Label(a) or "?") .. " + " .. (b and Inventory.Label(b) or "?"), "Bonding " .. clock(ends - workspace:GetServerTimeNow()), 1)
		local ok, odds = ReplicatedStorage.Remotes.Breed:InvokeServer("odds", slot.Name)
		for i, e in ok and odds or {} do
			dragonItem("   " .. Species[e[1]].name, string.format("%.1f%%", e[2] * 100), 1 + i)
		end
		if lucky then
			dragonItem("🍀 Lucky Bond active (x2 special)", "", 40)
		else
			useOrBuy("luckyBreed", "Lucky Bond (x2 special)", 40, "lucky")
		end
		useOrBuy("breedNow", "Bond now", 41, "rush")
		if not lucky and (Inventory.items.luckyBreed or 0) == 0 and (Inventory.items.breedNow or 0) == 0 then
			useOrBuy("breedLuckyBundle", "Bond now + Lucky", 42) -- só compra (vira os 2 itens acima)
		end
		return
	end
	if #picks == 2 then -- chances que o servidor vai usar
		local ok, odds, cost, time = ReplicatedStorage.Remotes.Breed:InvokeServer("odds", slot.Name, picks[1], picks[2])
		if not ok then table.clear(picks) return breedMenu(slot) end
		dragonItem(Inventory.Label(Inventory.dragons[picks[1]]) .. " + " .. Inventory.Label(Inventory.dragons[picks[2]]), "Change", 1, function()
			table.clear(picks) open(slot)
		end)
		for i, e in odds do
			dragonItem("   " .. Species[e[1]].name, string.format("%.1f%%", e[2] * 100), 1 + i)
		end
		dragonItem("Start Soul Bond", Format(cost) .. " gold · " .. clock(time), 51, function()
			call("start", picks[1], picks[2])
		end)
		return
	end
	-- lista de dragões: o que está num ninho avisa antes de sair de lá
	local count = 0
	for uid, dragon in Inventory.dragons do
		if uid == picks[1] then continue end
		count += 1
		local busy = false -- já cruzando em algum Breeding Nest
		for _, s in slot.Parent:GetChildren() do
			if s:GetAttribute("BreedA") == uid or s:GetAttribute("BreedB") == uid then busy = true end
		end
		local nest = not busy and Inventory.WhereIs(uid)
		local nestName = nest and Buildings.list[nest:GetAttribute("Building")].name
		local function pick()
			table.insert(picks, uid)
			open(slot)
		end
		dragonItem(Inventory.Label(dragon), if busy then "Bonding" elseif nestName then "Working in " .. nestName else "Pick",
			count, if busy then nil elseif nestName then function()
				Premium_.Ask("Move this dragon?", Inventory.Label(dragon) .. " is working in the " .. nestName
					.. ". If it joins a Soul Bond, the " .. nestName .. " will stop until it comes back. It comes back by itself when the egg is ready. Continue?", "YES", pick)
			end else pick)
	end
	if count == 0 then dragonItem("Not enough dragons", "", 0) end
	panel.Title.Text = if picks[1] then "Pick the 2nd dragon" else "Pick 2 dragons"
end

open = function(slot: BasePart)
	if current ~= slot.Name then table.clear(picks) end
	current, currentPart = slot.Name, slot
	local built = slot:GetAttribute("Building")
	local kind = slot:GetAttribute("Kind")
	for _, item in list:GetChildren() do
		if item:GetAttribute("Dynamic") then
			item:Destroy()
		elseif item:IsA("GuiButton") and item ~= template then
			item.Visible = built == nil and Buildings.list[item.Name].slot == kind
				and (slot:GetAttribute("Only") == nil or slot:GetAttribute("Only") == item.Name) -- vaga fixa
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
			local name = Inventory.EggLabel(egg)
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
				dragonItem("↳ Hatch now", Premium_.PriceText(key), i * 2 + 1, function()
					local ok, err = Premium_.Buy(key)
					if not ok then flash(err or "Error") end
				end)
			end
		end
		local free = 0
		for uid, egg in Inventory.eggs do
			if egg.incubator then continue end
			free += 1
			local name = Inventory.EggLabel(egg)
			dragonItem(name, "Hatch now", 100 + free * 2, act("hatch", uid))
			if queue[1] ~= "" then dragonItem(name, "Add to queue", 101 + free * 2, act("queue", uid)) end
		end
		if free == 0 and queue[1] == "" then dragonItem("No eggs", "", 0) end
	end
	panel.Demolish.Visible = built ~= nil and slot:GetAttribute("Only") == nil -- vaga fixa (ilha) não demole
	panel.Title.Text = if built then Buildings.list[built].name else "Build"
	if built == "breedingNest" then breedMenu(slot) end
	gui.Enabled = true
end

-- texto do "E" conforme o estado da placa (atributos vindos do servidor)
local function refresh(slot: BasePart, slots: Folder)
	local prompt = slot:FindFirstChild("Prompt", true)
	local kind = Buildings.kinds[slot:GetAttribute("Kind")]
	if not prompt or not kind then return end
	local unlockedCount = 0 -- liberadas DESTE tipo (grátis + compradas)
	for _, s in slots:GetChildren() do
		if s:GetAttribute("Kind") == slot:GetAttribute("Kind") and s:GetAttribute("Unlocked") then unlockedCount += 1 end
	end
	local nextCost = kind.costs[unlockedCount - kind.start + 1] -- preço sobe conforme já comprou
	local built = slot:GetAttribute("Building")
	local only = Buildings.list[slot:GetAttribute("Only")] -- vaga fixa: já sabe o que vai nela e quanto custa
	local title = if only then only.name else "Dragon Nest"
	local sign -- texto da placa de madeira (pode chegar depois no streaming: DescendantAdded chama de novo)
	if slot:GetAttribute("Unlocked") then
		prompt.Enabled = true
		prompt.ObjectText = if built then Buildings.list[built].name elseif only then only.name else "Empty slot"
		if built and Buildings.list[built].station == "nest" and not slot:GetAttribute("DragonUid") then
			prompt.ObjectText ..= " (no dragon)"
		end
		prompt.ActionText = if built then "Manage" elseif only then "Build (" .. Format(only.cost) .. " gold)" else "Build"
		prompt.HoldDuration = if only and not built then 1 else 0 -- vaga fixa: segura o E e já compra (sem tela)
		sign = if built then Buildings.list[built].name elseif only then title .. "\n" .. Format(only.cost) .. " gold" else title
	elseif nextCost then
		prompt.Enabled = true -- qualquer placa bloqueada pode ser liberada
		prompt.ObjectText = "Locked slot"
		prompt.ActionText = "Unlock (" .. Format(nextCost) .. " gold)"
		prompt.HoldDuration = 0
		sign = title .. "\nUnlock: " .. Format(nextCost) .. " gold"
	else
		prompt.Enabled = false
		sign = title
	end
	local board = slot:FindFirstChild("Sign", true) -- direto na vaga (ilha intermediária) ou no monte de pedras (Decor)
	local label = board and board:FindFirstChild("TextLabel", true)
	if label then label.Text = sign end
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
		slot.DescendantAdded:Connect(function(d) if d:IsA("TextLabel") then refresh(slot, slots) end end) -- placa chegou
		local prompt = slot:FindFirstChild("Prompt", true) or slot:WaitForChild("Prompt")
		prompt.Triggered:Connect(function()
			local only = slot:GetAttribute("Only")
			if slot:GetAttribute("Unlocked") and only and not slot:GetAttribute("Building") then
				request("build", slot.Name, only) -- vaga fixa: o nome e o preço já estão na placa
			elseif slot:GetAttribute("Unlocked") then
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
		item.Cost.Text = Format(def.cost) .. " gold"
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
