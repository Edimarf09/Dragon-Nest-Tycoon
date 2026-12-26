-- Construções nas placas do plot (PlotTemplate.Slots: Altar1.., Breeding1..; atributo Kind = tipo).
-- Cada placa vira um objeto da classe do seu tipo (AltarSlot, BreedingSlot), filhas de Slot.
-- Catálogo/preços: Shared.Data.Buildings. Visual: ServerStorage.Buildings.<id> (editor).
-- Remote Build(action, slotName, id): "build" | "demolish" | "unlock" | "assign" (id = uid do dragão ou nil).
-- O servidor valida tudo. Save: buildings[slot] = { id, level, dragon = uid? }
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Buildings = require(ReplicatedStorage.Shared.Data.Buildings)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Classes = script.Parent.Parent.Classes

local SLOT_CLASS = { -- atributo Kind da placa → classe
	altar = require(Classes.AltarSlot),
	breeding = require(Classes.BreedingSlot),
}

local M = {}
local PlotService, EconomyService, QuestService, BreedService, Analytics
local slotsOf = {} -- [plot] = { [nome] = Slot }
local busy = {} -- [Player] = true enquanto processa (sem clique duplo)

-- grátis do começo (as N primeiras do tipo) ou comprada
local function isUnlocked(player: Player, slot): boolean
	return slot.order <= Buildings.kinds[slot.kind].start or PlayerData.Get(player, "unlocked." .. slot.name) == true
end

-- quantas placas desse tipo o player já comprou (define o preço da próxima)
local function bought(player: Player, plot, kind: string): number
	local n = 0
	for _, slot in slotsOf[plot] do
		if slot.kind == kind and PlayerData.Get(player, "unlocked." .. slot.name) then n += 1 end
	end
	return n
end

-- espelha o save do player no plot (ao pegar o plot)
local function load(player: Player, plot)
	local slots = {}
	slotsOf[plot] = slots
	local saved = PlayerData.Get(player, "buildings")
	for _, part in plot.model.Slots:GetChildren() do
		local class = SLOT_CLASS[part:GetAttribute("Kind")]
		if not class then continue end
		local slot = class.new(part, plot)
		slots[slot.name] = slot
		slot:setUnlocked(isUnlocked(player, slot))
		local b = saved[slot.name]
		if b and not slot:accepts(b.id) then -- save velho/inválido: sem isso a placa fica "ocupada" e vazia
			PlayerData.Remove(player, "buildings." .. slot.name)
			b = nil
		end
		slot:place(b and b.id)
		local dragon = b and b.dragon and PlayerData.Get(player, "dragons." .. b.dragon)
		if dragon and slot:acceptsDragon(dragon.species) then slot:setDragon(b.dragon, dragon.species) end
	end
end

local function clear(_player: Player, plot)
	for _, slot in slotsOf[plot] or {} do
		slot:place(nil)
		slot:setUnlocked(nil)
	end
	slotsOf[plot] = nil
end

local actions = {}

function actions.build(player, slot, id)
	if not slot:accepts(id) then return false, "can't build that here" end
	local def = Buildings.list[id]
	if not isUnlocked(player, slot) then return false, "slot locked" end
	if PlayerData.Get(player, "buildings." .. slot.name) then return false, "slot taken" end
	if not EconomyService.Spend(player, def.cost, "build_" .. id) then return false, "not enough gold" end
	Analytics.Mark(player, "firstBuild")
	PlayerData.Set(player, "buildings." .. slot.name, { id = id, level = 1 })
	-- XP cheio só na 1ª vez de cada tipo (demolir e reconstruir não vira fábrica de XP)
	local first = not PlayerData.Get(player, "builtOnce." .. id)
	PlayerData.Set(player, "builtOnce." .. id, true)
	EconomyService.Earn(player, "xp", if first then def.xp else def.xp * Buildings.repeatXp)
	QuestService.Track(player, "builds", 1)
	slot:place(id, true)
	return true
end

function actions.demolish(player, slot)
	local b = PlayerData.Get(player, "buildings." .. slot.name)
	if not b then return false, "nothing to demolish" end
	if slot.part:GetAttribute("Only") then return false, "can't demolish" end -- vaga fixa (ilha): não desfaz
	if PlayerData.Get(player, "breeding." .. slot.name) then return false, "Soul Bond in progress" end
	if slot.kind == "altar" then -- o último ninho fica: sem tropa = sem ouro pra construir outro (travaria o jogo)
		local nests = 0
		for _, other in slotsOf[slot.plot] do
			if other.kind == "altar" and PlayerData.Get(player, "buildings." .. other.name) then nests += 1 end
		end
		if nests <= 1 then return false, "you need at least one nest" end
	end
	PlayerData.Remove(player, "buildings." .. slot.name)
	PlayerData.Increment(player, "gold", math.floor(Buildings.list[b.id].cost * Buildings.demolishRefund))
	slot:place(nil)
	return true
