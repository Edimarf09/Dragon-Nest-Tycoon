-- Menu inicial: câmera orbitando o centro + blur. Play → câmera atrás de um plot livre, olhando
-- pro centro; setas < > passam pro próximo plot livre; CHOOSE pega o plot e nasce no checkpoint.
-- Visual no editor: StarterGui.MainMenu, Lighting.MenuBlur,
-- Workspace.MenuCamera (Model Persistent: Center + atributos OrbitRadius/OrbitHeight/OrbitSpeed/ChooseDistance/ChooseHeight).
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
local blur, menuCamera, center
local orbitConn
local busy = false
local current -- índice do plot sendo mostrado
local highlight
local plotConns = {}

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

local function startOrbit()
	camera.CameraType = Enum.CameraType.Scriptable
	local c = center.Position
	local offset = camera.CFrame.Position - c
	local angle = math.atan2(offset.Z, offset.X) -- continua de onde a câmera está
	orbitConn = RunService.RenderStepped:Connect(function(dt)
		angle += dt * attr("OrbitSpeed")
		local r = attr("OrbitRadius")
		camera.CFrame = CFrame.lookAt(c + Vector3.new(math.cos(angle) * r, attr("OrbitHeight"), math.sin(angle) * r), c)
	end)
end

local function stopOrbit()
	if orbitConn then
		orbitConn:Disconnect()
		orbitConn = nil
	end
end

-- câmera atrás do plot, mais baixa, olhando pro centro
local function showPlot(index: number?)
	current = index
	if highlight then highlight:Destroy() highlight = nil end
	choose.Select.Visible = index ~= nil
	if not index then
		hint.Text = "No free islands"
		return
	end
	hint.Text = "Island " .. index
	local base = plotModel(index).PrimaryPart
	local c = center.Position
	local away = base.Position - Vector3.new(c.X, base.Position.Y, c.Z)
	local camPos = base.Position + away.Unit * attr("ChooseDistance") + Vector3.yAxis * attr("ChooseHeight")
	TweenService:Create(camera, TWEEN, { CFrame = CFrame.lookAt(camPos, c) }):Play()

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
	home.Visible = true
	stopOrbit()
	startOrbit()
	selectFor(home.Buttons.Play)
end

local function showChoosePlot()
	home.Visible = false
	choose.Visible = true
	stopOrbit()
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
	showPlot(nextFree(0, 1))
	selectFor(choose.Select)
end

local function enterGame(character: Model)
	clearChoose()
	choose.Visible = false
	GuiService.SelectedObject = nil -- seleção presa num menu escondido trava o personagem
	stopOrbit()
	gui.Enabled = false
	blur.Enabled = false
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
	hint = choose.Hint
	blur = game:GetService("Lighting"):WaitForChild("MenuBlur")
	menuCamera = workspace:WaitForChild("MenuCamera")
	center = menuCamera:WaitForChild("Center")
	workspace:WaitForChild("Plots")
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("ClaimPlot")

	home.Buttons.Play.Activated:Connect(showChoosePlot)
	home.Buttons.Settings.Activated:Connect(function()
		home.Visible = false
		controllers.SettingsController.Open(function()
			home.Visible = true
			selectFor(home.Buttons.Play)
		end)
	end)
	choose.Back.Activated:Connect(showHome)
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
			showHome()
		end
	end)

	local logo = home:FindFirstChild("Logo")
	if logo then require(game:GetService("ReplicatedFirst"):WaitForChild("LogoAnim"))(logo) end
	gui.Enabled = true
	blur.Enabled = true
	showHome()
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
		-- o que aparece atrás do menu: a câmera e as ilhas dos plots
		{ 2, function(report)
			need(workspace, { "MenuCamera" }, function() end)
			local plots = {}
			for i = 1, plotCount() do table.insert(plots, "Plot" .. i) end
			for i, name in plots do
				local plot = workspace.Plots:WaitForChild(name, 10)
				if plot then need(plot, { "Base" }, function() end) end
				report(i / #plots)
			end
		end },
	})
	-- tempo mínimo da tela de loading (atributo MinSeconds no editor): a logo aparece um pouco
	local elapsed = os.clock() - (screen:GetAttribute("StartedAt") or os.clock())
	task.wait(math.max((screen:GetAttribute("MinSeconds") or 0) - elapsed, 0.3))
	fade(false) -- tira a tela de loading: o menu já está pronto atrás
	if home.Visible and not GuiService.SelectedObject then selectFor(home.Buttons.Play) end
end

return M
