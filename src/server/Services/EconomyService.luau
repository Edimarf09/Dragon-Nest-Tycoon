-- Ouro e XP. TODO ganho do jogo passa por M.Earn (fórmula única). Compra/reembolso usam AddGold (sem bônus).
-- Fórmula: Y = X × (100% + A + B + C + D)
--   A = upgrade de ouro (goldPerKill / xpPerKill)   B = passe permanente x2 (+100%)
--   C = buff temporário do mapa (workspace attribute GoldBuff / XpBuff, ex. 0.5 = +50%)
--   D = boost temporário de Robux: save boosts.gold/xp = segundos restantes (+100%; só corre online)
-- Sobra decimal fica guardada e soma no próximo ganho. Também mede ganho/min (média de 5 min):
-- player attributes GoldPerMin/XpPerMin (pro HUD) e M.BaseRate = só com A+B (ganho offline, pacotes de ouro).
local Players = game:GetService("Players")
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Upgrades = require(game:GetService("ReplicatedStorage").Shared.Data.Upgrades)
local Premium = require(game:GetService("ReplicatedStorage").Shared.Data.Premium)

local WINDOW = 300 -- segundos da média do ganho/min

local M = {}
local PremiumService
local KIND = {
	gold = { upgrade = "goldPerKill", pass = "goldX2", map = "GoldBuff", attr = "GoldPerMin", boostAttr = "GoldBoost" },
	xp = { upgrade = "xpPerKill", pass = "xpX2", map = "XpBuff", attr = "XpPerMin", boostAttr = "XpBoost" },
}
local carry = {} -- [Player] = { gold = 0.25, xp = 0 }
local history = {} -- [Player] = { gold = { {t, total, base}, ... }, xp = {...}, joined = t }

function M.AddGold(player: Player, amount: number)
	if not PlayerData.IsLoaded(player) then return end
	PlayerData.Increment(player, "gold", amount)
	PlayerData.Increment(player, "stats.goldEarned", amount)
end

function M.AddXp(player: Player, amount: number)
	if not PlayerData.IsLoaded(player) then return end
	PlayerData.Increment(player, "xp", amount)
end

-- bônus de um upgrade do player: nível × perLevel (Shared.Data.Upgrades). 0 se não comprou.
function M.UpgradeBonus(player: Player, id: string): number
	if not PlayerData.IsLoaded(player) then return 0 end
	return (PlayerData.Get(player, "upgrades." .. id) or 0) * Upgrades[id].perLevel
end

-- multiplicadores: base = 100% + A + B (permanentes) | total = base + C + D (temporários)
function M.Multiplier(player: Player, kind: string): (number, number)
	local k = KIND[kind]
	local base = 1 + M.UpgradeBonus(player, k.upgrade) + (if PremiumService.Has(player, k.pass) then 1 else 0)
	local boosted = (PlayerData.Get(player, "boosts." .. kind) or 0) > 0
	local temp = (workspace:GetAttribute(k.map) or 0) + (if boosted then 1 else 0)
	return base + temp, base
end

-- ganho do jogo (kill, construção, quest, boss...): aplica a fórmula e entrega. Retorna o que entregou.
function M.Earn(player: Player, kind: string, amount: number): number
	if not PlayerData.IsLoaded(player) or amount <= 0 then return 0 end
	local total, base = M.Multiplier(player, kind)
	local c = carry[player] or { gold = 0, xp = 0 }
	carry[player] = c
	local exact = amount * total + c[kind]
	local whole = math.floor(exact)
	c[kind] = exact - whole
	if whole > 0 then
		if kind == "gold" then M.AddGold(player, whole) else M.AddXp(player, whole) end
	end
	local h = history[player]
	if h then table.insert(h[kind], { os.clock(), amount * total, amount * base }) end
	return whole
end

-- ganho por minuto (média dos últimos 5 min): total (com tudo) e base (só A+B)
local function rate(player, kind): (number, number)
	local h = history[player]
	if not h then return 0, 0 end
	local now = os.clock()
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

-- usa um item de boost do inventário: soma o tempo (Shared.Data.Premium products.<key>.boost)
function M.UseBoost(player: Player, key: string): (boolean, string?)
	local def = Premium.products[key]
	if not (def and def.boost) then return false, "invalid" end
	if (PlayerData.Get(player, "items." .. key) or 0) < 1 then return false, "no item" end
	PlayerData.Increment(player, "items." .. key, -1)
	for kind, s in def.boost do PlayerData.Increment(player, "boosts." .. kind, s) end
	return true
end

function M.Init(all)
	PremiumService = all.PremiumService
end

function M.Start()
	local function join(player)
		history[player] = { gold = {}, xp = {}, joined = os.clock() }
	end
	Players.PlayerAdded:Connect(join)
	for _, p in Players:GetPlayers() do join(p) end
	Players.PlayerRemoving:Connect(function(player)
		carry[player], history[player] = nil, nil
	end)
	task.spawn(function()
		local ticks = 0
		while true do
			task.wait(1)
			ticks += 1
			local tick5 = ticks % 5 == 0
			for player in history do
				if not PlayerData.IsLoaded(player) then continue end
				for kind, k in KIND do
					local left = PlayerData.Get(player, "boosts." .. kind) or 0
					if left > 0 then PlayerData.Set(player, "boosts." .. kind, left - 1) end -- só online
					player:SetAttribute(k.boostAttr, if left > 1 then left - 1 else nil) -- HUD: tempo restante
					if tick5 then player:SetAttribute(k.attr, math.floor(rate(player, kind))) end
				end
			end
		end
	end)
end

return M
