-- Ilha central (Workspace.Hub) e os portais. O 3D é feito no EDITOR; aqui só a lógica.
-- Estrutura esperada (pode decorar à vontade, só manter os nomes):
--   PlotTemplate.PortalPad.Portal (BasePart)  encostar = vai pra ilha central
--   Hub.Arrival (BasePart)                    onde chega na ilha (longe do portal, pra não voltar sem querer)
--   Hub.Portal (BasePart)                     encostar = volta pro checkpoint do SEU plot
--   Hub.EggShop: ProximityPrompt com esse nome (o client abre a janela). Meio da ilha = NPCs de quest (futuro)
--   PlotTemplate.Bench: bancada à esquerda do plot, ProximityPrompts UpgradesBench, TroopsBench, QuestBoard,
--   PassBench, RobuxShop
local Players = game:GetService("Players")
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)

local M = {}
local busy = {} -- [Player] = true: acabou de teleportar (o Touched dispara várias vezes)

local function teleport(player: Player, cf: CFrame)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if busy[player] or not hum or hum.Health <= 0 then return end
	busy[player] = true
	pcall(player.RequestStreamAroundAsync, player, cf.Position, 5) -- carrega o destino antes (StreamingEnabled)
	if char.Parent then char:PivotTo(cf + Vector3.yAxis * 4) end
	task.delay(2, function() busy[player] = nil end)
end

local function onTouch(part: BasePart, fn: (Player) -> ())
	part.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if player then fn(player) end
	end)
end

local PlotService
function M.Init(all)
	PlotService = all.PlotService
end

function M.Start() -- depois do Init de todos: os plots já foram criados (PlotService.Init)
	local hub = workspace:WaitForChild("Hub")
	local arrival = hub:WaitForChild("Arrival")
	onTouch(hub:WaitForChild("Portal"), function(player)
		local plot = PlotService.GetPlot(player)
		if plot then teleport(player, plot.checkpoint.CFrame) end
	end)
	for _, plot in PlotService.GetPlots() do
		onTouch(plot.model:WaitForChild("PortalPad"):WaitForChild("Portal"), function(player)
			teleport(player, arrival.CFrame)
		end)
		local robux = plot.model:FindFirstChild("RobuxShop", true)
		if robux then robux.Enabled = Config.premiumShop end -- loja de Robux desligada = balcão sem botão
	end
	Players.PlayerRemoving:Connect(function(player) busy[player] = nil end)
end

return M
