-- HUD: barra de XP na base da tela com a caixa do nível e o ouro (GoldBox) à esquerda, timer do boss mundial
-- no topo (HUD.BossTimer: lê workspace BossElements/BossAt/BossAlive do BossService), botões à direita.
-- Visual no editor: StarterGui.HUD. Lê os atributos Gold/Xp do player (o servidor escreve, o client só lê).
local Players = game:GetService("Players")
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Levels = require(ReplicatedStorage:WaitForChild("Shared").Data.Levels)
local Elements = require(ReplicatedStorage.Shared.Data.Elements)
local Economy = require(ReplicatedStorage.Shared.Data.Economy)
local Config = require(ReplicatedStorage.Shared.Config)

local BUTTONS = { "InventoryButton", "TroopsButton", "SettingsButton" } -- direita: ordem da esquerda pra direita / de cima pra baixo
local LEFT = { "ShopButton", "PremiumButton", "PassButton", "QuestsButton", "UpgradesButton" } -- esquerda, meio da tela (lojas/progresso)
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
		xpBar.GoldBox.Inner.Amount.Text = Format(player:GetAttribute("Gold") or 0)
	end
	local function clock(s) return if s >= 3600 then string.format("%d:%02d:%02d", s // 3600, s % 3600 // 60, s % 60) else string.format("%d:%02d", s // 60, s % 60) end
	-- à direita do ouro: [barra] +10/min  [barra] x2 1:59:49  [XP] x2 59:49  👥 +7% (GoldBox.Rate, texto + sombra)
	local function show(name, text)
		local group = xpBar.GoldBox.Rate[name]
		group.Visible = text ~= nil
		group.Label.Text.Text, group.Label.Shadow.Text = text or "", text or ""
	end
	local function updateRate() -- ganho/min medido no servidor (EconomyService) + boosts x2 ativos
		local g = player:GetAttribute("GoldPerMin") or 0
		local gb, xb = player:GetAttribute("GoldBoost"), player:GetAttribute("XpBoost")
		show("PerMin", if g > 0 then "+" .. Format(g) .. "/min" else nil)
		show("GoldBoost", if gb then "x2 " .. clock(gb) else nil)
		show("XpBoost", if xb then "x2 " .. clock(xb) else nil)
		local social = player:GetAttribute("SocialBonus") -- amigos (+5% cada) + party (+1% por membro), do EconomyService
		show("Social", if social then "👥   +" .. social .. "%" else nil)
	end
	for _, attr in { "GoldPerMin", "GoldBoost", "XpBoost", "SocialBonus" } do
		player:GetAttributeChangedSignal(attr):Connect(updateRate)
	end
	updateRate()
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

	-- aviso no topo (ovo caiu, chocou...): fica 3 s; aviso novo substitui o anterior
	local toast, shown = hud.Toast, 0
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Notify").OnClientEvent:Connect(function(text: string)
		shown += 1
		local mine = shown
		toast.Text = text
		toast.Visible = true
		task.delay(3, function()
			if shown == mine then toast.Visible = false end
		end)
	end)

	-- timer do boss: barra esvazia até nascer; vivo = vermelha "WORLD BOSS!"
	local timer = hud.BossTimer
	local brown = timer.Fill.BackgroundColor3
	local function bossElements()
		local list = string.split(workspace:GetAttribute("BossElements") or "", ",")
		for i = 1, 2 do
			Elements.icon(timer["Element" .. i], list[i])
		end
	end
	workspace:GetAttributeChangedSignal("BossElements"):Connect(bossElements)
	bossElements()
	task.spawn(function()
		while timer.Parent do
			if workspace:GetAttribute("BossAlive") then
				timer.Fill.Size = UDim2.fromScale(1, 1)
				timer.Fill.BackgroundColor3 = Color3.fromRGB(200, 40, 40)
				timer.Label.Text = "WORLD BOSS!"
			else
				local left = math.max((workspace:GetAttribute("BossAt") or 0) - workspace:GetServerTimeNow(), 0)
				timer.Fill.Size = UDim2.fromScale(math.clamp(left / Economy.worldBossInterval, 0, 1), 1)
				timer.Fill.BackgroundColor3 = brown
				timer.Label.Text = string.format("BOSS %02d:%02d", left // 60, left % 60)
			end
			task.wait(0.5)
		end
	end)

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
		-- grupo da esquerda: coluna no meio da esquerda em todo dispositivo (longe do analógico do celular)
		hud.PremiumButton.Visible = Config.premiumShop -- loja de Robux (Config)
		local shown = {}
		for _, name in LEFT do
			if hud[name].Visible then table.insert(shown, name) end -- Premium some fora do Studio
		end
		for i, name in shown do
			local b = hud[name]
			b.AnchorPoint = Vector2.new(0, 0.5)
			b.Position = UDim2.new(0, 14, 0.5, (i - (#shown + 1) / 2) * GAP)
			b.Hint.Visible = false -- sem atalho no controle (navega com o analógico)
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
