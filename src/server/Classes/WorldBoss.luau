-- Boss mundial. Herda MiniBoss (que herda Entity) e SOBRESCREVE takeDamage
-- pra registrar a contribuição de dano de cada player (drop por contribuição).
local Mobs = require(game.ReplicatedStorage.Shared.Data.Mobs)
local MiniBoss = require(script.Parent.MiniBoss)

local WorldBoss = setmetatable({}, { __index = MiniBoss })
WorldBoss.__index = WorldBoss

function WorldBoss.new()
	local self = setmetatable(MiniBoss.new(0, Mobs.worldBoss), WorldBoss)
	self.contribution = {} -- [Player] = dano total
	return self
end

function WorldBoss:takeDamage(amount: number, attackElement: string, attacker): boolean
	local before = self.hp
	local died = MiniBoss.takeDamage(self, amount, attackElement, attacker) -- chama o pai ("super")
	local owner = attacker and attacker.owner
	if owner then
		self.contribution[owner] = (self.contribution[owner] or 0) + (before - math.max(self.hp, 0))
	end
	return died
end

return WorldBoss
