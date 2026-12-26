-- Cruzamento no Breeding Nest (placa breeding). Regras e chances: Shared.Data.Breeding.
-- Save: breeding[placa] = { a, b, fromA?, fromB?, startedAt, duration, lucky? }
--   O filhote só é sorteado NO FIM: Lucky Breed (e o upgrade de sorte) usados durante a espera valem.
--   Os pais ficam OCUPADOS (não somem). Se estavam num ninho, saem dele (o client avisa antes) e voltam
--   sozinhos no fim, se o ninho ainda estiver vazio. O timer é real (conta offline).
-- Fim: vira um OVO com a espécie já sorteada (vai pro inventário → incubadora). Qualidade/shiny saem ao chocar.
-- Remote Breed(action, placa, ...): "odds"(a?, b?) → chances, custo, tempo (sem a/b: do cruzamento em andamento)
--   | "start"(a, b) | "lucky" (gasta Lucky Breed no que está cruzando) | "rush" (gasta Breed now)
-- Pro client: placa.BreedA/BreedB = uids ocupados, placa.BreedEnds, placa.BreedLucky; modelo CycleStart/CycleTime (barra).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared.Data
local Breeding = require(Shared.Breeding)
local Species = require(Shared.Species)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}
local BuildService, EconomyService, HatchService, PlotService, Analytics, LuckService
local notify

-- o dragão está cruzando? (BuildService não deixa pôr num ninho)
function M.IsBusy(player: Player, uid: string): boolean
	for _, b in PlayerData.Get(player, "breeding") do
		if b.a == uid or b.b == uid then return true end
	end
	return false
end

-- sorte: upgrade de ouro (+10% no máx.) × item Lucky Breed
local function luck(player, lucky: boolean?): number
	return LuckService.Get(player, "breed") * (if lucky then Breeding.luckyBreed else 1) -- upgrade + passe + poção + servidor
end

-- ilha de breeding: Working (animação), espécies dos 2 pais nos ninhos (o client desenha o dragão em
-- Root.DragonPointL/R: BreedDragonsController) e o ovo no cesto (pasta Egg), da cor da raridade mais alta dos pais
-- (o filhote só é sorteado no fim). Ovo: ServerStorage.WhiteEggs.SoulBondEggWhite, pivô no fundo.
local function showCouple(player, model: Model, b)
	local da = b and PlayerData.Get(player, "dragons." .. b.a)
	local db = b and PlayerData.Get(player, "dragons." .. b.b)
	model:SetAttribute("Working", b ~= nil)
	model:SetAttribute("DragonL", da and da.species)
	model:SetAttribute("DragonR", db and db.species)
	local tier = da and db and Breeding.topRarity(da.species, db.species)
	if model:GetAttribute("EggTier") == tier then return end
	model:SetAttribute("EggTier", tier)
	model.Egg:ClearAllChildren()
	if tier then
		local egg = game:GetService("ServerStorage").WhiteEggs.SoulBondEggWhite:Clone()
		egg.Color = require(Shared.Eggs).tiers[tier].color
		egg:PivotTo(model:GetPivot().Rotation + model.Root.EggPoint.WorldPosition)
		egg.Parent = model.Egg
	end
end

-- espelha na placa (quem está ocupado) e na barra do modelo
local function publish(player, slotName)
	local slot = BuildService.GetSlot(player, slotName)
	if not slot then return end
	local b = PlayerData.Get(player, "breeding." .. slotName)
	slot.part:SetAttribute("BreedA", b and b.a)
	slot.part:SetAttribute("BreedB", b and b.b)
	slot.part:SetAttribute("BreedEnds", b and b.startedAt + b.duration)
	slot.part:SetAttribute("BreedLucky", b and b.lucky)
	local model = slot.plot.model:FindFirstChild("Buildings") and slot.plot.model.Buildings:FindFirstChild(slotName)
	if model then
		model:SetAttribute("CycleStart", b and b.startedAt)
		model:SetAttribute("CycleTime", b and b.duration)
		if model:HasTag("SoulBondIsland") then showCouple(player, model, b) end
	end
end

-- devolve o pai pro ninho de onde saiu, se ainda dá
local function returnHome(player, uid, from)
	local slot = from and BuildService.GetSlot(player, from)
	local dragon = PlayerData.Get(player, "dragons." .. uid)
	if slot and dragon and not slot.dragon and slot:acceptsDragon(dragon.species) then
		BuildService.Assign(player, slot, uid)
	end
end

-- terminou: sorteia o filhote, cria o ovo e solta os pais
local function finish(player, slotName, b)
	local da, db = PlayerData.Get(player, "dragons." .. b.a), PlayerData.Get(player, "dragons." .. b.b)
	PlayerData.Remove(player, "breeding." .. slotName)
	if da and db then
		local r, child = math.random(), nil
		for _, e in Breeding.childOdds(da.species, db.species, luck(player, b.lucky)) do
			r -= e[2]
			child = e[1]
			if r <= 0 then break end
		end
		local Eggs = require(Shared.Eggs)
		HatchService.AddEgg(player, Species[child].rarity, "breed", {
			species = child, parentStars = { Eggs.stars(da), Eggs.stars(db) }, parentShiny = (da.shiny or db.shiny) or nil,
		})
		if player.Parent then notify:FireClient(player, "Soul Bond done: " .. Species[child].name:gsub(" Dragon", "") .. " Egg! It's in your inventory.") end
	end
	returnHome(player, b.a, b.fromA)
	returnHome(player, b.b, b.fromB)
	publish(player, slotName)
