-- Telemetria (AnalyticsService) + marcos no save. Só manda do servidor e só no jogo PUBLICADO (Studio não envia).
-- Economia: ganhos/gastos de Gold e XP somados por (moeda, fluxo, tipo, item) e enviados 1x/min e ao sair
--   (limite do Roblox: 120 + 20 × CCU eventos/min no jogo todo).
-- Marcos: M.Mark(player, key) grava marcos[key] = segundos jogados (1ª vez só) e manda o evento "Marco"
--   (valor = horas jogadas; campos: marco, pagou Robux, dias desde que entrou). Os do ONBOARDING também viram
--   passos do funil do começo (onde o novato desiste). Painel: Creator Hub → Analytics (Economy/Funnel/Custom).
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Levels = require(game:GetService("ReplicatedStorage").Shared.Data.Levels)

local M = {}
local F1, F2, F3 = Enum.AnalyticsCustomFieldKeys.CustomField01.Name, Enum.AnalyticsCustomFieldKeys.CustomField02.Name,
	Enum.AnalyticsCustomFieldKeys.CustomField03.Name

-- funil do começo: passo 1 = entrou (PlayerAdded); os outros na ordem abaixo
local ONBOARDING = { "plot", "hatch", "firstBuild", "boss", "soulBond", "rarity_uncommon" }
local STEP = {}
for i, key in ONBOARDING do STEP[key] = i + 1 end

-- níveis que viram marco → XP total pra chegar neles (curva atual de Levels; recalcula sozinho se ela mudar)
local LEVEL_MARKS = { 10, 25, 50, 100, 250, 500, 1000 }
local levelXp = {}
do
	local total, level = 0, 1
	for _, target in LEVEL_MARKS do
		while level < target do total += Levels.toNext(level) level += 1 end
		table.insert(levelXp, { target, total })
	end
end

local DAYS = { 0, 1, 3, 7, 14, 30, 60, 90, 180, 365 } -- faixas de "dias desde que entrou" (poucos valores = painel limpo)
local function daysBucket(player): string
	local first = PlayerData.Get(player, "stats.firstJoin") or 0
	local d = if first > 0 then (os.time() - first) // 86400 else 0
	local label = "0"
	for _, b in DAYS do if d >= b then label = tostring(b) .. "+" end end
	return label
end

function M.Mark(player: Player, key: string)
	if not PlayerData.IsLoaded(player) or PlayerData.Get(player, "marcos." .. key) then return end
	local played = PlayerData.Get(player, "stats.playSeconds") or 0
	PlayerData.Set(player, "marcos." .. key, played)
	pcall(function()
		if STEP[key] then AnalyticsService:LogOnboardingFunnelStepEvent(player, STEP[key], key) end
		AnalyticsService:LogCustomEvent(player, "Marco", math.floor(played / 36) / 100, {
			[F1] = "Marco - " .. key,
			[F2] = "Pagou - " .. (if (PlayerData.Get(player, "stats.robuxSpent") or 0) > 0 then "sim" else "nao"),
			[F3] = "Dias - " .. daysBucket(player),
		})
	end)
end

-- XP subiu de `before` pra `after`: marca os níveis cruzados
function M.XpChanged(player: Player, before: number, after: number)
	for _, e in levelXp do
		if before < e[2] and after >= e[2] then M.Mark(player, "level_" .. e[1]) end
	end
end

local pending = {} -- [Player] = { ["Gold|Source|Gameplay|"] = { amount, balance } }
-- currency "Gold"/"XP", flow "Source"/"Sink", kind = tipo (Gameplay, Boss, IAP, Offline, Season, Shop...)
function M.Economy(player: Player, currency: string, flow: string, amount: number, balance: number, kind: string,
	sku: string?)
	if amount <= 0 then return end
	local p = pending[player] or {}
	pending[player] = p
	local id = `{currency}|{flow}|{kind}|{sku or ""}`
	local e = p[id] or { 0, 0 }
	e[1] += amount
	e[2] = balance -- saldo DEPOIS (o último vale)
	p[id] = e
end

local function flush(player)
	local p = pending[player]
	pending[player] = nil
	if not p then return end
	for id, e in p do
		local currency, flow, kind, sku = table.unpack(string.split(id, "|"))
		pcall(AnalyticsService.LogEconomyEvent, AnalyticsService, player, Enum.AnalyticsEconomyFlowType[flow],
			currency, math.floor(e[1]), math.floor(e[2]), kind, if sku ~= "" then sku else nil)
	end
end

local DataService, PlotService
function M.Init(all)
	DataService, PlotService = all.DataService, all.PlotService
end

function M.Start()
	Players.PlayerAdded:Connect(function(player)
		pcall(AnalyticsService.LogOnboardingFunnelStepEvent, AnalyticsService, player, 1, "joined")
	end)
	DataService.OnLoaded(function(player)
		if (PlayerData.Get(player, "stats.firstJoin") or 0) == 0 then PlayerData.Set(player, "stats.firstJoin", os.time()) end
	end)
	PlotService.OnClaimed(function(player) M.Mark(player, "plot") end)
	Players.PlayerRemoving:Connect(flush)
	task.spawn(function()
		while true do
			task.wait(60)
			for player in pending do flush(player) end
		end
	end)
end

return M
