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

Elements.colors = {
	water = Color3.fromRGB(60, 140, 240),
	fire = Color3.fromRGB(255, 100, 40),
	air = Color3.fromRGB(220, 245, 255),
	earth = Color3.fromRGB(150, 110, 60),
	light = Color3.fromRGB(255, 245, 170),
	dark = Color3.fromRGB(110, 60, 160),
}

function Elements.color(element: string?): Color3
	return Elements.colors[element] or Color3.new(1, 1, 1)
end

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
