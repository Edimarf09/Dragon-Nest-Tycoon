-- Ouro e XP. Ouro SÓ vem de matar bichos (parte 4); construções custam ouro e dão XP uma vez.
-- Ilha e dragões não geram ouro passivo. Bônus social e divisão do roubo entram depois.
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Upgrades = require(game:GetService("ReplicatedStorage").Shared.Data.Upgrades)

local M = {}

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

function M.Init(_all) end
function M.Start() end

return M
