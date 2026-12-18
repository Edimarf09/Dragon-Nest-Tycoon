-- Ovos e incubadoras. O ovo guarda só a raridade; a espécie é sorteada ao chocar.
-- Save: eggs[uid] = { tier, source, progress (s já chocados), incubator = placa? }
--       incubators[placa] = { queue = { uid, ... }, startedAt = os.time() }  (queue[1] é o que está chocando)
-- O timer é real (conta offline): terminou → vira dragão no inventário e o próximo da fila começa.
-- Fila: 1 ovo (Eggs.queueBase) + upgrade incubatorQueue. Ovo que sai da frente zera o progresso,
-- a não ser com o upgrade keepEggProgress.
-- Remote Hatch(action, placa, uid): "hatch" (choca agora: vai pra frente) | "queue" (fim da fila) | "take" (tira).
-- Pro client: placa.EggQueue = "uid,uid" e no modelo CycleStart/CycleTime (barra do StationBarController).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared.Data
local Eggs = require(Shared.Eggs)
local Species = require(Shared.Species)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Premium = require(ReplicatedStorage.Shared.Data.Premium)

local M = {}
local BuildService, InventoryService, PlotService, PremiumService
local notify -- RemoteEvent Notify(texto): aviso no topo da tela (HudController)

-- espécies básicas de cada raridade (o que o ovo pode virar)
local hatchable = {}
for id, sp in Species do
	if #sp.elements == 1 then
		hatchable[sp.rarity] = hatchable[sp.rarity] or {}
		table.insert(hatchable[sp.rarity], id)
	end
end

-- nível do upgrade = comprado (save) + passes de Robux (PremiumService)
local function upgrade(player, id): number
	return (PlayerData.Get(player, "upgrades." .. id) or 0) + PremiumService.Bonus(player, id)
end

local function capacity(player): number
	return Eggs.queueBase + upgrade(player, "incubatorQueue")
end

local function hatchTime(egg): number
	return Eggs.tiers[egg.tier].hatch
end

-- sorteia uma chave de { chave = peso }
local function weighted(weights): string
	local total = 0
	for _, w in weights do total += w end
	local r = math.random() * total
	for k, w in weights do
		r -= w
		if r <= 0 then return k end
	end
	return next(weights)
end

-- espécie do ovo: os tipos do boss da vez (workspace.BossElements = "fire,ghost") pesam mais
function M.RollSpecies(tier: string): string
	local boss = string.split(workspace:GetAttribute("BossElements") or "", ",")
	local weights = {}
	for _, id in hatchable[tier] do
		weights[id] = if table.find(boss, id) then Eggs.cycleWeight else 1
	end
	return weighted(weights)
end

-- qualidade + shiny ao chocar. parentShiny: ovo de cruzamento com pai/mãe shiny (chance maior, nunca garantido)
function M.RollTraits(parentShiny: boolean)
	local r, quality = math.random(), "normal"
	for _, q in Eggs.quality do
		r -= q.chance
		if r <= 0 then quality = q.id break end
	end
	local chance = if parentShiny then Eggs.shinyParentChance else Eggs.shinyChance
	return { quality = quality, shiny = math.random() < chance or nil }
end

function M.AddEgg(player: Player, tier: string, source: string): string
	local uid = HttpService:GenerateGUID(false)
	PlayerData.Set(player, "eggs." .. uid, { tier = tier, source = source, progress = 0 })
	return uid
end

-- matou um bicho: talvez caia um ovo (Shared.Data.Eggs.drops)
function M.RollDrop(player: Player, mobKind: string)
	local drop = Eggs.drops[mobKind]
	if drop and PlayerData.IsLoaded(player) and math.random() < drop.chance then
		local tier = weighted(drop.tiers)
		M.AddEgg(player, tier, mobKind)
		notify:FireClient(player, "You found a " .. Eggs.tiers[tier].name .. "!")
	end
end

