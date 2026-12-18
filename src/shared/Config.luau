-- Configuração geral do jogo (client e servidor leem daqui). Números de economia/combate ficam em Data/.
local RunService = game:GetService("RunService")

return {
	-- loja premium (Robux): por enquanto SÓ no Studio (compras simuladas). Liga no publicado quando os
	-- passes/produtos existirem no Roblox (ids em Shared.Data.Premium).
	premiumShop = RunService:IsStudio(),

	-- tela: o jogo só roda deitado (celular travado na horizontal)
	orientation = Enum.ScreenOrientation.LandscapeSensor,

	-- celular: botões do canto inferior direito (atributo TouchLift = true no editor) sobem esse tanto
	-- pra não ficar em cima do botão de pulo do Roblox
	touchLift = 150, -- px

	-- console: atalhos do HUD no controle (aparecem em cima dos botões e na tela CONTROLS do Settings)
	gamepadShortcuts = {
		InventoryButton = Enum.KeyCode.DPadLeft,
		TroopsButton = Enum.KeyCode.DPadUp,
		SettingsButton = Enum.KeyCode.DPadRight,
	},
	-- tela CONTROLS (só no controle): botão → o que faz
	gamepadControls = {
		{ Enum.KeyCode.Thumbstick1, "Move" },
		{ Enum.KeyCode.Thumbstick2, "Camera" },
		{ Enum.KeyCode.ButtonA, "Jump / Confirm" },
		{ Enum.KeyCode.ButtonX, "Interact (build, manage)" },
		{ Enum.KeyCode.ButtonB, "Back / Close" },
		{ Enum.KeyCode.DPadLeft, "Inventory" },
		{ Enum.KeyCode.DPadUp, "Troops" },
		{ Enum.KeyCode.DPadRight, "Settings" },
	},
}
