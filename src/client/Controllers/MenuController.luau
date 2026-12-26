-- Menu em 2 momentos (ideia do usuário: o menu não carrega ilha nenhuma):
--   1. tela inicial: cena só do client (ReplicatedStorage.MenuScene clonada; céu limpo, sem ilhas, sem blur).
--      Câmera parada em MenuScene.CameraPoint. Cenas: cada ModuleScript em MenuScene.Scenes é function(scene)
--      que toca e volta (dragões, quando existirem); rodam em ciclo, por ordem de nome, enquanto o menu fica aberto.
--   2. PLAY: sem tela de loading. Servidor manda o streaming pras ilhas (MenuStage) e a câmera voa do céu até o
--      1º plot livre; os botões da escolha só aparecem quando ela chega.
--      Câmera atrás de um plot livre, olhando pro centro; setas < > passam pro próximo plot livre;
--      CHOOSE pega o plot e nasce no checkpoint. BACK volta pra cena (e as ilhas saem do streaming).
-- Visual no editor: StarterGui.MainMenu, ReplicatedStorage.MenuScene,
-- Workspace.MenuCamera (Model Persistent: Center, SkyFocus + atributos ChooseDistance/ChooseHeight).
-- Studio: pula loading + menu e nasce direto no plot 1 (atributo StudioQuickPlay = false no Workspace volta o fluxo
-- completo). No jogo publicado nunca roda.
-- Controle: o analógico navega entre os botões (Play/Settings, Choose/Back); na escolha do plot o
-- D-pad ←/→ são as setas e o B volta.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local TWEEN = TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)

local M = {}
local controllers
local gui, home, choose, hint
local homePos -- posição do Home no editor (ele sai voando pra cima no PLAY)
local menuCamera, center
local scene, sceneThread -- cena do menu (clone local) e o ciclo das cenas
local busy = false
local current -- índice do plot sendo mostrado
local highlight
local plotConns = {}
local quickPlay

-- Tela preta (ReplicatedFirst.LoadingScreen, posta no PlayerGui pelo script Loading).
-- Cortina preta (LoadingScreen.Curtain) por cima de tudo. Só ela anima; o loading (Fade: fundo + logo + barra)
-- liga/desliga NA HORA, com a cortina toda preta. Assim nunca mistura loading com jogo:
--   fade(true):  cortina fecha sobre o jogo → liga o loading → cortina abre mostrando o loading
--   fade(false): cortina fecha sobre o loading → desliga o loading → cortina abre mostrando o jogo
-- Espera terminar. Preto ≤ 0,8 s de cada vez (o usuário pediu no máximo 2 s).
local function curtain(screen, goal: number, seconds: number)
	local t = TweenService:Create(screen.Curtain, TweenInfo.new(seconds, Enum.EasingStyle.Sine), { BackgroundTransparency = goal })
	t:Play()
	t.Completed:Wait()
end
local function fade(toBlack: boolean)
	local screen = player.PlayerGui:WaitForChild("LoadingScreen")
	if toBlack then
		screen:SetAttribute("Progress", 0) -- barra começa vazia
		screen.Fade.Visible = false
		screen.Curtain.BackgroundTransparency = 1
		screen.Enabled = true
		curtain(screen, 0, 0.7)
		screen.Fade.Visible = true
		curtain(screen, 1, 0.6)
	else
		curtain(screen, 0, 0.6)
		screen.Fade.Visible = false
		curtain(screen, 1, 0.8)
		screen.Enabled = false
	end
end

-- Troca sem loading (BACK): cortina fecha, troca, abre.
local function blackout(fn)
	local screen = player.PlayerGui:WaitForChild("LoadingScreen")
	screen.Fade.Visible = false
	screen.Curtain.BackgroundTransparency = 1
	screen.Enabled = true
	curtain(screen, 0, 0.5)
	fn()
	curtain(screen, 1, 0.6)
	screen.Enabled = false
end

