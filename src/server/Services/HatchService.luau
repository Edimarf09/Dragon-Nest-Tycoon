-- Ovos e incubadoras. O ovo guarda só a raridade; a espécie é sorteada ao chocar.
-- Save: eggs[uid] = { tier, source, progress (s já chocados), incubator = placa?, startedAt = os.time()? }
--       incubators[placa] = { queue = { uid, ... } }
-- Os N primeiros da lista estão CHOCANDO ao mesmo tempo (N = 1 + passes hatchSlots), cada um com o
-- seu startedAt; o resto espera na fila (Eggs.queueBase + upgrade de ouro incubatorQueue + passe +10).
-- O timer é real (conta offline): terminou → vira dragão e o próximo da fila começa quando a vaga abriu.
-- Ovo que para de chocar zera o progresso, a não ser com o passe keepEggProgress.
-- Remote Hatch(action, placa, uid): "hatch" (vai pra frente) | "queue" (fim da fila) | "take" (tira)
--   | "rush" (gasta o item Hatch now nesse ovo chocando).
-- Pro client: placa.EggQueue = "uid,uid", placa.HatchSlots = N e no modelo CycleStart/CycleTime do
-- que termina primeiro (barra do StationBarController).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared.Data
local Eggs = require(Shared.Eggs)
local Species = require(Shared.Species)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Premium = require(ReplicatedStorage.Shared.Data.Premium)

local Luck = require(Shared.Luck)

local M = {}
local BuildService, InventoryService, PlotService, PremiumService, QuestService, Analytics, LuckService
local notify -- RemoteEvent Notify(texto): aviso no topo da tela (HudController)

-- nível do upgrade = comprado (save) + passes de Robux (PremiumService)
local function upgrade(player, id): number
	return (PlayerData.Get(player, "upgrades." .. id) or 0) + PremiumService.Bonus(player, id)
end

-- quantos chocam ao mesmo tempo / quantos cabem no total (chocando + fila)
local function slots(player): number
	return 1 + upgrade(player, "hatchSlots")
end

local function capacity(player): number
	return slots(player) + Eggs.queueBase + upgrade(player, "incubatorQueue")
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
function M.RollSpecies(tier: string, luck: number?, only: { string }?): string
	local weights = {}
	for _, e in Eggs.odds(tier, string.split(workspace:GetAttribute("BossElements") or "", ","), luck, only) do weights[e[1]] = e[2] end
	return weighted(weights) -- pirâmide da raridade + espécie (mesma lista que a loja mostra)
end

-- qualidade + shiny ao chocar. parentShiny: ovo de cruzamento com pai/mãe shiny (chance maior, nunca garantido)
-- boosted: ovo de elemento (Robux), chances de Eggs.boosted
-- player: sortes de estrelas e de shiny (LuckService): estrelas acima de ★ × sorte (renormaliza), shiny × sorte
function M.RollTraits(parentShiny: boolean, boosted: boolean?, player: Player?)
	local starLuck = if player then LuckService.Get(player, "stars") else 1
	local weights, total = {}, 0
	for i, q in Eggs.quality do
		weights[i] = (if boosted then Eggs.boosted.quality[q.id] else q.chance) * (if i > 1 then starLuck else 1)
		total += weights[i]
	end
	local r, quality = math.random() * total, "normal"
	for i, q in Eggs.quality do
		r -= weights[i]
		if r <= 0 then quality = q.id break end
	end
	local chance = if boosted then Eggs.boosted.shinyChance elseif parentShiny then Eggs.shinyParentChance else Eggs.shinyChance
	chance *= if player then LuckService.Get(player, "shiny") else 1
	return { quality = quality, shiny = math.random() < chance or nil }
end

-- ovo de cruzamento: qualidade pela tabela das estrelas dos pais (Breeding.quality), shiny com chance de pai shiny
function M.RollBredTraits(stars: { number }, parentShiny: boolean?, player: Player?)
	local odds = require(Shared.Breeding).qualityOdds(stars[1], stars[2])
	local r, quality = math.random() * 100, "normal"
	for i, q in Eggs.quality do
		r -= odds[i]
		if r <= 0 then quality = q.id break end
	end
	return { quality = quality, shiny = M.RollTraits(parentShiny == true, nil, player).shiny }
end

-- extra (ovo de elemento): { species, quality? (fixa, sem sorteio) ou boosted = true }
-- extra (ovo de cruzamento): { species, parentStars = { a, b }, parentShiny? }
function M.AddEgg(player: Player, tier: string, source: string, extra: { [string]: any }?): string
	local uid = HttpService:GenerateGUID(false)
	local egg = { tier = tier, source = source, progress = 0 }
	for k, v in extra or {} do egg[k] = v end
	PlayerData.Set(player, "eggs." .. uid, egg)
	return uid
end