-- boss mundial: todo mundo que bateu ganha 1 ovo; quem deu mais dano tem mais chance de raro
function M.BossDrops(damageBy: { [Player]: number })
	local total = 0
	for _, d in damageBy do total += d end
	for player, d in damageBy do
		if not (player.Parent and PlayerData.IsLoaded(player)) then continue end
		local rare = Eggs.worldBoss.rareBase + Eggs.worldBoss.rareBonus * (d / math.max(total, 1))
		local tier = if math.random() < rare then "rare" else "uncommon"
		M.AddEgg(player, tier, "worldBoss")
		notify:FireClient(player, "World Boss reward: " .. Eggs.tiers[tier].name .. "!")
	end
end

-- espelha a incubadora na placa e na barra do modelo
local function publish(player: Player, slotName: string)
	local slot = BuildService.GetSlot(player, slotName)
	if not slot then return end
	local inc = PlayerData.Get(player, "incubators." .. slotName)
	local queue = inc and inc.queue or {}
	slot.part:SetAttribute("EggQueue", if #queue > 0 then table.concat(queue, ",") else nil)
	local model = slot.plot.model:FindFirstChild("Buildings") and slot.plot.model.Buildings:FindFirstChild(slotName)
	if not model then return end
	local egg = queue[1] and PlayerData.Get(player, "eggs." .. queue[1])
	if egg then
		local elapsed = os.time() - inc.startedAt + egg.progress
		model:SetAttribute("CycleStart", workspace:GetServerTimeNow() - elapsed)
		model:SetAttribute("CycleTime", hatchTime(egg))
	else
		model:SetAttribute("CycleStart", nil)
	end
end

-- ovo sai da frente (ou da incubadora): guarda o progresso só com o upgrade
local function pauseFront(player, inc)
	local uid = inc.queue[1]
	if not uid then return end
	local egg = PlayerData.Get(player, "eggs." .. uid)
	local keep = upgrade(player, "keepEggProgress") > 0
	egg.progress = if keep then os.time() - inc.startedAt + egg.progress else 0
	PlayerData.Set(player, "eggs." .. uid, egg)
end

local function save(player, slotName, inc)
	for i, uid in inc.queue do
		local egg = PlayerData.Get(player, "eggs." .. uid)
		if egg.incubator ~= slotName then
			egg.incubator = slotName
			PlayerData.Set(player, "eggs." .. uid, egg)
		end
		if i > 1 and upgrade(player, "keepEggProgress") == 0 and egg.progress ~= 0 then
			egg.progress = 0
			PlayerData.Set(player, "eggs." .. uid, egg)
		end
	end
	PlayerData.Set(player, "incubators." .. slotName, if #inc.queue > 0 then inc else nil)
	publish(player, slotName)
end

-- tira o ovo da incubadora e devolve pro inventário (livre)
local function release(player, uid)
	local egg = PlayerData.Get(player, "eggs." .. uid)
	if not egg then return end
	egg.incubator = nil
	if upgrade(player, "keepEggProgress") == 0 then egg.progress = 0 end
	PlayerData.Set(player, "eggs." .. uid, egg)
end

local function isIncubator(player, slotName): boolean
	local slot = BuildService.GetSlot(player, slotName)
	return slot ~= nil and slot.part:GetAttribute("Building") == "incubator"
end

local actions = {}

function actions.hatch(player, slotName, uid, egg, inc)
	local at = table.find(inc.queue, uid)
	if at == 1 then return false, "already hatching" end
	if egg.incubator and egg.incubator ~= slotName then return false, "egg is in another incubator" end
	pauseFront(player, inc)
	if at then table.remove(inc.queue, at) end
	table.insert(inc.queue, 1, uid)
	inc.startedAt = os.time()
	while #inc.queue > capacity(player) do -- sem espaço: o último volta pro inventário
		release(player, table.remove(inc.queue))
	end
	return true
end

function actions.queue(player, slotName, uid, egg, inc)
	if egg.incubator then return false, "egg already in an incubator" end
	if #inc.queue >= capacity(player) then return false, "queue full" end
	table.insert(inc.queue, uid)
	if #inc.queue == 1 then inc.startedAt = os.time() end
	return true
end

function actions.take(player, slotName, uid, egg, inc)
	local at = table.find(inc.queue, uid)
	if not at then return false, "not in this incubator" end
	if at == 1 then pauseFront(player, inc) end
	table.remove(inc.queue, at)
	release(player, uid)
	if at == 1 then inc.startedAt = os.time() end
	return true
end

-- gasta 1 item "chocar agora" (comprado com Robux) no ovo chocando: termina já
function actions.rush(player, slotName, uid, egg, inc)
	if inc.queue[1] ~= uid then return false, "egg is not hatching" end
	local key = Premium.rushKey(egg.tier)
	if (PlayerData.Get(player, "items." .. key) or 0) < 1 then return false, "no Hatch now item" end
	PlayerData.Increment(player, "items." .. key, -1)
	inc.startedAt = os.time() - hatchTime(egg) + egg.progress
	return true
end

-- choca o que terminou (vários de uma vez se ficou offline) e limpa incubadora demolida
local function step(player: Player)
	for slotName, inc in PlayerData.Get(player, "incubators") do
		local slot = BuildService.GetSlot(player, slotName)
		if not slot then continue end -- placas ainda não carregadas
		if slot.part:GetAttribute("Building") ~= "incubator" then -- demolida: ovos voltam pro inventário
			for _, uid in inc.queue do release(player, uid) end
			PlayerData.Remove(player, "incubators." .. slotName)
			continue
		end
		local changed = false
		while inc.queue[1] do
			local egg = PlayerData.Get(player, "eggs." .. inc.queue[1])
			local finish = inc.startedAt + hatchTime(egg) - egg.progress
			if finish > os.time() then break end
			local species, traits = M.RollSpecies(egg.tier), M.RollTraits(false)
			InventoryService.AddDragon(player, species, traits)
			if player.Parent then
				notify:FireClient(player, "Hatched: " .. Species[species].name .. " " .. string.rep("★", Eggs.stars(traits)) .. (if traits.shiny then " ✨ SHINY!" else ""))
			end
			PlayerData.Remove(player, "eggs." .. table.remove(inc.queue, 1))
			inc.startedAt = finish -- o próximo começa quando o anterior terminou (offline também)
			changed = true
		end
		if changed then save(player, slotName, inc) end
	end
end

function M.Init(all)
	BuildService = all.BuildService
	InventoryService = all.InventoryService
	PlotService = all.PlotService
	PremiumService = all.PremiumService

	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	notify = Instance.new("RemoteEvent")
	notify.Name = "Notify"
	notify.Parent = remotes
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Hatch"
	remote.Parent = remotes
	remote.OnServerInvoke = function(player, action, slotName, uid)
		if not actions[action] or typeof(slotName) ~= "string" or typeof(uid) ~= "string" then return false, "bad request" end
		if not PlayerData.IsLoaded(player) or not isIncubator(player, slotName) then return false, "no incubator" end
		local egg = PlayerData.Get(player, "eggs." .. uid)
		if not egg then return false, "no such egg" end
		step(player) -- fecha o que já terminou antes de mexer
		local inc = PlayerData.Get(player, "incubators." .. slotName) or { queue = {}, startedAt = os.time() }
		local ok, err = actions[action](player, slotName, uid, egg, inc)
		if ok then save(player, slotName, inc) end
		if ok and action == "rush" then step(player) end
		return ok, err
	end
end

function M.Start()
	-- pegou o plot: mostra o estado salvo das incubadoras
	PlotService.OnClaimed(function(player)
		task.defer(function() -- depois do BuildService montar as construções
			step(player)
			for slotName in PlayerData.Get(player, "incubators") do publish(player, slotName) end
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
