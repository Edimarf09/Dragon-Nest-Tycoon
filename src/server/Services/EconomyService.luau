-- Ouro e XP. TODO ganho do jogo passa por M.Earn (fórmula única). Compra/reembolso usam AddGold (sem bônus).
-- Fórmula: Y = X × (100% + A) × (100% + B + C + D + E). A multiplica à parte: o x2 de Robux dobra sempre.
--   A = upgrade de ouro (goldPerKill / xpPerKill)   B = passe permanente x2 (+100%)
--   C = buff temporário do mapa (workspace attribute GoldBuff / XpBuff, ex. 0.5 = +50%)
--   D = boost temporário de Robux: save boosts.gold/xp = segundos restantes (+100%; só corre online)
--   E = bônus social (só ouro): +5% por amigo do Roblox no servidor, +1% por membro da party aqui (party de 4 = +4%)
-- Sobra decimal fica guardada e soma no próximo ganho. Também mede ganho/min (média de 5 min):
-- player attributes GoldPerMin/XpPerMin (pro HUD) e M.BaseRate = só com A+B (ganho offline, pacotes de ouro).
local Players = game:GetService("Players")
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Clock = require(script.Parent.Parent.Clock)
local Upgrades = require(game:GetService("ReplicatedStorage").Shared.Data.Upgrades)
local Premium = require(game:GetService("ReplicatedStorage").Shared.Data.Premium)
local Economy = require(game:GetService("ReplicatedStorage").Shared.Data.Economy)

local WINDOW = 300 -- segundos da média do ganho/min

local OFFLINE_BASE = 3600 -- ganho offline: 1 h de base (+ upgrade offlineTime + maior passe offline)

local M = {}
local PremiumService, DataService, QuestService, Analytics
local KIND = {
	gold = { upgrade = "goldPerKill", pass = "goldX2", map = "GoldBuff", attr = "GoldPerMin", boostAttr = "GoldBoost" },
	xp = { upgrade = "xpPerKill", pass = "xpX2", map = "XpBuff", attr = "XpPerMin", boostAttr = "XpBoost" },
}
local carry = {} -- [Player] = { gold = 0.25, xp = 0 }
local history = {} -- [Player] = { gold = { {t, total, base}, ... }, xp = {...}, joined = t }
local friends = {} -- [Player] = { [Player] = true }: amigos no servidor (IsFriendsWithAsync espera a web: checa 1× ao entrar)

-- E da fórmula: amigos aqui × 5% + membros da party aqui × 1% (sozinho na party não conta)
function M.SocialBonus(player: Player): number
	local n = 0
	for _ in friends[player] or {} do n += 1 end
	local party = 0
	if player.PartyId ~= "" then
		for _, other in Players:GetPlayers() do
			if other.PartyId == player.PartyId then party += 1 end
		end
	end
	return n * Economy.friendGoldBonus + (if party > 1 then party * Economy.partyGoldBonus else 0)
end

-- kind = de onde veio (telemetria): Gameplay (padrão), Boss, Offline, IAP, Season
function M.AddGold(player: Player, amount: number, kind: string?)
	if not PlayerData.IsLoaded(player) then return end
	PlayerData.Increment(player, "gold", amount)
	PlayerData.Increment(player, "stats.goldEarned", amount)
	Analytics.Economy(player, "Gold", "Source", amount, PlayerData.Get(player, "gold"), kind or "Gameplay")
end

function M.AddXp(player: Player, amount: number, kind: string?)
	if not PlayerData.IsLoaded(player) then return end
	local before = PlayerData.Get(player, "xp")
	PlayerData.Increment(player, "xp", amount)
	Analytics.Economy(player, "XP", "Source", amount, before + amount, kind or "Gameplay")
	Analytics.XpChanged(player, before, before + amount)
end

-- gasta ouro (loja, construção, Soul Bond...). false = não tem. what = o que comprou (telemetria)
function M.Spend(player: Player, amount: number, what: string): boolean
	if not PlayerData.IsLoaded(player) or PlayerData.Get(player, "gold") < amount then return false end
	PlayerData.Increment(player, "gold", -amount)
	Analytics.Economy(player, "Gold", "Sink", amount, PlayerData.Get(player, "gold"), "Shop", what)
	return true