-- Loading de verdade: cada etapa espera o que precisa existir; a barra (LoadingScreen.Fade.Content.Bar) segue o
-- atributo Progress da tela. steps = { { peso, function(report) ... end } }; report(0..1) = quanto da etapa já foi.
local function runLoading(steps)
	local screen = player.PlayerGui:WaitForChild("LoadingScreen")
	local total, done = 0, 0
	for _, s in steps do total += s[1] end
	screen:SetAttribute("Progress", 0)
	for _, s in steps do
		s[2](function(f) screen:SetAttribute("Progress", (done + s[1] * math.clamp(f, 0, 1)) / total) end)
		done += s[1]
		screen:SetAttribute("Progress", done / total)
	end
end

-- espera cada filho (StreamingEnabled: o 3D chega aos poucos). Nunca trava: 10 s e segue com aviso.
local function need(parent: Instance, names: { string }, report)
	for i, name in names do
		if not parent:WaitForChild(name, 10) then warn(`[Loading] {parent:GetFullName()}.{name} não chegou`) end
		report(i / #names)
	end
end

local function attr(name: string): number
	return menuCamera:GetAttribute(name)
end

local function plotModel(index: number): Model?
	return workspace.Plots:FindFirstChild("Plot" .. index)
end

local function plotCount(): number
	local n = 0
	while plotModel(n + 1) do n += 1 end
	return n
end

local function isFree(index: number): boolean
	local m = plotModel(index)
	return m ~= nil and m:GetAttribute("OwnerUserId") == nil
end

-- próximo plot livre a partir de `from`, andando `step` (+1 / -1), dando a volta
local function nextFree(from: number, step: number): number?
	local n = plotCount()
	for i = 1, n do
		local index = (from - 1 + step * i) % n + 1
		if isFree(index) then return index end
	end
	return nil
end

local function startScene()
	if scene then return end
	scene = ReplicatedStorage.MenuScene:Clone()
	scene.Parent = workspace
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = scene.CameraPoint.CFrame
	local list = scene.Scenes:GetChildren()
	table.sort(list, function(a, b) return a.Name < b.Name end)
	if #list == 0 then return end -- ainda sem cenas: só o céu
	sceneThread = task.spawn(function()
		while true do
			for _, module in list do
				require(module)(scene)
			end
		end
	end)
end

local function stopScene()
	if sceneThread then task.cancel(sceneThread) sceneThread = nil end
	if scene then scene:Destroy() scene = nil end
end

-- onde a câmera fica pra mostrar o plot: atrás dele, mais baixa, olhando pro centro
local function plotView(index: number): CFrame
	local base = plotModel(index).PrimaryPart
	local c = center.Position
	local away = base.Position - Vector3.new(c.X, base.Position.Y, c.Z)
	return CFrame.lookAt(base.Position + away.Unit * attr("ChooseDistance") + Vector3.yAxis * attr("ChooseHeight"), c)
end

-- câmera atrás do plot, mais baixa, olhando pro centro
local function showPlot(index: number?, instant: boolean?)
	current = index
	if highlight then highlight:Destroy() highlight = nil end
	choose.Select.Visible = index ~= nil
	if not index then
		hint.Text = "No free islands"
		return
	end
	hint.Text = "Island " .. index
	local target = plotView(index)
	if instant then camera.CFrame = target else TweenService:Create(camera, TWEEN, { CFrame = target }):Play() end

	highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(255, 215, 90)
	highlight.OutlineColor = Color3.fromRGB(255, 240, 180)
	highlight.FillTransparency = 0.75
	highlight.Adornee = plotModel(index)
	highlight.Parent = plotModel(index)
end

-- no controle, já deixa um botão selecionado
local function selectFor(button: GuiObject)
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Gamepad then return end
	task.defer(function() -- espera a tela aparecer (selecionar algo invisível dá aviso)
		if button:IsDescendantOf(gui) and gui.Enabled then GuiService.SelectedObject = button end
	end)
end

local function clearChoose()
	if highlight then highlight:Destroy() highlight = nil end
	for _, conn in plotConns do conn:Disconnect() end
	table.clear(plotConns)
	current = nil
end

local function showHome()
	clearChoose()
	choose.Visible = false
	home.Position = homePos
	home.Visible = true
	startScene()
	selectFor(home.Buttons.Play)
end

local function showChoosePlot()
	home.Visible = false
	choose.Visible = true
	camera.CameraType = Enum.CameraType.Scriptable
	-- se alguém pegar o plot que estou vendo, pula pro próximo livre
	for _, m in workspace.Plots:GetChildren() do
		table.insert(plotConns, m:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
			if busy then return end -- fui EU que peguei: a câmera fica parada
			if current and not isFree(current) then
				showPlot(nextFree(current, 1))
			elseif not current then
				showPlot(nextFree(0, 1))
			end
		end))
	end
	showPlot(nextFree(0, 1), true) -- na hora: a cortina ainda está preta
	selectFor(choose.Select)
