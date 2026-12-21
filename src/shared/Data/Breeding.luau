-- DT: cruzamento. Pais A + B → A 35% / B 35% / híbrido 25% / rara 5% (sem híbrido: A 47,5% / B 47,5%).
-- Mesma espécie → ela mesma 95% / rara 5%. As chances aparecem na tela de cruzamento.
-- Escadinha: pai Epic dá chance de Legendary; pai Legendary dá chance de Mythic (2 pais do degrau = chance maior).
-- Sorte (upgrade de ouro breedLuck / item Lucky Breed) multiplica as chances especiais (rara + escadinha).
-- Copiar Legendary/Mythic: no máximo Breeding.copyCap por espécie (senão 1 Mythic virava 6); o que sobra vai pro outro
-- pai (se não for Legendary/Mythic) ou vira Light/Dark.
-- O resultado é um OVO com a espécie já sorteada; qualidade e shiny saem ao chocar (Breeding.quality).
-- Números PROVISÓRIOS.
local Breeding = {}

local TIERS = { "common", "uncommon", "rare", "epic", "legendary", "mythic" }

-- custo (ouro) e tempo (s) pela raridade do pai mais raro
Breeding.cost = { common = 1000, uncommon = 10000, rare = 200000, epic = 10000000, legendary = 30000000, mythic = 50000000 }
Breeding.time = { common = 120, uncommon = 300, rare = 600, epic = 1200, legendary = 2400, mythic = 3600 }
-- escadinha: [raridade do filho] = { com 1 pai do degrau de baixo, com 2 }
Breeding.ladder = { legendary = { 0.03, 0.08 }, mythic = { 0.01, 0.03 } }
Breeding.luckyBreed = 2 -- item de Robux: chances especiais ×2 num cruzamento

Breeding.odds = { parentA = 0.35, parentB = 0.35, hybrid = 0.25, rare = 0.05 }
Breeding.samePairOdds = { same = 0.95, rare = 0.05 }
Breeding.rarePool = { "light", "dark" }
Breeding.copyCap = { legendary = 0.10, mythic = 0.10 }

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

local function species() return require(script.Parent.Species) end -- lazy: Species não depende daqui
local function rank(id) return table.find(TIERS, species()[id].rarity) end

-- raridade do pai mais raro (define custo e tempo)
function Breeding.topRarity(a: string, b: string): string
	return TIERS[math.max(rank(a), rank(b))]
end

-- chances do filhote: { {species, chance 0..1}, ... } do mais provável pro menos. luck = multiplicador (1 = normal).
-- O servidor sorteia com ESTA lista e o client mostra ela: o que aparece na tela é o que vale.
function Breeding.childOdds(a: string, b: string, luck: number): { { any } }
	local sp = species()
	local out = {}
	local function add(id, c) out[id] = (out[id] or 0) + c end

	-- escadinha: degrau acima do pai mais raro (só a partir de Epic)
	local top = math.max(rank(a), rank(b))
	local target = TIERS[top + 1]
	local special = 0
	if Breeding.ladder[target] then
		local n = (if rank(a) == top then 1 else 0) + (if rank(b) == top then 1 else 0)
		special = math.min(0.5, Breeding.ladder[target][n] * luck)
		-- qual nasce: os do degrau que têm elemento dos pais (peso = quantos elementos batem); nenhum → qualquer um
		local pool, total, count = {}, 0, 0
		for id, s in sp do
			if s.rarity ~= target then continue end
			local w = 0
			for _, e in s.elements do
				if table.find(sp[a].elements, e) or table.find(sp[b].elements, e) then w += 1 end
			end
			pool[id] = w
			total += w
			count += 1
		end
		for id, w in pool do add(id, special * (if total > 0 then w / total else 1 / count)) end
	end

	-- resto: regra normal (rara = Light/Dark, com sorte)
	local rare = math.min(0.5, (if a == b then Breeding.samePairOdds.rare else Breeding.odds.rare) * luck)
	local hybrid = Breeding.hybrids[Breeding.key(a, b)]
	local base = {}
	if a == b then
		base[a] = 1 - rare
	elseif hybrid then
		local h = Breeding.odds.hybrid / (1 - Breeding.odds.rare) * (1 - rare)
		base[hybrid] = h
		base[a] = (1 - rare - h) / 2
		base[b] = (1 - rare - h) / 2
	else
		base[a] = (1 - rare) / 2
		base[b] = (1 - rare) / 2
	end
	-- teto de cópia: tira dos pais Legendary/Mythic e devolve pra quem sobrou
	local spill, rest = 0, 0
	for id, c in base do
		local cap = Breeding.copyCap[sp[id].rarity]
		if cap then
			spill += math.max(0, c - cap)
			base[id] = math.min(c, cap)
		else
			rest += c
		end
	end
	if rest > 0 then
		for id, c in base do
			if not Breeding.copyCap[sp[id].rarity] then base[id] = c + spill * c / rest end
		end
	else
		rare += spill
	end
	for _, id in Breeding.rarePool do base[id] = (base[id] or 0) + rare / #Breeding.rarePool end
	for id, c in base do add(id, c * (1 - special)) end

	local list = {}
	for id, c in out do
		if c > 0 then table.insert(list, { id, c }) end
	end
	table.sort(list, function(x, y) return x[2] > y[2] or (x[2] == y[2] and x[1] < y[1]) end)
	return list
end

return Breeding