end

function M.UpgradeLevel(player: Player, id: string): number
	return PlayerData.IsLoaded(player) and PlayerData.Get(player, "upgrades." .. id) or 0
end

-- bônus de um upgrade do player (Shared.Data.Upgrades): soma, ou composto se mult. 0 se não comprou.
function M.UpgradeBonus(player: Player, id: string): number
	local def, level = Upgrades[id], M.UpgradeLevel(player, id)
	return if def.mult then (1 + def.perLevel) ^ level - 1 else level * def.perLevel
end

-- multiplicadores: base = (1+A) × (1+B) (permanentes) | total = (1+A) × (1+B+C+D+E) (com os temporários)
function M.Multiplier(player: Player, kind: string): (number, number)
	local k = KIND[kind]
	local upgrade = 1 + M.UpgradeBonus(player, k.upgrade)
	local pass = 1 + (if PremiumService.Has(player, k.pass) then 1 else 0)
	local boosted = (PlayerData.Get(player, "boosts." .. kind) or 0) > 0
	local temp = (workspace:GetAttribute(k.map) or 0) + (if boosted then 1 else 0) + (if kind == "gold" then M.SocialBonus(player) else 0)
	return upgrade * (pass + temp), upgrade * pass
end

-- ganho do jogo (kill, construção, quest, boss...): aplica a fórmula e entrega. Retorna o que entregou.
function M.Earn(player: Player, kind: string, amount: number, spike: boolean?): number
	if not PlayerData.IsLoaded(player) or amount <= 0 then return 0 end
	local total, base = M.Multiplier(player, kind)
	local c = carry[player] or { gold = 0, xp = 0 }
	carry[player] = c
	local exact = amount * total + c[kind]
	local whole = math.floor(exact)
	c[kind] = exact - whole
	if whole > 0 then
		if kind == "gold" then
			M.AddGold(player, whole, if spike then "Boss" else nil)
			QuestService.Track(player, "goldEarned", whole)
		else
			M.AddXp(player, whole, if spike then "Boss" else nil)
		end
	end
	local h = history[player]
	-- spike = ganho raro (boss): conta no ganho/min do HUD, mas NÃO na renda base (offline e pacotes de ouro)
	if h then table.insert(h[kind], { Clock.now(), amount * total, if spike then 0 else amount * base }) end
	return whole
end

-- ganho por minuto (média dos últimos 5 min): total (com tudo) e base (só A+B)
local function rate(player, kind): (number, number)
	local h = history[player]
	if not h then return 0, 0 end
	local now = Clock.now()
	local list = h[kind]
	while list[1] and now - list[1][1] > WINDOW do table.remove(list, 1) end
	local total, base = 0, 0
	for _, e in list do total += e[2] base += e[3] end
	local minutes = math.clamp(now - h.joined, 60, WINDOW) / 60 -- acabou de entrar: não infla
	return total / minutes, base / minutes
end

-- renda base por minuto (sem boosts temporários): ganho offline e tamanho dos pacotes de ouro
function M.BaseRate(player: Player, kind: string): number
	local _, base = rate(player, kind)
	return base
end

-- pacote de ouro: N minutos da renda base (a maior entre a sessão atual e a última salva), com piso
local PACK_MIN_RATE = 100 -- ouro/min mínimo (novato não compra pacote minúsculo). PROVISÓRIO
local function packRate(player: Player): number
	return math.max(M.BaseRate(player, "gold"), PlayerData.Get(player, "offlineRate") or 0, PACK_MIN_RATE)
end
function M.PackGold(player: Player, minutes: number): number
	return math.floor(packRate(player) * minutes)
end

-- prêmios (quests, passe, Great Boss) valem N minutos da renda do jogador: nunca viram troco nem pulam o começo.
-- piso baixo (≈ renda do novato sem upgrade), senão quem acabou de entrar ganharia 0
local REWARD_MIN_RATE = 50
function M.RewardRate(player: Player): number
	return math.max(M.BaseRate(player, "gold"), PlayerData.Get(player, "offlineRate") or 0, REWARD_MIN_RATE)
end

