-- Menu inicial: câmera orbitando o centro + blur. Play → câmera atrás de um plot livre, olhando
-- pro centro; setas < > passam pro próximo plot livre; CHOOSE pega o plot e nasce no checkpoint.
-- Visual no editor: StarterGui.MainMenu, Lighting.MenuBlur,
-- Workspace.MenuCamera (Model Persistent: Center + atributos OrbitRadius/OrbitHeight/OrbitSpeed/ChooseDistance/ChooseHeight).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera
local TWEEN = TweenInfo.new(0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
local FADE = TweenInfo.new(0.4, Enum.EasingStyle.Sine)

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
-- fade(true) escurece, fade(false) clareia. Espera terminar.
local function fade(toBlack: boolean)
	local screen = player.PlayerGui:WaitForChild("LoadingScreen")
	screen.Enabled = true
	local tween = TweenService:Create(screen.Fade, FADE, { GroupTransparency = if toBlack then 0 else 1 })
	tween:Play()
	tween.Completed:Wait()
	screen.Enabled = toBlack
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
end

local function enterGame(character: Model)
	clearChoose()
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
	local ok, err = ReplicatedStorage.Remotes.ClaimPlot:InvokeServer(current)
	busy = false
	if ok then
		enterGame(player.Character or player.CharacterAdded:Wait())
		task.wait(0.5) -- dá tempo do plot/personagem carregarem atrás da tela preta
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

	gui.Enabled = true
	blur.Enabled = true
	showHome()
	if not game:IsLoaded() then game.Loaded:Wait() end
	-- tempo mínimo da tela de loading (atributo MinSeconds no editor)
	local screen = player.PlayerGui:WaitForChild("LoadingScreen")
	local elapsed = os.clock() - (screen:GetAttribute("StartedAt") or os.clock())
	task.wait(math.max((screen:GetAttribute("MinSeconds") or 0) - elapsed, 0.3))
	fade(false) -- tira a tela de loading: o menu já está pronto atrás
end

return M
