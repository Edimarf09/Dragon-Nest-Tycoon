-- Classe PAI de tudo que luta: vida, dano, XP, elemento, posição.
-- Herança em Luau = metatables: o filho procura no pai o que não tem (__index).
local Elements = require(game.ReplicatedStorage.Shared.Data.Elements)

local Entity = {}
Entity.__index = Entity

local nextId = 0

-- stats = { maxHp, damage, xp, gold? }, elements = { "fire", ... }
function Entity.new(stats, elements: { string })
	nextId += 1
	local self = setmetatable({}, Entity)
	self.id = nextId
	self.maxHp = stats.maxHp
	self.hp = stats.maxHp
	self.damage = stats.damage
	self.xp = stats.xp
	self.gold = stats.gold or stats.goldOnDeath or 0 -- quanto vale pra quem matar
	self.elements = elements
	self.position = Vector3.zero
	return self
end

-- vida de 0 a 1 (barra em cima da entidade)
function Entity:hpFraction(): number
	return math.clamp(self.hp / self.maxHp, 0, 1)
end

function Entity:isDead(): boolean
	return self.hp <= 0
end

-- Aplica dano já com a tabela de elementos. Retorna true se morreu com esse golpe.
function Entity:takeDamage(amount: number, attackElement: string, _attacker): boolean
	if self:isDead() then return false end
	self.hp -= amount * Elements.multiplier(attackElement, self.elements)
	return self:isDead()
end

function Entity:attack(target)
	return target:takeDamage(self.damage, self.elements[1], self)
end

return Entity
