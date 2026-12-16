-- Um plot do octógono. Escrito uma vez, instanciado 8 vezes pelo PlotService.
-- Plots ficam no meio das arestas; mini bosses nos vértices (entre plots).
local Plot = {}
Plot.__index = Plot

local RADIUS = 300 -- studs do centro até o plot (ajustar com o mapa)

function Plot.new(index: number, plotCount: number)
	local self = setmetatable({}, Plot)
	self.index = index
	local angle = math.rad((index - 1) * 360 / plotCount)
	-- o plot fica de frente pro centro
	self.cframe = CFrame.lookAt(Vector3.new(math.cos(angle), 0, math.sin(angle)) * RADIUS, Vector3.zero)
	self.owner = nil :: Player?
	self.mobs = {} -- mobs da frente do plot: só existem com dono
	return self
end

function Plot:isFree(): boolean
	return self.owner == nil
end

function Plot:claim(player: Player)
	self.owner = player
	-- TODO BattleService: spawnar os mobs da frente no tier ativo do player
end

function Plot:release()
	self.owner = nil
	table.clear(self.mobs) -- TODO BattleService: remover os mobs do mundo
end

return Plot