-- usa um item de boost do inventário: soma o tempo (Shared.Data.Premium products.<key>.boost)
function M.UseBoost(player: Player, key: string): (boolean, string?)
	local def = Premium.products[key]
	if not (def and def.boost) then return false, "invalid" end
	if (PlayerData.Get(player, "items." .. key) or 0) < 1 then return false, "no item" end
	PlayerData.Increment(player, "items." .. key, -1)
	for kind, s in def.boost do PlayerData.Increment(player, "boosts." .. kind, s) end
	return true
end

-- limite do ganho offline em segundos
function M.OfflineCap(player: Player): number
	return OFFLINE_BASE + M.UpgradeBonus(player, "offlineTime") + PremiumService.Max(player, "offlineCap")
end

-- voltou: ganha offlineShare (30%) da renda base salva pelo tempo fora (até o limite). Direto no ouro (já tem os bônus permanentes).
function M.PayOffline(player: Player, last: number)
	local rate = PlayerData.Get(player, "offlineRate")
	if last <= 0 or rate <= 0 then return end
	local away = os.time() - last
	if away < 60 then return end
	local cap = M.OfflineCap(player)
	local gold = math.floor(rate * Economy.offlineShare * math.min(away, cap) / 60)
	if gold <= 0 then return end
	M.AddGold(player, gold, "Offline")
	local notify = game:GetService("ReplicatedStorage").Remotes:FindFirstChild("Notify")
	local function hours(s) return string.format("%dh%02d", s // 3600, s % 3600 // 60) end
	if notify then
		notify:FireClient(player, `While you were away: +{gold} gold ({hours(math.min(away, cap))} of {hours(cap)} max)`)
	end
end

function M.Init(all)
	PremiumService = all.PremiumService
	DataService = all.DataService
	QuestService = all.QuestService
	Analytics = all.Analytics
end

function M.Start()
	DataService.OnLoaded(function(player)
		local last = PlayerData.Get(player, "lastOnline") -- lê já: o loop abaixo atualiza a cada 5 s
		task.wait(3) -- passes do Roblox carregando (PremiumService) + HUD pronto pro aviso
		if player.Parent and PlayerData.IsLoaded(player) then M.PayOffline(player, last) end
	end)
	local function join(player)
		history[player] = { gold = {}, xp = {}, joined = Clock.now() }
		friends[player] = {}
		for _, other in Players:GetPlayers() do
			if other == player then continue end
			task.spawn(function()
				local ok, yes = pcall(player.IsFriendsWithAsync, player, other.UserId)
				if ok and yes and friends[player] and friends[other] then
					friends[player][other], friends[other][player] = true, true
				end
			end)
		end
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do join(p) end
	Players.PlayerRemoving:Connect(function(player)
		carry[player], history[player], friends[player] = nil, nil, nil
		for _, list in friends do list[player] = nil end
	end)
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(1)
			ticks += 1
			local tick5 = ticks % 5 == 0
			for player in history do
				if not PlayerData.IsLoaded(player) then continue end
				PlayerData.Increment(player, "stats.playSeconds", 1) -- tempo de jogo (marcos da telemetria)
				for kind, k in KIND do
					local left = PlayerData.Get(player, "boosts." .. kind) or 0
					if left > 0 then PlayerData.Set(player, "boosts." .. kind, left - 1) end -- só online
					player:SetAttribute(k.boostAttr, if left > 1 then left - 1 else nil) -- HUD: tempo restante
					if tick5 then player:SetAttribute(k.attr, math.floor(rate(player, kind))) end
				end
				if tick5 then
					local social = math.round(M.SocialBonus(player) * 100) -- HUD: amigos + party somados, em %
					player:SetAttribute("SocialBonus", if social > 0 then social else nil)
					PlayerData.Set(player, "lastOnline", os.time()) -- caiu o servidor: conta a partir daqui
					local h = history[player]
					if Clock.now() - h.joined >= 60 then -- sessão curta não derruba a renda salva
						PlayerData.Set(player, "offlineRate", M.BaseRate(player, "gold"))
					end
					player:SetAttribute("GoldPackRate", packRate(player)) -- tela de compra mostra quanto vem (mesma conta)
				end
			end
		end
	end)
end

return M