end

-- PLAY: 2º momento, sem tela de loading ("loading interativo", pedido do usuário): a câmera voa do céu
-- numa curva até o 1º plot livre e só então aparecem os botões da escolha. As ilhas vão chegando durante o voo.
-- ponytail: só a câmera voa; quando o dragão existir ele vai preso na frente da câmera (o "dragão levando").
local FLIGHT_SECONDS = 6

-- Nuvem do voo (ideia do usuário): logo no começo a câmera atravessa uma camada de nuvem e sai dela já perto das
-- ilhas. Camadas de fx_cloud crescendo na tela + um véu da cor da neblina no meio. Cobre o momento em que a parede
-- de neblina (FogWallController) entra na tela. As camadas ficam em 0,99 (não 1) pra já estarem baixadas.
local CLOUD = "rbxassetid://125424049617546"
-- trecho do voo (0..1): fecha rápido logo no começo (as ilhas/parede começam a aparecer ~10% do voo, medido em
-- vídeo), fica denso e só abre depois da metade, já perto das ilhas
local CLOUD_IN, CLOUD_HOLD, CLOUD_OUT = 0.08, 0.42, 0.6
local clouds -- { gui, veil, layers }
local function makeClouds()
	local g = Instance.new("ScreenGui")
	g.Name = "FlightClouds"
	g.IgnoreGuiInset = true
	g.DisplayOrder = 50 -- abaixo da tela de loading (100)
	g.ResetOnSpawn = false
	local veil = Instance.new("Frame")
	veil.Size = UDim2.fromScale(1, 1)
	veil.BorderSizePixel = 0
	veil.BackgroundColor3 = game:GetService("Lighting").FogColor
	veil.BackgroundTransparency = 1
	veil.Parent = g
	local layers = {}
	for i = 1, 5 do
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Image = CLOUD
		img.ImageTransparency = 0.99
		img.AnchorPoint = Vector2.new(0.5, 0.5)
		img.SizeConstraint = Enum.SizeConstraint.RelativeXX
		img.Rotation = i * 67
		img.Parent = g
		layers[i] = { img = img, x = 0.5 + math.cos(i * 2.4) * 0.25, y = 0.5 + math.sin(i * 2.4) * 0.2, delay = (i - 1) * 0.06 }
	end
	g.Parent = player.PlayerGui
	clouds = { gui = g, veil = veil, layers = layers }
end
local function cloudAt(a: number)
	if not clouds then return end
	local k = math.clamp(a / CLOUD_OUT, 0, 1) -- progresso das camadas passando
	local inn = math.clamp(a / CLOUD_IN, 0, 1)
	local out = math.clamp((a - CLOUD_HOLD) / (CLOUD_OUT - CLOUD_HOLD), 0, 1)
	local dense = (inn * inn * (3 - 2 * inn)) * (1 - out * out * (3 - 2 * out))
	clouds.veil.BackgroundTransparency = 1 - dense * 0.92
	for _, l in clouds.layers do
		local p = math.clamp((k - l.delay) / (1 - 0.3), 0, 1) -- cada camada passa um pouco depois da outra
		local grow = 0.8 + p * p * 3.5 -- vem crescendo: a câmera atravessa
		l.img.Size = UDim2.fromScale(grow, grow)
		l.img.Position = UDim2.fromScale(0.5 + (l.x - 0.5) * (1 + p * 2), 0.5 + (l.y - 0.5) * (1 + p * 2))
		l.img.ImageTransparency = if p <= 0 or p >= 1 then 0.99 else 1 - math.sin(p * math.pi) * 0.95
	end