end

-- põe/troca/tira o dragão de uma construção. O mesmo dragão sai de onde estava antes.
function actions.assign(player, slot, uid)
	local b = PlayerData.Get(player, "buildings." .. slot.name)
	if not b then return false, "nothing built" end
	if uid then
		local dragon = PlayerData.Get(player, "dragons." .. uid)
		if not dragon then return false, "no such dragon" end
		if not slot:acceptsDragon(dragon.species) then return false, "wrong element" end
		if BreedService.IsBusy(player, uid) then return false, "dragon is in a Soul Bond" end
		for _, other in slotsOf[slot.plot] do
			if other ~= slot and other.dragon == uid then
				PlayerData.Set(player, "buildings." .. other.name .. ".dragon", nil)
				other:setDragon(nil)
			end
		end
		PlayerData.Set(player, "buildings." .. slot.name .. ".dragon", uid)
		slot:setDragon(uid, dragon.species)
	else
		PlayerData.Set(player, "buildings." .. slot.name .. ".dragon", nil)
		slot:setDragon(nil)
	end
	return true
end

function actions.unlock(player, slot)
	if isUnlocked(player, slot) then return false, "already unlocked" end
	local cost = Buildings.kinds[slot.kind].costs[bought(player, slot.plot, slot.kind) + 1]
	if not cost then return false, "no more slots" end
	if not EconomyService.Spend(player, cost, "unlock_" .. slot.kind) then return false, "not enough gold" end
	PlayerData.Set(player, "unlocked." .. slot.name, true)
	slot:setUnlocked(true)
	return true
end

-- pra outros serviços (BreedService): pôr/tirar dragão sem passar pelo remote
function M.Assign(player: Player, slot, uid: string?)
	return actions.assign(player, slot, uid)
end

-- placa (do plot do player) onde esse dragão está trabalhando, ou nil
function M.WhereIs(player: Player, uid: string)
	local plot = PlotService.GetPlot(player)
	for _, slot in plot and slotsOf[plot] or {} do
		if slot.dragon == uid then return slot end
	end
	return nil
end

-- placa do plot do player (pra outros serviços, ex.: HatchService)
function M.GetSlot(player: Player, slotName: string)
	local plot = PlotService.GetPlot(player)
	return plot and slotsOf[plot] and slotsOf[plot][slotName]
end

-- 1º dragão: o ninho do elemento dele já vem construído (grátis) na 1ª placa livre do altar, com ele dentro
function M.GiveStarterNest(player: Player, species: string, uid: string)
	local plot = PlotService.GetPlot(player)
	local slots = plot and slotsOf[plot]
	if not slots then return end
	local id = species .. "Nest" -- fire → fireNest (Shared.Data.Buildings)
	local best
	for _, slot in slots do
		if slot.kind == "altar" and slot:accepts(id) and isUnlocked(player, slot)
			and not PlayerData.Get(player, "buildings." .. slot.name)
			and (not best or slot.order < best.order) then
			best = slot
		end
	end
	if not best then return end
	PlayerData.Set(player, "buildings." .. best.name, { id = id, level = 1, dragon = uid })
	best:place(id)
	best:setDragon(uid, species)
end

function M.Init(all)
	PlotService = all.PlotService
	EconomyService = all.EconomyService
	QuestService = all.QuestService
	BreedService = all.BreedService
	Analytics = all.Analytics

	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Build"
	remote.Parent = remotes
	remote.OnServerInvoke = function(player, action, slotName, id)
		-- nunca confiar no client: tipos, dono do plot, placa existente
		if typeof(action) ~= "string" or not actions[action] or typeof(slotName) ~= "string" then return false, "bad request" end
		if id ~= nil and typeof(id) ~= "string" then return false, "bad request" end
		if busy[player] or not PlayerData.IsLoaded(player) then return false, "busy" end
		local plot = PlotService.GetPlot(player)
		local slot = plot and slotsOf[plot] and slotsOf[plot][slotName]
		if not slot then return false, "invalid slot" end
		busy[player] = true
		local ok, err = actions[action](player, slot, id)
		busy[player] = nil
		return ok, err
	end
end

function M.Start()
	PlotService.OnClaimed(load)
	PlotService.OnReleased(clear)
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)
end

return M
