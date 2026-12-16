-- Ouro e XP: tick de produção, bônus social (amigos/party), divisão do ouro roubado.
-- Por enquanto: renda base de teste + ouro offline. Dragões, bônus e roubo entram depois.
local Economy = require(game.ReplicatedStorage.Shared.Data.Economy)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local BASE_GOLD_PER_SEC = 1 -- provisório: renda da ilha sem dragões

local M = {}
local DataService, PlotService

-- Quanto o plot produz por segundo. Hoje: renda base. Depois: + dragões da ilha.
function M.PlotIncome(_plot): number
	return BASE_GOLD_PER_SEC
end

function M.AddGold(player: Player, amount: number)
	if not PlayerData.IsLoaded(player) then return end
	PlayerData.Increment(player, "gold", amount)
	PlayerData.Increment(player, "stats.goldEarned", amount)
end

function M.Init(all)
	DataService = all.DataService
	PlotService = all.PlotService
end

function M.Start()
	-- ouro offline: tempo fora (com limite) × renda
	DataService.OnLoaded(function(player)
		local last = PlayerData.Get(player, "lastOnline")
		if last > 0 then
			local away = math.min(os.time() - last, Economy.offlineGoldCapHours * 3600)
			M.AddGold(player, math.floor(away * BASE_GOLD_PER_SEC))
		end
	end)

	-- o PLOT produz, o DONO recebe. Sem plot = sem renda.
	while true do
		task.wait(1)
		for _, plot in PlotService.GetPlots() do
			local owner = PlotService.GetOwner(plot)
			if owner then
				M.AddGold(owner, M.PlotIncome(plot))
			end
		end
	end
end

return M