-- matou um bicho: talvez caia um ovo (Shared.Data.Eggs.drops)
function M.RollDrop(player: Player, mobKind: string)
	local drop = Eggs.drops[mobKind]
	if drop and PlayerData.IsLoaded(player) and math.random() < drop.chance * LuckService.Get(player, "eggDrop") then
		local tier = weighted(Luck.push(drop.tiers, "common", LuckService.Get(player, "dropRarity")))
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
		local tier = weighted(Eggs.bossWeights(d / math.max(total, 1)))
		-- elemento do boss garantido (decisão 2026-12-26): o ovo guarda os elementos, choca só espécie com A, B ou A+B
		local elements = string.split(workspace:GetAttribute("BossElements") or "", ",")
		M.AddEgg(player, tier, "worldBoss", if elements[1] ~= "" then { elements = elements } else nil)
		PlayerData.Increment(player, "stats.bossKills", 1)
		QuestService.Track(player, "bossKills", 1)
		notify:FireClient(player, "World Boss reward: " .. Eggs.tiers[tier].name .. "!")
	end
end

-- ilha de lótus: ovos chocando à mostra. 1º na flor (pasta Egg: o LotusController gruda no osso e balança),
-- os próximos nas vitórias-régias Root.Pad1–3 (metade do tamanho, fora da pasta Egg). Molde: ServerStorage.WhiteEggs.LotusEggWhite
-- (pivô no fundo), pintado com a cor da raridade. Só refaz quando a lista muda (atributo EggKey).
local PAD_SCALE = 0.5
local function showEggs(model: Model, tiers: { string })
	local key = table.concat(tiers, ",")
	if model:GetAttribute("EggKey") == key then return end
	model:SetAttribute("EggKey", key)
	model.Egg:ClearAllChildren()
	local pads = model:FindFirstChild("PadEggs") or Instance.new("Folder")
	pads.Name = "PadEggs"
	pads:ClearAllChildren()
	pads.Parent = model
	for i, tier in tiers do
		local egg = game:GetService("ServerStorage").WhiteEggs.LotusEggWhite:Clone() -- branco: a cor da raridade pinta certo
		egg.Color = Eggs.tiers[tier].color
		if i == 1 then
			egg:PivotTo(model:GetPivot().Rotation + model.Root.EggPoint.WorldPosition) -- o client já gruda na flor
			egg.Parent = model.Egg
		else
			local pad = model.Root:FindFirstChild("Pad" .. (i - 1))
			if not pad then break end
			egg.Size *= PAD_SCALE
			egg.PivotOffset = CFrame.new(egg.PivotOffset.Position * PAD_SCALE)
			egg:PivotTo(pad.WorldCFrame)
			egg.Parent = pads
		end
	end
end