end

local function fly(to: CFrame)
	local from = camera.CFrame
	local p0, p3 = from.Position, to.Position
	local p1 = p0 + from.LookVector * 600 - Vector3.yAxis * (p0.Y - p3.Y) * 0.35 -- sai reto pra frente, descendo
	local p2 = p3 - to.LookVector * 900 + Vector3.yAxis * 500 -- chega por trás e de cima do plot
	local t0 = os.clock()
	local done = Instance.new("BindableEvent")
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local a = math.min((os.clock() - t0) / FLIGHT_SECONDS, 1)
		local t = a * a * (3 - 2 * a) -- suave no começo e no fim
		local u = 1 - t
		local pos = u * u * u * p0 + 3 * u * u * t * p1 + 3 * u * t * t * p2 + t * t * t * p3
		local ahead = 3 * u * u * (p1 - p0) + 6 * u * t * (p2 - p1) + 3 * t * t * (p3 - p2) -- direção da curva
		local look = if ahead.Magnitude > 1 then CFrame.lookAt(pos, pos + ahead) else CFrame.new(pos)
		-- começa EXATAMENTE no ângulo do menu e vira pra direção da curva aos poucos (sem tranco no 1º quadro);
		-- no fim vira pra olhar o centro
		local s = math.clamp(a / 0.3, 0, 1)
		local rot = from.Rotation:Lerp(look.Rotation, s * s * (3 - 2 * s))
		local blend = math.clamp((a - 0.6) / 0.4, 0, 1)
		camera.CFrame = rot:Lerp(to.Rotation, blend * blend) + pos
		cloudAt(a)
		if a >= 1 then conn:Disconnect() done:Fire() end
	end)
	done.Event:Wait()
	done:Destroy()
end

local function goChoose()
	if busy then return end
	busy = true
	ReplicatedStorage.Remotes.MenuStage:FireServer("choose")
	-- o menu sobe e sai da tela junto com o começo do voo (sumir de uma vez parecia uma piscada)
	local out = TweenService:Create(home, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = homePos - UDim2.fromScale(0, 1) })
	out.Completed:Connect(function() home.Visible = false end)
	out:Play()
	if sceneThread then task.cancel(sceneThread) sceneThread = nil end
	local first = nextFree(0, 1)
	local c = center.Position
	fly(if first then plotView(first) else CFrame.lookAt(c + Vector3.new(0, 250, 400), c))
	stopScene()
	showChoosePlot()
	busy = false
end

local function goHome()
	if busy then return end
	busy = true
	ReplicatedStorage.Remotes.MenuStage:FireServer("home")
	blackout(showHome)
	busy = false
end

local function enterGame(character: Model)
	clearChoose()
	choose.Visible = false
	GuiService.SelectedObject = nil -- seleção presa num menu escondido trava o personagem
	gui.Enabled = false
	if clouds then clouds.gui:Destroy() clouds = nil end -- a nuvem do voo só serve no menu
	camera.CameraType = Enum.CameraType.Custom
	camera.CameraSubject = character:WaitForChild("Humanoid")
end

local function tryClaim()
	if busy or not current then return end
	busy = true
	fade(true) -- escurece antes de nascer: não se vê nada spawnando
	local old = player.Character
	local ok, err = ReplicatedStorage.Remotes.ClaimPlot:InvokeServer(current)
	busy = false
	if ok then
		-- espera o personagem NOVO (o do plot); se tinha um velho, a câmera não pode seguir ele
		local character = player.Character
		if not character or character == old then character = player.CharacterAdded:Wait() end
		-- atrás da tela preta: personagem e as peças do plot que aparecem na tela já chegaram
		local plot = plotModel(current)
		runLoading({
			{ 1, function(report) need(character, { "Humanoid", "HumanoidRootPart" }, report) end },
			{ 3, function(report) if plot then need(plot, { "Base", "Balcony", "Checkpoint", "Altar", "Slots", "Bench", "PortalPad" }, report) end end },
		})
		enterGame(character)
		fade(false)
	else
		fade(false)
		hint.Text = if err == "plot taken" then "Taken! Pick another" else "Try again"
		task.delay(1.5, function()
			if current and choose.Visible then hint.Text = "Island " .. current end
		end)
	end
