-- Dragão de batalha gerado pelo ninho. Herda Entity + dono, espécie, alvo, ouro ao morrer.
local Species = require(game.ReplicatedStorage.Shared.Data.Species)
local Entity = require(script.Parent.Entity)

local Troop = setmetatable({}, { __index = Entity })
Troop.__index = Troop

function Troop.new(speciesId: string, owner: Player)
	local species = Species[speciesId]
	local self = setmetatable(Entity.new(species.troop, species.elements), Troop)
	self.speciesId = speciesId
	self.owner = owner
	self.goldOnDeath = species.troop.goldOnDeath -- o dono ganha quando a tropa morre
	self.target = nil -- definido pelo BattleService (mais próximo / botão / foco)
	return self
end

return Troop
