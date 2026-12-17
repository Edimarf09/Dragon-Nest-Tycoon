-- HUD: ouro (centro superior), barra de XP na base da tela com a caixa do nível à esquerda, botões no meio da direita (🎒 inventário, ⚔️ tropas, ⚙️ settings).
-- Visual no editor: StarterGui.HUD. Lê os atributos Gold/Xp do player (o servidor escreve, o client só lê).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Levels = require(ReplicatedStorage:WaitForChild("Shared").Data.Levels)
local Config = require(ReplicatedStorage.Shared.Config)

local BUTTONS = { "InventoryButton", "TroopsButton", "SettingsButton" } -- ordem da esquerda pra direita / de cima pra baixo
local GAP = 68 -- px entre os botões

local player = Players.LocalPlayer
local M = {}
local controllers

function M.Init(all)
	controllers = all
end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge) -- chega quando o personagem nasce
	-- barra de XP numa ScreenGui à parte (XpHud, ScreenInsets = None): vai de ponta a ponta da tela no celular
	local xpBar = player.PlayerGui:WaitForChild("XpHud", math.huge).XpBar

	local function updateGold()
		hud.Gold.Text = tostring(player:GetAttribute("Gold") or 0)
	end
	local function updateXp()
		local level, have, need = Levels.fromXp(player:GetAttribute("Xp") or 0)
		xpBar.LevelBox.Inner.Level.Text = tostring(level)
		local fill = xpBar.Track.Fill -- começa depois da caixa do nível (Position.X.Offset)
		local frac = have / need
		local size = UDim2.new(frac, -fill.Position.X.Offset * frac, 0, fill.Size.Y.Offset)
		TweenService:Create(fill, TweenInfo.new(0.3), { Size = size }):Play()
	end
	player:GetAttributeChangedSignal("Gold"):Connect(updateGold)
	player:GetAttributeChangedSignal("Xp"):Connect(updateXp)
	updateGold()
	updateXp()

	-- botões por dispositivo: PC e console embaixo à direita (console mostra o atalho);
	-- celular no meio da direita (longe do pulo)
	local function layout()
		local input = UserInputService.PreferredInput
		for i, name in BUTTONS do
			local b = hud[name]
			if input == Enum.PreferredInput.Touch then
				b.AnchorPoint = Vector2.new(1, 0.5)
				b.Position = UDim2.new(1, -14, 0.5, (i - 2) * GAP)
			else
				b.AnchorPoint = Vector2.new(1, 1)
				b.Position = UDim2.new(1, -14 - (#BUTTONS - i) * GAP, 1, -30) -- acima da barra de XP
			end
			b.Hint.Visible = input == Enum.PreferredInput.Gamepad
			b.Hint.Image = UserInputService:GetImageForKeyCode(Config.gamepadShortcuts[name])
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(layout)
	layout()

	-- atalhos no controle (Input Action System): fazem o mesmo que clicar no botão
	local actions = {
		InventoryButton = function() if controllers.InventoryController.Toggle then controllers.InventoryController.Toggle() end end,
		TroopsButton = function() if controllers.TroopController.Toggle then controllers.TroopController.Toggle() end end,
		SettingsButton = function() M.OpenSettings() end,
	}
	local context = Instance.new("InputContext")
	context.Name = "HudShortcuts"
	for name, key in Config.gamepadShortcuts do
		local action = Instance.new("InputAction")
		action.Name = name
		local binding = Instance.new("InputBinding")
		binding.KeyCode = key
		binding.Parent = action
		action.Parent = context
		action.Pressed:Connect(function()
			if player.PlayerGui.MainMenu.Enabled then return end -- Settings aberto: o D-pad é dos sliders
			actions[name]()
		end)
	end
	context.Parent = player.PlayerGui

	-- ⚙️ abre direto o Settings (reaproveita o painel do menu inicial)
	hud.SettingsButton.Activated:Connect(function() M.OpenSettings() end)
	function M.OpenSettings()
		local mainMenu = player.PlayerGui.MainMenu
		mainMenu.Home.Visible = false
		mainMenu.ChoosePlot.Visible = false
		mainMenu.Enabled = true
		controllers.SettingsController.Open(function()
			mainMenu.Enabled = false
		end)
	end
end

return M