end

-- Studio: pega o plot 1 assim que o servidor deixar (espera o Presence) e entra direto, sem tela nenhuma
function quickPlay(): boolean
	for _ = 1, 120 do -- até 30 s (save do DataStore pode demorar)
		local ok, err = ReplicatedStorage.Remotes.ClaimPlot:InvokeServer(1)
		if ok then
			local character = player.Character or player.CharacterAdded:Wait()
			enterGame(character)
			local screen = player.PlayerGui:FindFirstChild("LoadingScreen")
			if screen then screen:Destroy() end
			return true
		elseif err ~= "still loading" then
			warn("[StudioQuickPlay] plot 1 não deu (" .. tostring(err) .. "): menu normal")
			return false
		end
		task.wait(0.25)
	end
	return false
end

function M.Init(all)
	controllers = all
	-- O StarterGui só é copiado pro PlayerGui quando o personagem nasce, e aqui ele só nasce
	-- DEPOIS do menu. Então o próprio client copia o menu...
	local playerGui = player:WaitForChild("PlayerGui")
	local ours = game:GetService("StarterGui"):WaitForChild("MainMenu"):Clone()
	ours.Parent = playerGui
	-- ...e apaga a 2ª cópia que o Roblox coloca quando o personagem nasce.
	playerGui.ChildAdded:Connect(function(child)
		if child.Name == "MainMenu" and child ~= ours then
			child:Destroy()
		end
	end)
end

