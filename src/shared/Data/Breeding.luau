-- DT: cruzamento. Pais A + B → A 35% / B 35% / híbrido 25% / rara 5%.
-- Mesma espécie → ela mesma 95% / rara 5%. As chances aparecem na tela de cruzamento.
local Breeding = {}

Breeding.odds = { parentA = 0.35, parentB = 0.35, hybrid = 0.25, rare = 0.05 }
Breeding.samePairOdds = { same = 0.95, rare = 0.05 }
Breeding.rarePool = { "light", "dark" }

-- par de básicos (ordem alfabética, unidos por "+") → híbrido
Breeding.hybrids = {
	["fire+water"] = "steam",
	["earth+fire"] = "lava",
	["air+fire"] = "ember",
	["air+water"] = "storm",
	["earth+water"] = "mud",
	["air+earth"] = "dust",
}

function Breeding.key(a: string, b: string): string
	return if a < b then a .. "+" .. b else b .. "+" .. a
end

return Breeding
