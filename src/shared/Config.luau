-- Configuração geral do jogo (client e servidor leem daqui). Números de economia/combate ficam em Data/.
return {
	-- loja premium (Robux): ligada (todos os produtos criados no Creator Hub, ids em Shared.Data.Premium).
	-- false = esconde a loja, o botão do passe premium e o "comprar" da incubadora (ex.: emergência)
	premiumShop = true,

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
