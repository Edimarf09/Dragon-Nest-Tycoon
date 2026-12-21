-- Comandos de teste. SÓ no Studio e SÓ no servidor (o client não alcança ServerStorage).
-- Na barra de comando do Studio, em Play, lado do SERVIDOR:
--   local T = game.ServerStorage.Test
--   T:Invoke("egg", "rare")        -- dá um ovo pro 1º jogador (common/uncommon/rare/epic/legendary/mythic)
--   T:Invoke("bossNow")            -- boss mundial nasce agora
--   T:Invoke("killBoss")           -- mata o boss com o crédito pro 1º jogador (testa drop e o próximo ciclo)
--   T:Invoke("gold", 5000)         -- soma ouro (direto, sem bônus)
--   T:Invoke("earn", "gold", 5)    -- ganho do jogo: passa pela fórmula (upgrades, passes, buffs)
--   T:Invoke("offline", 7200, 100) -- simula 2 h fora com renda base de 100 ouro/min
--   T:Invoke("upgrade", "incubatorQueue", 2)  -- põe um upgrade no nível (ex.: fila da incubadora)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}
local services

local commands = {}

function commands.egg(player, tier)
	return services.HatchService.AddEgg(player, tier or "common", "test")
end

function commands.bossNow()
	services.BossService.SpawnNow()
	return "boss nasce em até 1 s"
end

function commands.killBoss(player)
	local boss = services.BossService.Current()
	if not boss then return "sem boss vivo (use bossNow)" end
	boss.contribution[player] = (boss.contribution[player] or 0) + boss.hp
	boss.hp = 0
	services.BattleService.kill(boss, { owner = player })
	return "boss morto"
end

-- diagnóstico do balanceamento: monta um cenário e recarrega a ilha. APAGA ninhos/dragões do save de teste!
-- spec = { nests = { {"fire","normal"}, {"light","great"} }, tier = 1, regions = {balcony=true}, upgrades = {...} }
-- cada ninho vai numa placa de altar (Altar1..6) com um dragão novo daquela espécie/qualidade.
function commands.scenario(player, spec)
	local Species = require(game:GetService("ReplicatedStorage").Shared.Data.Species)
	services.PlotService.Release(player)
	local dragons, buildings, unlocked = {}, {}, {}
	for i, n in spec.nests or {} do
		local uid = "test" .. i
		dragons[uid] = { species = n[1], quality = n[2] or "normal", obtainedAt = os.time() }
		buildings["Altar" .. i] = { id = Species[n[1]].elements[1] .. "Nest", level = 1, dragon = uid }
		unlocked["Altar" .. i] = true
	end
	PlayerData.Set(player, "dragons", dragons)
	PlayerData.Set(player, "buildings", buildings)
	PlayerData.Set(player, "unlocked", unlocked)
	PlayerData.Set(player, "breeding", {})
	PlayerData.Set(player, "incubators", {})
	services.BattleService.HandleTroops(player, "config", spec.focus or "nearest", spec.regions or { balcony = true })
	local upgrades = table.clone(spec.upgrades or {})
	upgrades.plotMobTier = (spec.tier or 1) - 1 -- tier da sacada = upgrade "Plot mob tier"
	PlayerData.Set(player, "plotTier", 0) -- usa o maior liberado
	PlayerData.Set(player, "upgrades", upgrades)
	PlayerData.Set(player, "boosts", { gold = 0, xp = 0 })
	return services.PlotService.Claim(player, 1)
end

-- ouro e XP ganhos em N segundos (o que entrou de verdade, com todos os bônus ativos)
function commands.measure(player, seconds)
	local x, k = PlayerData.Get(player, "xp"), PlayerData.Get(player, "stats.kills")
	local economy, gold = services.EconomyService, 0
	local addGold = economy.AddGold
	economy.AddGold = function(p, amount, kind) -- só ouro de luta: prêmio de quest/passe estraga a medição
		if p == player and (kind == nil or kind == "Boss") then gold += amount end
		return addGold(p, amount, kind)
	end
	task.wait(seconds or 60)
	economy.AddGold = addGold
	return { gold = gold, xp = PlayerData.Get(player, "xp") - x,
		kills = PlayerData.Get(player, "stats.kills") - k }
end

function commands.battle(player) -- estado da luta (tropas e bichos da sacada)
	return services.BattleService.DebugState(player)
end

function commands.pack(player, minutes) -- quanto o pacote de ouro de N min daria (sem entregar)
	return services.EconomyService.PackGold(player, minutes or 30)
end

function commands.gold(player, amount)
	return services.EconomyService.AddGold(player, amount or 1000)
end

function commands.earn(player, kind, amount)
	local got = services.EconomyService.Earn(player, kind or "gold", amount or 5)
	local total, base = services.EconomyService.Multiplier(player, kind or "gold")
	return `entregou {got} (x{total}, base x{base}) base/min={services.EconomyService.BaseRate(player, kind or "gold")}`
end

function commands.offline(player, seconds, rate)
	PlayerData.Set(player, "offlineRate", rate or 100)
	local before = PlayerData.Get(player, "gold")
	services.EconomyService.PayOffline(player, os.time() - (seconds or 7200))
	return `ganhou {PlayerData.Get(player, "gold") - before} (limite {services.EconomyService.OfflineCap(player)} s)`
end

-- passe/quests: T:Invoke("passXp", 1200) | T:Invoke("track", "kills", 150)
function commands.passXp(player, amount)
	services.SeasonService.AddXp(player, amount)
	return PlayerData.Get(player, "season")
end
function commands.data(player, path) -- lê o save: T:Invoke("data", "season")
	return PlayerData.Get(player, path)
end
function commands.set(player, path, value) -- T:Invoke("set", "seasonPremium", {})
	PlayerData.Set(player, path, value)
	return "ok"
end
function commands.track(player, stat, n)
	services.QuestService.Track(player, stat, n)
	return "ok"
end

function commands.upgrade(player, id, level)
	PlayerData.Set(player, "upgrades." .. id, level)
	return id .. " = " .. tostring(level)
end

function M.Init(all)
	services = all
end

function M.Start()
	if not RunService:IsStudio() then return end -- jogo publicado: nada disso existe
	local bindable = Instance.new("BindableFunction")
	bindable.Name = "Test"
	bindable.OnInvoke = function(command, ...)
		local player = Players:GetPlayers()[1]
		if not commands[command] then return "comando desconhecido: " .. tostring(command) end
		if not (player and PlayerData.IsLoaded(player)) then return "sem jogador carregado" end
		return commands[command](player, ...)
	end
	bindable.Parent = game:GetService("ServerStorage")
end

return M
