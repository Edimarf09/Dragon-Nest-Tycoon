-- DT: elementos e tabela de vantagem. Ciclo: Água → Fogo → Ar → Terra → Água.
local STRONG, WEAK = 1.5, 0.75

local Elements = {}

Elements.list = { "water", "fire", "air", "earth" }

-- chart[atacante][defensor] = multiplicador (ausente = 1)
Elements.chart = {
	water = { fire = STRONG, earth = WEAK },
	fire = { air = STRONG, water = WEAK },
	air = { earth = STRONG, fire = WEAK },
	earth = { water = STRONG, air = WEAK },
}

-- Híbrido defende com os dois elementos: os multiplicadores se multiplicam.
function Elements.multiplier(attack: string, defenders: { string }): number
	local m = 1
	local row = Elements.chart[attack] or {}
	for _, d in defenders do
		m *= row[d] or 1
	end
	return m
end

return Elements
