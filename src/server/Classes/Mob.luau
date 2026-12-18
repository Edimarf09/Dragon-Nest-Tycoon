-- NPC do mapa. Herda Entity + plot dono (mobs da frente do plot) e tier.
local Mobs = require(game.ReplicatedStorage.Shared.Data.Mobs)
local Entity = require(script.Parent.Entity)

local Mob = setmetatable({}, { __index = Entity })
Mob.__index = Mob

-- kind = "plotMob" | "looseMob" | "strongMob"; tier só vale pra plotMob
-- elements = do ciclo do boss (BossService.ElementsFor); "neutral" = 1x contra tudo
function Mob.new(kind: string, tier: number?, plot, elements: { string }?)
	local stats = if kind == "plotMob" then Mobs.plotMob[tier or 1] else Mobs[kind]
	local self = setmetatable(Entity.new(stats, elements or { "neutral" }), Mob)
	self.kind = kind
	self.tier = tier
	self.plot = plot -- nil = mob do mundo
	return self
end

return Mob
