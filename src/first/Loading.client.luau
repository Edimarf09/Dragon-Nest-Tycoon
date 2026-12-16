-- Roda ANTES de tudo (ReplicatedFirst): troca o loading padrão do Roblox pela nossa tela preta.
-- Visual no editor: ReplicatedFirst.LoadingScreen (atributo MinSeconds = tempo mínimo ao entrar).
-- Quem tira a tela é o MenuController, quando o menu está pronto e o tempo mínimo passou.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local SPIN_SPEED = 300 -- graus por segundo

local screen = ReplicatedFirst:WaitForChild("LoadingScreen"):Clone()
screen:SetAttribute("StartedAt", os.clock())
screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- gira o spinner enquanto a tela estiver ligada (serve também pro mini-loading do CHOOSE)
local spinner = screen.Fade:FindFirstChild("Spinner")
if spinner then
	RunService.RenderStepped:Connect(function(dt)
		if screen.Enabled then
			spinner.Rotation = (spinner.Rotation + dt * SPIN_SPEED) % 360
		end
	end)
end
