-- NPC do mapa. Herda Entity + plot dono (mobs da frente do plot) e tier.
local Mobs = require(game.ReplicatedStorage.Shared.Data.Mobs)
local Entity = require(script.Parent.Entity)

local Mob = setmetatable({}, { __index = Entity })
Mob.__index = Mob

-- kind = "plotMob" | "looseMob" | "strongMob"; tier só vale pros que têm lista de tiers (plotMob, looseMob)
-- elements = do ciclo do boss (BossService.ElementsFor); "neutral" = 1x contra tudo
function Mob.new(kind: string, tier: number?, plot, elements: { string }?)
	local stats = Mobs[kind]
	if stats[1] then stats = stats[math.clamp(tier or 1, 1, #stats)] end
	local self = setmetatable(Entity.new(stats, elements or { "neutral" }), Mob)
	self.kind = kind
	self.tier = tier
	self.regen = stats.regen
	self.plot = plot -- nil = mob do mundo
	return self
end

return Mob