end

local function step(player)
	local now = os.time()
	for slotName, b in PlayerData.Get(player, "breeding") do
		local slot = BuildService.GetSlot(player, slotName)
		if not slot then continue end -- placas ainda não carregadas
		if slot.part:GetAttribute("Building") ~= "breedingNest" then -- demolido: pais livres, sem ovo
			PlayerData.Remove(player, "breeding." .. slotName)
			publish(player, slotName)
		elseif now >= b.startedAt + b.duration then
			finish(player, slotName, b)
		end
	end
end

local actions = {}

-- o que a tela mostra: as MESMAS contas do sorteio (sem a/b = o cruzamento em andamento, com o Lucky dele)
function actions.odds(player, slot, a, b)
	local current = a == nil and PlayerData.Get(player, "breeding." .. slot.name)
	if current then a, b = current.a, current.b end
	local da = typeof(a) == "string" and PlayerData.Get(player, "dragons." .. a)
	local db = typeof(b) == "string" and PlayerData.Get(player, "dragons." .. b)
	if not (da and db) or a == b then return false, "pick two dragons" end
	local top = Breeding.topRarity(da.species, db.species)
	return true, Breeding.childOdds(da.species, db.species, luck(player, current and current.lucky)), Breeding.cost[top],
		math.ceil(Breeding.time[top] * (1 - EconomyService.UpgradeBonus(player, "breedSpeed")))
end

function actions.start(player, slot, a, b)
	if typeof(a) ~= "string" or typeof(b) ~= "string" or a == b then return false, "pick two dragons" end
	if PlayerData.Get(player, "breeding." .. slot.name) then return false, "already bonding" end
	local da, db = PlayerData.Get(player, "dragons." .. a), PlayerData.Get(player, "dragons." .. b)
	if not (da and db) then return false, "no such dragon" end
	if M.IsBusy(player, a) or M.IsBusy(player, b) then return false, "dragon is already in a Soul Bond" end
	local top = Breeding.topRarity(da.species, db.species)
	local cost = Breeding.cost[top]
	if not EconomyService.Spend(player, cost, "soulBond_" .. top) then return false, "not enough gold" end
	Analytics.Mark(player, "soulBond")
	-- tira dos ninhos (o client já avisou) e lembra de onde saíram
	local from = {}
	for _, uid in { a, b } do
		local nest = BuildService.WhereIs(player, uid)
		if nest then
			from[uid] = nest.name
			BuildService.Assign(player, nest, nil)
		end
	end
	local duration = math.ceil(Breeding.time[top] * (1 - EconomyService.UpgradeBonus(player, "breedSpeed")))
	PlayerData.Set(player, "breeding." .. slot.name, {
		a = a, b = b, fromA = from[a], fromB = from[b], startedAt = os.time(), duration = duration,
	})
	publish(player, slot.name)
	return true
end

function actions.lucky(player, slot)
	local b = PlayerData.Get(player, "breeding." .. slot.name)
	if not b then return false, "no Soul Bond" end
	if b.lucky then return false, "Lucky Bond already used" end
	if (PlayerData.Get(player, "items.luckyBreed") or 0) < 1 then return false, "no Lucky Bond" end
	PlayerData.Increment(player, "items.luckyBreed", -1)
	PlayerData.Set(player, "breeding." .. slot.name .. ".lucky", true)
	publish(player, slot.name)
	return true
end

function actions.rush(player, slot)
	local b = PlayerData.Get(player, "breeding." .. slot.name)
	if not b then return false, "no Soul Bond" end
	if (PlayerData.Get(player, "items.breedNow") or 0) < 1 then return false, "no Bond now item" end
	PlayerData.Increment(player, "items.breedNow", -1)
	finish(player, slot.name, b)
	return true
end

function M.Init(all)
	BuildService = all.BuildService
	EconomyService = all.EconomyService
	LuckService = all.LuckService
	HatchService = all.HatchService
	PlotService = all.PlotService
	Analytics = all.Analytics
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Breed"
	remote.Parent = remotes
	remote.OnServerInvoke = function(player, action, slotName, a, b)
		-- nunca confiar no client: ação, placa do próprio plot com Breeding Nest
		if not actions[action] or typeof(slotName) ~= "string" or not PlayerData.IsLoaded(player) then return false, "bad request" end
		local slot = BuildService.GetSlot(player, slotName)
		if not slot or slot.part:GetAttribute("Building") ~= "breedingNest" then return false, "no Soul Bond Nest" end
		if action ~= "odds" then step(player) end -- fecha o que já terminou antes de mexer
		return actions[action](player, slot, a, b)
	end
end

function M.Start()
	notify = ReplicatedStorage.Remotes:WaitForChild("Notify")
	PlotService.OnClaimed(function(player)
		task.defer(function() -- depois do BuildService montar as construções
			step(player)
			for slotName in PlayerData.Get(player, "breeding") do publish(player, slotName) end
		end)
	end)
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			if PlayerData.IsLoaded(player) and PlotService.GetPlot(player) then step(player) end
		end
	end
end

return M
