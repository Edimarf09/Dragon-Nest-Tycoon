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
local Clock = require(script.Parent.Parent.Clock)

local M = {}
local services

local commands = {}

-- ===== jogadores falsos (testar servidor cheio sem abrir 8 clients) =====
-- Um bot é uma tabela com o que a luta usa de um Player, num plot livre, com perfil próprio só na memória (nunca salva).
local Economy = require(game:GetService("ReplicatedStorage").Shared.Data.Economy)
local Eggs = require(game:GetService("ReplicatedStorage").Shared.Data.Eggs)
local SaveTemplate = require(script.Parent.Parent.SaveTemplate)
local bots = {}
local ignorePasses = false

local function clone(t)
	local out = {}
	for k, v in t do out[k] = if type(v) == "table" then clone(v) else v end
	return out
end

local function configure(player, spec) -- foco/regiões/upgrades (jogador de verdade e bots)
	services.BattleService.HandleTroops(player, "config", spec.focus or "nearest", spec.regions or { balcony = true })
	local upgrades = table.clone(spec.upgrades or {})
	upgrades.plotMobTier = (spec.tier or 1) - 1 -- tier da sacada = upgrade "Plot mob tier"
	PlayerData.Set(player, "plotTier", 0) -- usa o maior liberado
	PlayerData.Set(player, "upgrades", upgrades)
end

local function addBot(index: number, spec)
	local plot = services.PlotService.GetPlots()[index]
	if not plot or not plot:isFree() then return end
	local attributes = { Xp = 0 }
	local bot = { Name = "Bot" .. index, UserId = -index, PartyId = "", Parent = workspace }
	function bot:GetAttribute(k) return attributes[k] end
	function bot:SetAttribute(k, v) attributes[k] = v end
	PlayerData._bind(bot, clone(SaveTemplate))
	configure(bot, spec)
	bot.plot = plot
	plot.owner = bot
	table.insert(bots, bot)
	services.BattleService.OpenPlot(plot)
	for i, n in spec.nests or {} do -- cada ninho solta 1 tropa por ciclo, com a mesma vaga/fila do altar
		task.spawn(function()
			Clock.wait(i * 0.5)
			while bot.Parent do
				Clock.wait(8 * (1 - services.EconomyService.UpgradeBonus(bot, "nestSpeed")))
				if not bot.Parent or not services.BattleService.reserve(plot) then return end
				services.BattleService.spawnTroop(plot, n[1], Eggs.power({ quality = n[2] or "normal" }))
			end
		end)
	end
end

local function clearBots()
	for _, bot in bots do
		bot.Parent = nil
		services.BattleService.ClosePlot(bot.plot)
		bot.plot.owner = nil
		PlayerData._unbind(bot)
	end
	table.clear(bots)
end

-- bot não tem client nem telemetria: estes services só recebem Player de verdade
local function ignoreBots()
	for service, names in { HatchService = { "RollDrop" }, QuestService = { "Track" }, Analytics = { "Mark", "Economy", "XpChanged" } } do
		for _, name in names do
			local real = services[service][name]
			services[service][name] = function(player, ...)
				if type(player) == "table" then return end
				return real(player, ...)
			end
		end
	end
	-- cenário = jogador grátis: os passes do save de teste não contam (spec.passes = true conta)
	for name, none in { Bonus = 0, Max = 0, Has = false } do
		local real = services.PremiumService[name]
		services.PremiumService[name] = function(...) return if ignorePasses then none else real(...) end
	end
	local drops = services.HatchService.BossDrops
	services.HatchService.BossDrops = function(damageBy)
		local real = {}
		for p, d in damageBy do if type(p) ~= "table" then real[p] = d end end
		return drops(real)
	end
end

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
	boss.rates[player] = boss.rates[player] or services.EconomyService.RewardRate(player)
	boss.contribution[player] = (boss.contribution[player] or 0) + boss.hp
	boss.hp = 0
	services.BattleService.kill(boss, { owner = player })
	return "boss morto"
end

