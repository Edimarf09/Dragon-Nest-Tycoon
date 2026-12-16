-- Configurações: Master/Music/SFX (sliders com bolinha) + Graphics low/medium/high (placeholder).
-- Visual no editor: StarterGui.MainMenu.Settings. Áudio: SoundService.Mixer (faders).
-- O servidor guarda e valida (SettingsService); aqui só aplica e pede pra salvar.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")

local SLIDERS = { master = "Master", music = "Music", sfx = "SFX" } -- chave do save → nome da linha no painel

local NEXT_GRAPHICS = { low = "medium", medium = "high", high = "low" }

local M = {}
local values = { master = 1, music = 0.8, sfx = 1, graphics = "high" }
local frame, panel, mixer
local onClose

local function apply()
	mixer.Master.Volume = values.master
	mixer.Music.Volume = values.music
	mixer.SFX.Volume = values.sfx
	panel.Graphics.Button.Text = string.upper(values.graphics)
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
		-- placeholder: ainda não muda nada no jogo
		values.graphics = NEXT_GRAPHICS[values.graphics] or "high"
		apply()
		save()
	end)
	panel.Back.Activated:Connect(function()
		frame.Visible = false
		if onClose then onClose() end
	end)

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
end

return M
