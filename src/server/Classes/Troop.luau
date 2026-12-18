-- Dragão de batalha gerado pelo ninho. Herda Entity + dono, espécie, alvo e o ataque carregado.
-- Ataque carregado: a barra (charge 0..1) enche com o tempo e com KILL (só quem deu o último golpe).
-- Cheia → o próximo golpe é carregado (CHARGED_MULT × dano) e a barra zera.
local Species = require(game.ReplicatedStorage.Shared.Data.Species)
local Entity = require(script.Parent.Entity)

local Troop = setmetatable({}, { __index = Entity })
Troop.__index = Troop

local CHARGE_PER_SEC = 0.08 -- ~12 s pra encher só com o tempo
local CHARGE_PER_KILL = 0.35
local CHARGED_MULT = 3

-- power = qualidade × shiny do dragão no ninho (Shared.Data.Eggs.power)
function Troop.new(speciesId: string, owner: Player, power: number?)
	local species = Species[speciesId]
	local stats = table.clone(species.troop)
	stats.maxHp *= power or 1
	stats.damage *= power or 1
	local self = setmetatable(Entity.new(stats, species.elements), Troop)
	self.speciesId = speciesId
	self.owner = owner
	self.target = nil -- definido pelo BattleService (mais próximo / botão / foco)
	self.charge = 0
	return self
end

function Troop:addCharge(amount: number)
	self.charge = math.min(self.charge + amount, 1)
end

function Troop:onKill()
	self:addCharge(CHARGE_PER_KILL)
end

-- golpe comum, ou carregado se a barra estiver cheia. Retorna true se matou.
function Troop:attack(target): boolean
	local damage = self.damage
	if self.charge >= 1 then
		damage *= CHARGED_MULT
		self.charge = 0
	end
	return target:takeDamage(damage, self.elements[1], self)
end

Troop.CHARGE_PER_SEC = CHARGE_PER_SEC

return Troop
