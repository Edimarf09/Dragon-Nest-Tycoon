-- HUD: ouro (centro superior), barra de XP fina com o nível (embaixo), botão de menu (canto inferior direito).
-- Visual no editor: StarterGui.HUD. Lê os atributos Gold/Xp do player (o servidor escreve, o client só lê).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Levels = require(ReplicatedStorage:WaitForChild("Shared").Data.Levels)

local player = Players.LocalPlayer
local M = {}
local controllers

function M.Init(all)
	controllers = all
end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge) -- chega quando o personagem nasce

	local function updateGold()
		hud.Gold.Text = tostring(player:GetAttribute("Gold") or 0)
	end
	local function updateXp()
		local level, have, need = Levels.fromXp(player:GetAttribute("Xp") or 0)
		hud.XpBar.Level.Text = tostring(level)
		TweenService:Create(hud.XpBar.Fill, TweenInfo.new(0.3), { Size = UDim2.fromScale(have / need, 1) }):Play()
	end
	player:GetAttributeChangedSignal("Gold"):Connect(updateGold)
	player:GetAttributeChangedSignal("Xp"):Connect(updateXp)
	updateGold()
	updateXp()

	-- menu: por enquanto só Settings (reaproveita o painel do menu inicial)
	hud.MenuButton.Activated:Connect(function()
		hud.Menu.Visible = not hud.Menu.Visible
	end)
	hud.Menu.Settings.Activated:Connect(function()
		hud.Menu.Visible = false
		local mainMenu = player.PlayerGui.MainMenu
		mainMenu.Home.Visible = false
		mainMenu.ChoosePlot.Visible = false
		mainMenu.Enabled = true
		controllers.SettingsController.Open(function()
			mainMenu.Enabled = false
		end)
	end)
end

return M
