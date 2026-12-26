-- Cria os 8 plots do octógono, entrega um plot por player e cuida do spawn no checkpoint.
-- O personagem só nasce depois que o player tem plot (CharacterAutoLoads = false).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Plot = require(script.Parent.Parent.Classes.Plot)

local M = {}
local plots = {} -- [index] = Plot
local plotOf = {} -- [Player] = Plot   (lado player → plot; o lado plot → player é plot.owner)
local watched = {} -- [Player] = true  (já tem o respawn configurado)
local claimedHooks, releasedHooks = {}, {}

-- Avisos pra outros services (ex.: BuildService monta/limpa as construções do plot)
function M.OnClaimed(fn: (Player, any) -> ())
	table.insert(claimedHooks, fn)
end
function M.OnReleased(fn: (Player, any) -> ())
	table.insert(releasedHooks, fn)
end

function M.GetPlots()
	return plots
end

-- Relação 1 ↔ 1: GetPlot(player) e GetOwner(plot) sempre batem.
function M.GetPlot(player: Player)
	return plotOf[player]
end

function M.GetOwner(plot): Player?
	return plot.owner
end

-- Solta o plot do player: limpa OS DOIS lados juntos.
function M.Release(player: Player)
	local plot = plotOf[player]
	if not plot then return end
	plotOf[player] = nil
	for _, fn in releasedHooks do fn(player, plot) end
	plot:release()
end

-- Respawn manual (CharacterAutoLoads está desligado): renasce no checkpoint do plot.
local function watchDeaths(player: Player)
	if watched[player] then return end
	watched[player] = true
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid").Died:Connect(function()
			task.wait(Players.RespawnTime)
			if player.Parent == Players and M.GetPlot(player) then
				player:LoadCharacterAsync()
			end
		end)
	end)
end

function M.Claim(player: Player, index: number): (boolean, string?)
	local plot = plots[index]
	if not plot then return false, "invalid plot" end
	if not plot:isFree() then return false, "plot taken" end
	if plotOf[player] then return false, "you already have a plot" end
	plotOf[player] = plot
	plot:claim(player)
	for _, fn in claimedHooks do fn(player, plot) end
	watchDeaths(player)
	player.ReplicationFocus = nil -- agora o streaming segue o personagem
	player:LoadCharacterAsync()
	return true
end

function M.Init(_all)
	Players.CharacterAutoLoads = false

	-- O plot PAI (visual) fica solto no mapa: Workspace.PlotTemplate (ou em ServerStorage).
	-- A cópia é encaixada pelo pivot do pai (centro da Base), então a posição dele não importa.
	-- Workspace.Plots.Plot1..N = marcadores de posição. Aqui cada marcador vira uma cópia do pai.
	local template = game:GetService("ServerStorage"):FindFirstChild("PlotTemplate")
		or workspace:WaitForChild("PlotTemplate")
	local folder = workspace:WaitForChild("Plots")
	local i = 1
	while folder:FindFirstChild("Plot" .. i) do
		local marker = folder["Plot" .. i]
		local model = template:Clone()
		model.Name = marker.Name
		model:PivotTo(marker.CFrame)
		marker:Destroy()
		model.Parent = folder
		plots[i] = Plot.new(model, i)
		i += 1
	end
	if template:IsDescendantOf(workspace) then
		template:Destroy() -- esquecido no mapa: some durante o jogo
	end
	assert(#plots > 0, "Workspace.Plots não tem nenhum marcador Plot1, Plot2...")

	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local claim = Instance.new("RemoteFunction")
	claim.Name = "ClaimPlot"
	claim.OnServerInvoke = function(player, index)
		if typeof(index) ~= "number" then return false, "invalid" end -- nunca confiar no client
		-- só depois que o device terminou de carregar (e passou o anúncio, se houver)
		if player.Presence ~= Enum.PlayerPresence.Connected then return false, "still loading" end
		if not require(script.Parent.Parent.Data.PlayerData).IsLoaded(player) then return false, "still loading" end -- save ainda vindo
		return M.Claim(player, index)
	end
	claim.Parent = remotes
end

function M.Start()
	-- No menu ainda não existe personagem. 2 momentos:
	--   tela inicial: streaming num ponto vazio do céu (MenuCamera.SkyFocus) → nenhuma ilha baixa no menu;
	--   escolher plot: o client avisa (MenuStage "choose") e o streaming vai pro centro, baixando as ilhas.
	local menuCamera = workspace:WaitForChild("MenuCamera")
	local menuCenter, skyFocus = menuCamera:WaitForChild("Center"), menuCamera:WaitForChild("SkyFocus")
	local function focusMenu(player)
		if not plotOf[player] then
			player.ReplicationFocus = skyFocus
		end
	end
	local stage = Instance.new("RemoteEvent")
	stage.Name = "MenuStage"
	stage.OnServerEvent:Connect(function(player, where)
		if plotOf[player] then return end -- já está jogando: o streaming segue o personagem
		player.ReplicationFocus = if where == "choose" then menuCenter else skyFocus
	end)
	stage.Parent = ReplicatedStorage:WaitForChild("Remotes")
	Players.PlayerAdded:Connect(focusMenu)
	for _, player in Players:GetPlayers() do
		focusMenu(player)
	end

	Players.PlayerRemoving:Connect(function(player)
		M.Release(player)
		watched[player] = nil
	end)

end

return M
