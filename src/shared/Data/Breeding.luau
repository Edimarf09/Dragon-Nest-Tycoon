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

-- qualidade do filhote pelas estrelas dos pais (fixo, aparece na tela de cruzamento).
-- quality["menor+maior"] = { % de ★, % de ★★, % de ★★★, % de ★★★★ } (soma 100)
Breeding.quality = {
	["1+1"] = { 80, 17, 3, 0 },
	["1+2"] = { 60, 32, 7, 1 },
	["1+3"] = { 45, 35, 17, 3 },
	["1+4"] = { 35, 35, 22, 8 },
	["2+2"] = { 40, 45, 13, 2 },
	["2+3"] = { 25, 42, 28, 5 },
	["2+4"] = { 15, 35, 38, 12 },
	["3+3"] = { 10, 30, 50, 10 },
	["3+4"] = { 5, 20, 50, 25 },
	["4+4"] = { 0, 10, 45, 45 },
}
-- shiny não herda: chance fixa (Eggs.shinyChance), ou Eggs.shinyParentChance se pai ou mãe for shiny

-- chances de qualidade pra um par de estrelas (1..4), em qualquer ordem
function Breeding.qualityOdds(starsA: number, starsB: number): { number }
	return Breeding.quality[math.min(starsA, starsB) .. "+" .. math.max(starsA, starsB)]
end

function Breeding.key(a: string, b: string): string
	return if a < b then a .. "+" .. b else b .. "+" .. a
end

return Breeding
