-- Mini boss dos vértices. Herda Entity + chance de dropar ovo e vértice onde vive.
local Mobs = require(game.ReplicatedStorage.Shared.Data.Mobs)
local Entity = require(script.Parent.Entity)

local MiniBoss = setmetatable({}, { __index = Entity })
MiniBoss.__index = MiniBoss

function MiniBoss.new(vertex: number, stats)
	stats = stats or Mobs.miniBoss
	local self = setmetatable(Entity.new(stats, { "neutral" }), MiniBoss)
	self.vertex = vertex
	self.eggDropChance = stats.eggDropChance
	return self
end

return MiniBoss
