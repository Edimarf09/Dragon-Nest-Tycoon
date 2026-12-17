-- Janela (pai de todo painel central: inventário, tropas, settings, construção, escolha do dragão).
-- 1) Abre NO CENTRO e encolhe por inteiro (UIScale) pra caber na área útil (não vaza no celular).
--    O tamanho feito no editor é o MÁXIMO.
-- 2) Sabe o dispositivo atual (Window.input = UserInputService.PreferredInput: Touch,
--    KeyboardAndMouse ou Gamepad; muda ao vivo) e chama :layout(input) quando abre e quando o
--    dispositivo muda. Padrão: no controle, seleciona o 1º botão pra navegar com o analógico; B fecha.
--    Filha que precisa de layout próprio sobrescreve :layout (chamando o do pai se quiser o padrão):
--      local Inventory = Window.extend()
--      function Inventory:layout(input) Window.layout(self, input) ... end
--      local win = Inventory.new(frame, { onClose = fn? })
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")

local Window = {}
Window.__index = Window
Window.input = UserInputService.PreferredInput

local MARGIN = 0.92 -- usa no máximo 92% da largura/altura da área útil
local windows = {} -- todas as janelas criadas
local stack = {} -- abertas, a última por cima (o B fecha ela)

function Window.new(frame: GuiObject, opts)
	local self = setmetatable({ frame = frame, onClose = opts and opts.onClose }, Window)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	self.scale = frame:FindFirstChildOfClass("UIScale") or Instance.new("UIScale")
	self.scale.Parent = frame
	self.screen = frame:FindFirstAncestorWhichIsA("LayerCollector")
	local function fit()
		local area, size = self.screen.AbsoluteSize, frame.AbsoluteSize / self.scale.Scale -- tamanho sem escala
		if size.X > 0 and size.Y > 0 then
			self.scale.Scale = math.min(1, area.X * MARGIN / size.X, area.Y * MARGIN / size.Y)
		end
	end
	local function changed()
		fit()
		local i = table.find(stack, self)
		if self:isShown() then
			if not i then
				table.insert(stack, self)
				self.previous = GuiService.SelectedObject -- pra devolver o foco quando fechar
			end
			self:layout(Window.input)
		elseif i then
			table.remove(stack, i)
			local selected = GuiService.SelectedObject
			if selected and selected:IsDescendantOf(frame) then
				local prev = self.previous
				-- devolve o foco pro botão que abriu a janela (se ainda está na tela)
				GuiService.SelectedObject = if prev and prev.Parent and prev.Visible and Window.input == Enum.PreferredInput.Gamepad then prev else nil
			end
			self.previous = nil
		end
	end
	self.screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	frame:GetPropertyChangedSignal("Visible"):Connect(changed)
	if self.screen:IsA("ScreenGui") then self.screen:GetPropertyChangedSignal("Enabled"):Connect(changed) end
	table.insert(windows, self)
	task.defer(changed)
	return self
end

-- filha herda do pai (mesmo esquema do Slot/Station no servidor)
function Window.extend()
	local Child = setmetatable({}, { __index = Window })
	Child.__index = Child
	function Child.new(frame, opts)
		return setmetatable(Window.new(frame, opts), Child)
	end
	return Child
end

function Window:isShown(): boolean
	return self.frame.Visible and (not self.screen:IsA("ScreenGui") or self.screen.Enabled)
end

-- layout conforme o dispositivo. Padrão: controle → seleciona o 1º botão (de cima pra baixo)
function Window:layout(input: Enum.PreferredInput)
	if input ~= Enum.PreferredInput.Gamepad then return end
	local first
	for _, d in self.frame:GetDescendants() do
		if d:IsA("GuiButton") and d.Visible and d.Selectable and d.AbsoluteSize.X > 0
			and (not first or d.AbsolutePosition.Y < first.AbsolutePosition.Y
				or (d.AbsolutePosition.Y == first.AbsolutePosition.Y and d.AbsolutePosition.X < first.AbsolutePosition.X)) then
			first = d
		end
	end
	GuiService.SelectedObject = first
end

function Window:open()
	self.frame.Visible = true
end

function Window:close()
	if self.onClose then self.onClose() else self.frame.Visible = false end
end

function Window:toggle(): boolean
	if self:isShown() then self:close() else self:open() end
	return self:isShown()
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	Window.input = UserInputService.PreferredInput
	for _, w in windows do
		if w:isShown() then w:layout(Window.input) end
	end
end)

-- B no controle fecha a janela de cima
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.ButtonB and #stack > 0 then
		stack[#stack]:close()
	end
end)

return Window
