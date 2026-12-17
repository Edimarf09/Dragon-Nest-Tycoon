-- Aplica o Shared.Config no client: orientação da tela e layout pra celular.
-- Layout: qualquer GuiObject com o atributo TouchLift = true sobe Config.touchLift px quando o
-- jogador está no toque (UserInputService.PreferredInput), e volta no mouse/controle.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local M = {}
local base = {} -- [GuiObject] = posição original

local function apply(gui: GuiObject)
	base[gui] = base[gui] or gui.Position
	local lift = if UserInputService.PreferredInput == Enum.PreferredInput.Touch then Config.touchLift else 0
	gui.Position = base[gui] - UDim2.fromOffset(0, lift)
end

function M.Init(_all) end

function M.Start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	playerGui.ScreenOrientation = Config.orientation

	local function check(d: Instance)
		if d:IsA("GuiObject") and d:GetAttribute("TouchLift") then
			apply(d)
			d.Destroying:Once(function() base[d] = nil end)
		end
	end
	for _, d in playerGui:GetDescendants() do check(d) end
	playerGui.DescendantAdded:Connect(check)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		for gui in base do apply(gui) end
	end)
end

return M
