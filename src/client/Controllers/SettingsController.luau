-- Configurações: Master/Music/SFX (sliders com bolinha) + Graphics auto/low/medium/high (alcance da neblina).
-- Visual no editor: StarterGui.MainMenu.Settings. Áudio: SoundService.Mixer (faders).
-- O servidor guarda e valida (SettingsService); aqui só aplica e pede pra salvar.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local SLIDERS = { master = "Master", music = "Music", sfx = "SFX" } -- chave do save → nome da linha no painel

local NEXT_GRAPHICS = { auto = "low", low = "medium", medium = "high", high = "auto" }
-- Alcance da visão (Lighting.FogEnd). O FogWallController põe a parede de neblina nessa distância.
local VIEW_DISTANCE = { low = 800, medium = 1800, high = 2600 } -- mapa 2× (Workspace.StreamingTargetRadius = 2600)
local MENU_VIEW = 6000 -- no menu: mostra o mapa inteiro
local FOG_START = 0.5 -- neblina começa na metade do alcance
local Lighting = game:GetService("Lighting")
local robloxSettings = UserSettings():GetService("UserGameSettings")

-- "auto" segue a barra Graphics Quality do menu do Roblox (1–10).
-- No modo Automático do Roblox o nível real é escondido dos scripts → medium.
local function autoQuality(): string
	local level = tonumber(robloxSettings.SavedQualityLevel.Name:match("%d+"))
	if not level then return "medium" end
	return if level <= 3 then "low" elseif level <= 7 then "medium" else "high"
end

local M = {}
local values = { master = 1, music = 0.8, sfx = 1, graphics = "auto" }
local frame, panel, mixer
local onClose

local function applyFog()
	local quality = if values.graphics == "auto" then autoQuality() else values.graphics
	local distance = if Players.LocalPlayer.Character then VIEW_DISTANCE[quality] else MENU_VIEW
	Lighting.FogEnd = distance
	Lighting.FogStart = distance * FOG_START
end

local function apply()
	applyFog()
	mixer.Master.Volume = values.master
	mixer.Music.Volume = values.music
	mixer.SFX.Volume = values.sfx
	panel.Graphics.Button.Text = if values.graphics == "auto" then "AUTO (" .. string.upper(autoQuality()) .. ")" else string.upper(values.graphics)
end

local function updateRow(key: string)
	local row = panel[SLIDERS[key]]
	row.Bar.Fill.Size = UDim2.fromScale(values[key], 1)
	row.Bar.Knob.Position = UDim2.fromScale(values[key], 0.5)
	row.Value.Text = math.round(values[key] * 100) .. "%"
end

local function save()
	ReplicatedStorage.Remotes.SaveSettings:FireServer(values)
end

local function bindSlider(key: string)
	local bar = panel[SLIDERS[key]].Bar
	local dragging = false
	local function setFromX(x: number)
		values[key] = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		updateRow(key)
		apply()
	end
	local function begin(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			setFromX(input.Position.X)
		end
	end
	-- controle: só a bolinha é selecionável; com ela selecionada, ←/→ (D-pad ou analógico) muda o valor
	local knob = bar.Knob
	bar.Selectable = false
	knob.NextSelectionLeft, knob.NextSelectionRight = knob, knob -- ←/→ não pula pra outro botão
	local function step(dir: number)
		values[key] = math.clamp(values[key] + dir * 0.05, 0, 1)
		updateRow(key)
		apply()
		save()
	end
	local stickHeld = false
	UserInputService.InputBegan:Connect(function(input)
		if GuiService.SelectedObject ~= knob then return end
		if input.KeyCode == Enum.KeyCode.DPadLeft then step(-1) elseif input.KeyCode == Enum.KeyCode.DPadRight then step(1) end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Thumbstick1 or GuiService.SelectedObject ~= knob then return end
		local x = input.Position.X
		if math.abs(x) < 0.3 then
			stickHeld = false
		elseif math.abs(x) > 0.7 and not stickHeld then
			stickHeld = true -- um passo por empurrão
			step(math.sign(x))
		end
	end)
	bar.InputBegan:Connect(begin)
	bar.Knob.InputBegan:Connect(begin) -- a bolinha inteira também pega, mesmo a parte fora da barra
	UserInputService.InputChanged:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			setFromX(input.Position.X)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if dragging and (input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch) then
			dragging = false
			save() -- salva ao soltar, não a cada movimento
		end
	end)
end

function M.Open(closeCallback: () -> ())
	onClose = closeCallback
	frame.Visible = true
end

function M.Init(_all) end

function M.Start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("MainMenu")
	frame = gui.Settings
	panel = frame.Panel
	mixer = SoundService:WaitForChild("Mixer")

	for key in SLIDERS do
		bindSlider(key)
	end
	panel.Graphics.Button.Activated:Connect(function()
		values.graphics = NEXT_GRAPHICS[values.graphics] or "high"
		apply()
		save()
	end)
	local function back()
		frame.Visible = false
		if onClose then onClose() end
	end
	local Window = require(script.Parent.Parent.Classes.Window)
	local SettingsWindow = Window.extend()
	function SettingsWindow:layout(input) -- botão CONTROLS no controle ou com um controle conectado
		panel.Controls.Visible = input == Enum.PreferredInput.Gamepad or #UserInputService:GetConnectedGamepads() > 0
		-- ordem fixa de cima pra baixo, igual TAB num formulário (o Roblox escolhe pelo mais perto, e as bolinhas mudam de X)
		local order = { panel.Master.Bar.Knob, panel.Music.Bar.Knob, panel.SFX.Bar.Knob, panel.Graphics.Button, panel.Controls, panel.Back }
		for i = #order, 1, -1 do
			if not order[i].Visible then table.remove(order, i) end
		end
		for i, b in order do
			b.NextSelectionUp = order[i - 1] or b
			b.NextSelectionDown = order[i + 1] or b
		end
		Window.layout(self, input)
	end
	SettingsWindow.new(frame, { onClose = back }) -- B do controle = Back

	-- tela CONTROLS: lista do Shared.Config com a imagem de cada botão do controle
	local controls = gui.Controls
	local controlsWindow = Window.new(controls)
	for i, entry in Config.gamepadControls do
		local row = controls.RowTemplate:Clone()
		row.Name, row.LayoutOrder, row.Visible = entry[2], i, true
		row.Key.Image = UserInputService:GetImageForKeyCode(entry[1])
		row.Label.Text = entry[2]
		row.Parent = controls
	end
	panel.Controls.Activated:Connect(function() controlsWindow:open() end)
	controls.Close.Activated:Connect(function() controlsWindow:close() end)
	panel.Back.Activated:Connect(back)

	-- carrega o que está salvo no servidor
	local saved = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("GetSettings"):InvokeServer()
	if saved then
		for k, v in saved do
			values[k] = v
		end
	end
	for key in SLIDERS do
		updateRow(key)
	end
	apply()
	Players.LocalPlayer.CharacterAdded:Connect(applyFog) -- saiu do menu: neblina da configuração
	robloxSettings:GetPropertyChangedSignal("SavedQualityLevel"):Connect(apply) -- mexeu na barra do Roblox
end

return M
