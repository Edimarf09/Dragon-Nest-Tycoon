-- Painel TROOPS (StarterGui.HUD.TroopPanel): foco, regiões e o botão de atacar um jogador.
-- O client só pede; o servidor (BattleService, remote Troops) valida cooldown, party e novato.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Window = require(script.Parent.Parent.Classes.Window)
local TroopModes = require(ReplicatedStorage:WaitForChild("Shared").Data.TroopModes)

local player = Players.LocalPlayer
local M = {}

function M.Init(_all) end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge)
	local panel = hud.TroopPanel
	local window = Window.new(panel)
	local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Troops")
	local focus, regions = "nearest", { balcony = true } -- o servidor carrega o salvo; aqui é o padrão visual

	local function status(text: string)
		panel.Status.Text = text
	end

	local buttons = {}
	local function refresh()
		panel.Focus.Text = TroopModes.focusNames[focus]
		for region, b in buttons do
			b.BackgroundColor3 = if regions[region] then Color3.fromRGB(70, 180, 90) else Color3.fromRGB(90, 90, 100)
		end
	end
	local function save()
		local ok, err = remote:InvokeServer("config", focus, regions)
		if not ok then status(err) end
	end

	panel.Focus.Activated:Connect(function()
		local i = table.find(TroopModes.focus, focus)
		focus = TroopModes.focus[i % #TroopModes.focus + 1]
		refresh()
		save()
	end)
	for i, region in TroopModes.regions do
		local b = panel.Regions.RegionTemplate:Clone()
		b.Name, b.Text, b.LayoutOrder, b.Visible = region, TroopModes.regionNames[region], i, true
		b.Parent = panel.Regions
		buttons[region] = b
		b.Activated:Connect(function()
			regions[region] = if regions[region] then nil else true
			if not next(regions) then regions[region] = true end -- pelo menos uma região
			refresh()
			save()
		end)
	end

	-- lista de jogadores pra atacar (usa o foco/regiões atuais)
	local function rebuild()
		for _, c in panel.Players:GetChildren() do
			if c:IsA("TextButton") and c.Name ~= "PlayerTemplate" then c:Destroy() end
		end
		for _, other in Players:GetPlayers() do
			if other == player then continue end
			local b = panel.Players.PlayerTemplate:Clone()
			b.Name, b.Text, b.Visible = other.Name, other.DisplayName, true
			b.Parent = panel.Players
			b.Activated:Connect(function()
				local ok, err = remote:InvokeServer("attack", other, focus, regions)
				status(if ok then "Attacking " .. other.DisplayName .. "!" else err)
			end)
		end
	end
	Players.PlayerAdded:Connect(rebuild)
	Players.PlayerRemoving:Connect(function() task.defer(rebuild) end)
	rebuild()

	function M.Toggle()
		if window:toggle() then status("") end
	end
	-- bancada à esquerda do plot (ProximityPrompt "TroopsBench"); afastou = fecha. Controle: atalho D-pad continua
	ProximityPromptService.PromptTriggered:Connect(function(prompt) if prompt.Name == "TroopsBench" and not window:isShown() then M.Toggle() end end)
	ProximityPromptService.PromptHidden:Connect(function(prompt) if prompt.Name == "TroopsBench" then window:close() end end)
	panel.Close.Activated:Connect(function()
		window:close()
	end)

	-- carrega o que está salvo no servidor
	local ok, saved = pcall(remote.InvokeServer, remote, "get")
	if ok and saved then focus, regions = saved.focus, saved.regions end
	refresh()
end

return M