-- diagnóstico do balanceamento: monta um cenário e recarrega a ilha. APAGA ninhos/dragões do save de teste!
-- spec = { nests = { {"fire","normal"}, {"light","great"} }, tier = 1, regions = {balcony=true}, upgrades = {...} }
-- spec.bots = { spec, ... } (até 7: plots 2 a 8) | spec.pvp = false desliga briga entre jogadores
-- spec.passes = true mantém os passes de Robux do save (padrão: jogador grátis)
-- cada ninho vai numa placa de altar (Altar1..6) com um dragão novo daquela espécie/qualidade.
function commands.claim(player, index) -- pega o plot sem clicar no PLAY do menu (personagem nasce no checkpoint)
	return services.PlotService.Claim(player, index or 1)
end

function commands.scenario(player, spec)
	local Species = require(game:GetService("ReplicatedStorage").Shared.Data.Species)
	clearBots()
	services.PlotService.Release(player)
	ignorePasses = not spec.passes
	Economy.newbieProtection = if spec.pvp == false then math.huge else 0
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
	configure(player, spec)
	PlayerData.Set(player, "boosts", { gold = 0, xp = 0 })
	local ok, err = services.PlotService.Claim(player, 1)
	for i, s in spec.bots or {} do addBot(i + 1, s) end
	return ok, err
end

-- acelera luta, ninhos e respawns: T:Invoke("speed", 5). Volta pro normal com 1 (ou reiniciando o Play).
function commands.speed(_player, speed)
	Clock.setSpeed(speed or 1)
	return Clock.speed
end

-- ouro e XP ganhos em N segundos DE JOGO (o que entrou de verdade, com todos os bônus ativos)
function commands.measure(player, seconds)
	local x, k = PlayerData.Get(player, "xp"), PlayerData.Get(player, "stats.kills")
	local economy, gold = services.EconomyService, 0
	local botGold = {}
	for i in bots do botGold[i] = 0 end
	local addGold = economy.AddGold
	economy.AddGold = function(p, amount, kind) -- só ouro de luta: prêmio de quest/passe estraga a medição
		if kind == nil or kind == "Boss" then
			local i = table.find(bots, p)
			if i then botGold[i] += amount elseif p == player then gold += amount end
		end
		return addGold(p, amount, kind)
	end
	Clock.wait(seconds or 60)
	economy.AddGold = addGold
	return { boss = workspace:GetAttribute("BossAlive"), gold = gold, bots = botGold, xp = PlayerData.Get(player, "xp") - x,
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

function commands.social(player) -- bônus social atual (amigos/party no servidor) e o multiplicador de ouro
	local total, base = services.EconomyService.Multiplier(player, "gold")
	return `social +{services.EconomyService.SocialBonus(player) * 100}% | ouro x{total} (base x{base}) | PartyId "{player.PartyId}"`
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

-- regiões das tropas sem abrir o painel: T:Invoke("troops", { islands = true })  (volta: { balcony = true })
function commands.troops(player, regions)
	return services.BattleService.HandleTroops(player, "config", "nearest", regions or { balcony = true })
end

-- troca os ninhos do plot por ninho de fogo com dragão de fogo (testar o dragão animado): T:Invoke("fireNest")
function commands.fireNest(player)
	local buildings = PlayerData.Get(player, "buildings")
	local n = 0
	for slot, b in buildings do
		if b.id:match("Nest$") and b.id ~= "breedingNest" then
			n += 1
			PlayerData.Set(player, "dragons.testFire" .. n, { species = "fire", quality = "normal", obtainedAt = os.time() })
			PlayerData.Set(player, "buildings." .. slot, { id = "fireNest", level = b.level, dragon = "testFire" .. n })
		end
	end
	local plot = services.PlotService.GetPlot(player)
	local index = plot and table.find(services.PlotService.GetPlots(), plot) or 1
	services.PlotService.Release(player)
	services.PlotService.Claim(player, index)
	return n .. " ninho(s) agora de fogo"
end

function M.Init(all)
	services = all
end

function M.Start()
	if not RunService:IsStudio() then return end -- jogo publicado: nada disso existe
	ignoreBots()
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
