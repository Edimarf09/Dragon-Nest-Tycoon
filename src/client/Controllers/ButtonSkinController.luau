-- Pele dos botões (imagens 9-slice de assets/ui/botoes). Qualquer GuiButton com o atributo Skin ("green_gold",
-- "blue_silver", "red_silver"...) ganha: imagem por baixo (filho Skin) e texto por cima (filho Label, que copia o
-- Text do botão: o código continua mudando button.Text normalmente). Troca idle/hover/click pelo GuiState.
-- Montagem no editor: o botão fica transparente; Skin e Label são criados aqui se não existirem.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")

local IDS = { -- { idle, hover, click }
	green_gold = { 130599851518490, 81512344740412, 84820152831491 },
	green_silver = { 112436188026480, 102753201955601, 117906736496683 },
	blue_gold = { 105365174179440, 111488311277095, 89000204435241 },
	blue_silver = { 109062337098990, 95592863931574, 103658021467347 },
	red_gold = { 136212214207247, 124859239942394, 128263340217818 },
	red_silver = { 105060490412298, 100329787622645, 73355910707414 },
}
local SLICE = Rect.new(95, 74, 423, 212) -- imagem 518×286

-- As 3 imagens ficam empilhadas (Skin.Idle/Hover/Click) e só a do estado atual aparece: as outras já estão
-- carregadas, então passar o mouse não mostra o botão vazio enquanto baixa.
local STATES = { "Idle", "Hover", "Click" }
local function apply(button: GuiButton)
	local ids = IDS[button:GetAttribute("Skin")]
	if not ids or button:FindFirstChild("Skin") then return end
	local skin = Instance.new("Frame")
	skin.Name = "Skin"
	skin.BackgroundTransparency = 1
	skin.Size = UDim2.fromScale(1, 1)
	skin.ZIndex = button.ZIndex
	local layers = {}
	for i, name in STATES do
		local img = Instance.new("ImageLabel")
		img.Name = name
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = "rbxassetid://" .. ids[i]
		img.ScaleType = Enum.ScaleType.Slice
		img.SliceCenter = SLICE
		img.ZIndex = button.ZIndex
		img.Parent = skin
		layers[i] = img
	end
	skin.Parent = button
	local label = button:FindFirstChild("Label")
	local function refresh()
		local state = button.GuiState
		local current = if state == Enum.GuiState.Press then 3
			elseif state == Enum.GuiState.Hover or GuiService.SelectedObject == button then 2
			else 1
		for i, img in layers do
			-- 0,99 e não 1: o Roblox nem baixa imagem 100% transparente (nem com Visible=false), aí o hover/click
			-- aparecia vazio na 1ª vez. A 0,99 ela baixa junto e fica invisível na prática.
			img.ImageTransparency = if i == current then 0 else 0.99
			img.SliceScale = button.AbsoluteSize.Y / 286 -- borda proporcional à altura do botão
		end
		if label and button:IsA("TextButton") then label.Text = button.Text end
	end
	button:GetPropertyChangedSignal("GuiState"):Connect(refresh)
	button:GetPropertyChangedSignal("AbsoluteSize"):Connect(refresh)
	if button:IsA("TextButton") then button:GetPropertyChangedSignal("Text"):Connect(refresh) end
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(refresh)
	refresh()
end

local M = {}
-- Pro loading (MenuController) baixar as 18 imagens antes do menu aparecer. PreloadAsync precisa de ImageLabel.
function M.Images(): { ImageLabel }
	local list = {}
	for _, ids in IDS do
		for _, id in ids do
			local img = Instance.new("ImageLabel")
			img.Image = "rbxassetid://" .. id
			table.insert(list, img)
		end
	end
	return list
end
function M.Start()
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui.DescendantAdded:Connect(function(d)
		if d:IsA("GuiButton") then task.defer(apply, d) end
	end)
	for _, d in gui:GetDescendants() do
		if d:IsA("GuiButton") then apply(d) end
	end
end
return M
