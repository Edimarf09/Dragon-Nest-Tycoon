-- Estação (pai): toda construção que é "um timer e depois faz alguma coisa".
-- O pai cuida do ciclo; a filha só diz O QUE acontece no fim (onCycle) e se repete (loop).
-- Diferença só de dado (ex.: ninho de fogo x água = modelo + elemento) NÃO vira classe: vem do catálogo.
-- Progresso pro client: atributos CycleStart (workspace:GetServerTimeNow) e CycleTime no modelo;
-- o client calcula a barra sozinho, sem o servidor mandar nada a cada frame.
local Clock = require(script.Parent.Parent.Clock)
local Station = {}
Station.__index = Station
Station.loop = true -- a filha muda: false = espera um start() a cada ciclo (ex.: incubadora)

function Station.new(model: Model, slot, def)
	local self = setmetatable({}, Station)
	self.model = model
	self.slot = slot
	self.plot = slot.plot
	self.def = def
	self.active = true
	return self
end

-- filha herda do pai (mesmo esquema do Slot)
function Station.extend()
	local Child = setmetatable({}, { __index = Station })
	Child.__index = Child
	function Child.new(model, slot, def)
		local self = setmetatable(Station.new(model, slot, def), Child)
		if Child.loop then self:start() end
		return self
	end
	return Child
end

-- roda um ciclo (e repete, se loop)
function Station:start()
	if self.running then return end
	self.running = true
	task.spawn(function()
		repeat
			while self.active and not self:canRun() do -- parado (ex.: ninho sem dragão): barra vazia
				self.model:SetAttribute("CycleStart", nil)
				Clock.wait(0.5) -- ponytail: polling barato; trocar por sinal se tiver muitas estações paradas
			end
			if not self.active then break end
			local duration = self:cycleTime()
			self.model:SetAttribute("CycleStart", workspace:GetServerTimeNow())
			self.model:SetAttribute("CycleTime", duration)
			Clock.wait(duration)
			if self.active then self:onCycle() end
		until not (self.active and self.loop)
		self.running = false
		if self.model.Parent then self.model:SetAttribute("CycleStart", nil) end
	end)
end

function Station:cycleTime(): number
	return self.def.cycle or 10
end

function Station:canRun(): boolean return true end -- a filha pode travar o ciclo

function Station:onCycle() end -- a filha define

function Station:stop()
	self.active = false
end

return Station
