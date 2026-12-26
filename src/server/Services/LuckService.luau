-- Sortes do jogador (Shared.Data.Luck; cofre "Sistema de sorte"). Fontes somadas:
--   upgrade de ouro (Upgrades.<kind.upgrade>) + passes (grants luck_<sorte>) + poção ativa + sorte do servidor.
-- Poção: item de boost (Premium products.<key>.boost = { luck_<sorte> = segundos }), usada pelo EconomyService.UseBoost;
-- aqui o tempo corre (só online). Sorte do servidor: atributo workspace.ServerLuckUntil (GetServerTimeNow).
-- Pro client (mostrar chances com a sorte): atributo Luck_<sorte> no jogador, atualizado a cada segundo.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Luck = require(ReplicatedStorage.Shared.Data.Luck)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}
local EconomyService, PremiumService

function M.Get(player: Player, kind: string): number
	local def = Luck.kinds[kind]
	if typeof(player) ~= "Instance" or not PlayerData.IsLoaded(player) then return 1 end -- jogador falso do Test
	local n = 1 + EconomyService.UpgradeBonus(player, def.upgrade) + PremiumService.Bonus(player, "luck_" .. kind)
	if (PlayerData.Get(player, "boosts.luck_" .. kind) or 0) > 0 then n += Luck.potion end
	if (workspace:GetAttribute("ServerLuckUntil") or 0) > workspace:GetServerTimeNow() then n += Luck.server end
	return math.min(n, def.cap)
end

-- alguém comprou: todo mundo do servidor ganha sorte por Luck.serverTime (compras somam o tempo)
function M.AddServerLuck()
	local now = workspace:GetServerTimeNow()
	workspace:SetAttribute("ServerLuckUntil", math.max(workspace:GetAttribute("ServerLuckUntil") or 0, now) + Luck.serverTime)
end

function M.Init(all)
	EconomyService = all.EconomyService
	PremiumService = all.PremiumService
end

function M.Start()
	while true do
		task.wait(1)
		for _, player in Players:GetPlayers() do
			if not PlayerData.IsLoaded(player) then continue end
			for kind in Luck.kinds do
				local path = "boosts.luck_" .. kind
				local left = PlayerData.Get(player, path) or 0
				if left > 0 then PlayerData.Set(player, path, left - 1) end -- poção só corre online
				local n = M.Get(player, kind)
				player:SetAttribute("Luck_" .. kind, if n > 1 then n else nil)
			end
		end
	end
end

return M
