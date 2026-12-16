-- Ouro e XP. Ouro SÓ vem de matar bichos (parte 4); construções custam ouro e dão XP uma vez.
-- Ilha e dragões não geram ouro passivo. Bônus social e divisão do roubo entram depois.
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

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

function M.Init(_all) end
function M.Start() end

return M
