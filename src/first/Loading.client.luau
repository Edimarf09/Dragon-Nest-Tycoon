-- Roda ANTES de tudo (ReplicatedFirst): troca o loading padrão do Roblox pela nossa tela preta.
-- Visual no editor: ReplicatedFirst.LoadingScreen (atributo MinSeconds = tempo mínimo ao entrar).
--   Curtain (Frame preto POR CIMA de tudo: só ela anima; a troca loading ↔ jogo acontece com ela toda preta)
--   Fade (Frame preto, fundo do loading) > Content > Logo (PARADA, imagem única: a animada fica só no menu) e
--   Bar (Track, Fill, Frame, Egg).
--   A barra mostra o atributo Progress (0..1), que o MenuController preenche etapa por etapa.
-- Quem tira a tela é o MenuController, quando o menu está pronto e o tempo mínimo passou.
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local screen = ReplicatedFirst:WaitForChild("LoadingScreen"):Clone()
screen:SetAttribute("StartedAt", os.clock())
screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
ReplicatedFirst:RemoveDefaultLoadingScreen()

-- Entrada: cortina preta enquanto a logo e a barra baixam (não monta peça por peça) → cortina abre pro loading.
local content = screen.Fade.Content
local curtain = screen.Curtain
curtain.BackgroundTransparency = 0
task.spawn(function()
	local images = {}
	for _, d in content:GetDescendants() do
		if d:IsA("ImageLabel") then table.insert(images, d) end
	end
	pcall(function() game:GetService("ContentProvider"):PreloadAsync(images) end)
	if not screen.Fade.Visible then return end -- o menu já está trocando
	game:GetService("TweenService"):Create(curtain, TweenInfo.new(0.6, Enum.EasingStyle.Sine), { BackgroundTransparency = 1 }):Play()
end)

-- barra: segue o atributo Progress da tela (o MenuController põe conforme cada etapa termina de verdade).
-- O ovo vai na ponta do recheio balançando (±5° no próprio eixo). Serve pro 1º loading e pro escurecer do spawn.
local bar = content:FindFirstChild("Bar")
if bar then
	local fill, egg, gradient = bar.Fill, bar.Egg, bar.Fill:FindFirstChildOfClass("UIGradient")
	local eggGlow = bar:FindFirstChild("EggGlow") -- brilho atrás do ovo, pulsando
	local x0, w = fill.Position.X.Scale, fill.Size.X.Scale
	local shown = 0
	RunService.RenderStepped:Connect(function(dt)
		if not screen.Enabled then return end
		local target = screen:GetAttribute("Progress") or 0
		if target < shown then shown = target end -- recomeçou (spawn)
		shown += (target - shown) * math.min(dt * 8, 1) -- suaviza
		local p = math.clamp(shown, 0.001, 0.998)
		-- recheio cortado pelo gradiente (o 9-slice da imagem não deforma); a fatia escala com a altura
		gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(p, 0),
			NumberSequenceKeypoint.new(p + 0.001, 1), NumberSequenceKeypoint.new(1, 1) })
		fill.SliceScale = fill.AbsoluteSize.Y / 113 -- 113 = altura do slide_fill_color.png
		egg.Position = UDim2.fromScale(x0 + w * shown, egg.Position.Y.Scale)
		egg.Rotation = math.sin(os.clock() * 4) * 5
		if eggGlow then
			eggGlow.Position = egg.Position
			eggGlow.ImageTransparency = 0.12 + math.sin(os.clock() * 2.5) * 0.1
		end
	end)
end