-- espelha a incubadora na placa e na barra do modelo
local function publish(player: Player, slotName: string)
	local slot = BuildService.GetSlot(player, slotName)
	if not slot then return end
	local inc = PlayerData.Get(player, "incubators." .. slotName)
	local queue = inc and inc.queue or {}
	slot.part:SetAttribute("EggQueue", if #queue > 0 then table.concat(queue, ",") else nil)
	slot.part:SetAttribute("HatchSlots", slots(player))
	local model = slot.plot.model:FindFirstChild("Buildings") and slot.plot.model.Buildings:FindFirstChild(slotName)
	if not model then return end
	local soonest, left = nil, math.huge -- a barra mostra o que termina primeiro
	for i = 1, math.min(slots(player), #queue) do
		local egg = PlayerData.Get(player, "eggs." .. queue[i])
		local l = egg.startedAt and egg.startedAt + hatchTime(egg) - egg.progress - os.time()
		if l and l < left then soonest, left = egg, l end
	end
	model:SetAttribute("Working", soonest ~= nil) -- ilha de lótus: animação "chocando" (LotusController)
	if model:HasTag("LotusIsland") then
		local tiers = {}
		for i = 1, math.min(slots(player), #queue) do
			local egg = PlayerData.Get(player, "eggs." .. queue[i])
			if egg.startedAt then table.insert(tiers, egg.tier) end
		end
		showEggs(model, tiers)
	end
	if soonest then
		model:SetAttribute("CycleStart", workspace:GetServerTimeNow() - (hatchTime(soonest) - left))
		model:SetAttribute("CycleTime", hatchTime(soonest))
	else
		model:SetAttribute("CycleStart", nil)
	end
end

-- ovo para de chocar: guarda o progresso só com o passe keepEggProgress
local function pause(player, egg)
	if not egg.startedAt then return end
	egg.progress = if upgrade(player, "keepEggProgress") > 0 then os.time() - egg.startedAt + egg.progress else 0
	egg.startedAt = nil
end

-- grava a incubadora e acerta quem choca: os N primeiros chocam (começam em `now`), o resto pausa
local function save(player, slotName, inc, now: number?)
	local n = slots(player)
	for i, uid in inc.queue do
		local egg = PlayerData.Get(player, "eggs." .. uid)
		egg.incubator = slotName
		if i <= n and not egg.startedAt then egg.startedAt = now or os.time() end
		if i > n then pause(player, egg) end
		PlayerData.Set(player, "eggs." .. uid, egg) -- espelho do client
	end
	PlayerData.Set(player, "incubators." .. slotName, if #inc.queue > 0 then inc else nil)
	publish(player, slotName)
end

-- tira o ovo da incubadora e devolve pro inventário (livre)
local function release(player, uid)
	local egg = PlayerData.Get(player, "eggs." .. uid)
	if not egg then return end
	pause(player, egg)
	egg.incubator = nil
	PlayerData.Set(player, "eggs." .. uid, egg)
end

local function isIncubator(player, slotName): boolean
	local slot = BuildService.GetSlot(player, slotName)
	return slot ~= nil and slot.part:GetAttribute("Building") == "incubator"
end

local actions = {}

function actions.hatch(player, slotName, uid, egg, inc)
	local at = table.find(inc.queue, uid)
	if at and at <= slots(player) then return false, "already hatching" end
	if egg.incubator and egg.incubator ~= slotName then return false, "egg is in another incubator" end
	if at then table.remove(inc.queue, at) end
	table.insert(inc.queue, 1, uid) -- o último que chocava volta pra fila (save pausa)
	while #inc.queue > capacity(player) do -- sem espaço: o último volta pro inventário
		release(player, table.remove(inc.queue))
	end
	return true
end

function actions.queue(player, slotName, uid, egg, inc)
	if egg.incubator then return false, "egg already in an incubator" end
	if #inc.queue >= capacity(player) then return false, "queue full" end
	table.insert(inc.queue, uid)
	return true
end

function actions.take(player, slotName, uid, egg, inc)
	local at = table.find(inc.queue, uid)
	if not at then return false, "not in this incubator" end
	table.remove(inc.queue, at)
	release(player, uid)
	return true
end

-- gasta 1 item "chocar agora" (comprado com Robux) no ovo escolhido, que precisa estar chocando
function actions.rush(player, slotName, uid, egg, inc)
	local at = table.find(inc.queue, uid)
	if not (at and at <= slots(player) and egg.startedAt) then return false, "egg is not hatching" end
	local key = Premium.rushKey(egg.tier)
	if (PlayerData.Get(player, "items." .. key) or 0) < 1 then return false, "no Hatch now item" end
	PlayerData.Increment(player, "items." .. key, -1)
	egg.startedAt = os.time() - hatchTime(egg) + egg.progress
	PlayerData.Set(player, "eggs." .. uid, egg)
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
		local changed, now = false, os.time()
		while true do -- choca o que terminou, do que terminou antes pro depois (offline encadeia certo)
			local best, bestFinish
			for i = 1, math.min(slots(player), #inc.queue) do
				local egg = PlayerData.Get(player, "eggs." .. inc.queue[i])
				local f = egg.startedAt and egg.startedAt + hatchTime(egg) - egg.progress
				if f and f <= now and (not bestFinish or f < bestFinish) then best, bestFinish = i, f end
			end
			if not best then break end
			local egg = PlayerData.Get(player, "eggs." .. inc.queue[best])
			local species = egg.species or M.RollSpecies(egg.tier, LuckService.Get(player, "hatchRarity"), egg.elements)
			local traits = if egg.quality then { quality = egg.quality }
				elseif egg.parentStars then M.RollBredTraits(egg.parentStars, egg.parentShiny, player)
				else M.RollTraits(false, egg.boosted, player)
			InventoryService.AddDragon(player, species, traits)
			Analytics.Mark(player, "hatch")
			QuestService.Track(player, "hatches", 1)
			if player.Parent then
				notify:FireClient(player, "Hatched: " .. Species[species].name .. " " .. string.rep("★", Eggs.stars(traits)) .. (if traits.shiny then " ✨ SHINY!" else ""))
			end
			PlayerData.Remove(player, "eggs." .. table.remove(inc.queue, best))
			save(player, slotName, inc, bestFinish) -- quem entrou na vaga começa quando ela abriu
			changed = true
		end
		if changed or not inc.queue[1] then continue end
		if inc.startedAt then -- save antigo (1 por vez): o tempo vai pro ovo
			PlayerData.Get(player, "eggs." .. inc.queue[1]).startedAt, inc.startedAt = inc.startedAt, nil
			save(player, slotName, inc)
			continue
		end
		for i = 1, math.min(slots(player), #inc.queue) do -- comprou passe agora: vaga nova começa a chocar
			if not PlayerData.Get(player, "eggs." .. inc.queue[i]).startedAt then save(player, slotName, inc) break end
		end
	end
end

function M.Init(all)
	BuildService = all.BuildService
	InventoryService = all.InventoryService
	PlotService = all.PlotService
	PremiumService = all.PremiumService
	QuestService = all.QuestService
	Analytics = all.Analytics
	LuckService = all.LuckService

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
		local inc = PlayerData.Get(player, "incubators." .. slotName) or { queue = {} }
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