function M.Start()
	gui = player.PlayerGui:WaitForChild("MainMenu")
	home, choose = gui.Home, gui.ChoosePlot
	homePos = home.Position
	hint = choose.Hint
	menuCamera = workspace:WaitForChild("MenuCamera")
	center = menuCamera:WaitForChild("Center")
	workspace:WaitForChild("Plots")
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ClaimPlot")
	ReplicatedStorage.Remotes:WaitForChild("MenuStage")
	if RunService:IsStudio() and workspace:GetAttribute("StudioQuickPlay") ~= false and quickPlay() then return end

	home.Buttons.Play.Activated:Connect(goChoose)
	home.Buttons.Settings.Activated:Connect(function()
		home.Visible = false
		controllers.SettingsController.Open(function()
			home.Visible = true
			selectFor(home.Buttons.Play)
		end)
	end)
	choose.Back.Activated:Connect(goHome)
	choose.Right.Activated:Connect(function()
		if current then showPlot(nextFree(current, -1)) end -- -1: visualmente vai pra direita
	end)
	choose.Left.Activated:Connect(function()
		if current then showPlot(nextFree(current, 1)) end
	end)
	choose.Select.Activated:Connect(tryClaim)
	choose.Left.Selectable, choose.Right.Selectable = false, false -- setas: no controle é o D-pad

	-- controle na escolha do plot: D-pad ←/→ = setas, B = voltar (só com a tela aberta).
	-- A navegação de UI do Roblox engole o D-pad antes do Input Action System, por isso InputBegan.
	-- A navegação nativa fica travada nos dois botões; o analógico alterna Choose/Back na mão.
	-- no controle as setas mostram o ícone do D-pad no lugar de < >
	local arrows = {}
	for button, key in { [choose.Left] = Enum.KeyCode.DPadLeft, [choose.Right] = Enum.KeyCode.DPadRight } do
		local icon = Instance.new("ImageLabel")
		icon.Name = "PadIcon"
		icon.BackgroundTransparency = 1
		icon.Size = UDim2.fromScale(0.8, 0.8)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Image = UserInputService:GetImageForKeyCode(key)
		icon.ScaleType = Enum.ScaleType.Fit
		icon.Parent = button
		arrows[button] = { icon = icon, text = button.Text }
	end
	local function arrowStyle()
		local pad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		for button, a in arrows do
			a.icon.Visible = pad
			button.Text = if pad then "" else a.text
		end
	end
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(arrowStyle)
	-- virou controle com o menu aberto e nada selecionado (ex.: emulador/console liga depois): foca
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if GuiService.SelectedObject then return end
		if home.Visible then selectFor(home.Buttons.Play) elseif choose.Visible then selectFor(choose.Select) end
	end)
	arrowStyle()
	for _, b in { choose.Select, choose.Back } do
		b.NextSelectionLeft, b.NextSelectionRight, b.NextSelectionUp, b.NextSelectionDown = b, b, b, b
	end
	local stickHeld = false
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Thumbstick1 or not (gui.Enabled and choose.Visible) then return end
		local p = input.Position
		if math.max(math.abs(p.X), math.abs(p.Y)) < 0.3 then
			stickHeld = false
		elseif math.max(math.abs(p.X), math.abs(p.Y)) > 0.7 and not stickHeld then
			stickHeld = true -- um passo por empurrão
			GuiService.SelectedObject = if GuiService.SelectedObject == choose.Back and choose.Select.Visible then choose.Select else choose.Back
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if not (gui.Enabled and choose.Visible) or busy then return end
		if input.KeyCode == Enum.KeyCode.DPadLeft then
			if current then showPlot(nextFree(current, 1)) end
		elseif input.KeyCode == Enum.KeyCode.DPadRight then
			if current then showPlot(nextFree(current, -1)) end
		elseif input.KeyCode == Enum.KeyCode.ButtonB then
			task.spawn(goHome)
		end
	end)

	local logo = home:FindFirstChild("Logo")
	if logo then require(game:GetService("ReplicatedFirst"):WaitForChild("LogoAnim"))(logo) end
	gui.Enabled = true
	local screen = player.PlayerGui:WaitForChild("LoadingScreen")
	runLoading({
		{ 1, function() if not game:IsLoaded() then game.Loaded:Wait() end end },
		-- imagens das telas (menu, HUD, lojas): já baixadas quando abrirem. Do StarterGui porque o HUD só vai pro
		-- PlayerGui quando o personagem nasce. PreloadAsync precisa do ImageLabel (o id solto falha).
		{ 4, function(report)
			local list = {}
			for _, root in { game:GetService("StarterGui"), ReplicatedStorage } do
				for _, d in root:GetDescendants() do
					if (d:IsA("ImageLabel") or d:IsA("ImageButton")) and d.Image ~= "" then table.insert(list, d) end
				end
			end
			table.move(controllers.ButtonSkinController.Images(), 1, -1, #list + 1, list) -- hover/click dos botões
			local n = 0
			game:GetService("ContentProvider"):PreloadAsync(list, function() n += 1 report(n / #list) end)
		end },
		-- a cena do menu (só céu por enquanto; as ilhas só no PLAY)
		{ 1, function(report) need(ReplicatedStorage, { "MenuScene" }, report) end },
		-- aquece a parede de neblina atrás da tela de loading: a 1ª vez que ela aparece o Roblox desenha tudo
		-- de uma vez (o "pop" do 1º PLAY). Olha pra baixo e pros lados um instante pra ela já estar pronta.
		{ 1, function(report)
			makeClouds()
			local imgs = {}
			for _, l in clouds.layers do table.insert(imgs, l.img) end
			game:GetService("ContentProvider"):PreloadAsync(imgs) -- a 0,99 sozinha não garantiu (medido: 0/5)
			local point = ReplicatedStorage.MenuScene.CameraPoint.CFrame
			camera.CameraType = Enum.CameraType.Scriptable
			for i = 1, 8 do
				camera.CFrame = CFrame.new(point.Position) * CFrame.Angles(-0.5, i * math.pi / 4, 0)
				task.wait(0.1)
				report(i / 8)
			end
		end },
	})
	-- tempo mínimo da tela de loading (atributo MinSeconds no editor): a logo aparece um pouco
	local elapsed = os.clock() - (screen:GetAttribute("StartedAt") or os.clock())
	task.wait(math.max((screen:GetAttribute("MinSeconds") or 0) - elapsed, 0.3))
	showHome()
	fade(false) -- tira a tela de loading: o menu já está pronto atrás
	if home.Visible and not GuiService.SelectedObject then selectFor(home.Buttons.Play) end
end

return M
