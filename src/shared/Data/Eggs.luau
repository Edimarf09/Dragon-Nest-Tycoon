-- DT: ovos. O ovo guarda só a raridade; a espécie é sorteada ao chocar (entre as básicas dessa
-- raridade em Shared.Data.Species). Números PROVISÓRIOS.
local Eggs = {
	-- hatch = segundos chocando
	tiers = {
		-- anyElements = choca também espécies de 2 elementos (as outras raridades: só básicas)
		common = { name = "Common Egg", hatch = 60, color = Color3.fromRGB(235, 230, 210), image = "rbxassetid://95686097136945" },
		uncommon = { name = "Uncommon Egg", hatch = 300, color = Color3.fromRGB(90, 200, 120), image = "rbxassetid://96044217149302" },
		rare = { name = "Rare Egg", hatch = 900, color = Color3.fromRGB(60, 140, 255), image = "rbxassetid://95577587281685" },
		epic = { name = "Epic Egg", hatch = 1800, color = Color3.fromRGB(160, 80, 240), image = "rbxassetid://116054370862506" },
		legendary = { name = "Legendary Egg", hatch = 3600, color = Color3.fromRGB(255, 200, 50), image = "rbxassetid://86188090414757", anyElements = true },
		mythic = { name = "Mythic Egg", hatch = 7200, color = Color3.fromRGB(255, 50, 50), image = "rbxassetid://101335272723521", anyElements = true },
	},

	-- drop por tipo de bicho (Shared.Data.Mobs): chance de cair 1 ovo e o peso de cada raridade
	drops = {
		plotMob = { chance = 0.005, tiers = { common = 1 } }, -- sacada: farm infinito, chance menor
		looseMob = { chance = 0.01, tiers = { common = 1 } }, -- mini ilhas
		miniBoss = { chance = 0.10, tiers = { uncommon = 0.80, rare = 0.17, epic = 0.03 } }, -- nunca comum
		strongMob = { chance = 0.04, tiers = { uncommon = 0.65, rare = 0.30, epic = 0.05 } }, -- anel
	},

	-- boss mundial: todo participante ganha 1 ovo. A RARIDADE é sorteada aqui (o elemento do boss não muda
	-- a raridade, só qual espécie sai dentro dela). peso = base × (1 + boost × fração do dano dele).
	-- Sozinho (100% do dano): Mythic ≈ 0,45%. Dano pequeno: ≈ 0,1%.
	worldBoss = {
		base = { uncommon = 60, rare = 30, epic = 8, legendary = 1.9, mythic = 0.1 },
		boost = { uncommon = 0, rare = 2, epic = 4, legendary = 5, mythic = 8 },
	},

	-- ao chocar: tipo do boss da vez pesa mais no sorteio da espécie (dentro da raridade do ovo)
	cycleWeight = 2,

	-- qualidade (estrelas): sorteada ao chocar, multiplica vida e dano da tropa
	quality = {
		{ id = "normal", chance = 0.70, power = 1, stars = 1 },
		{ id = "good", chance = 0.22, power = 1.1, stars = 2 },
		{ id = "great", chance = 0.07, power = 1.25, stars = 3 },
		{ id = "perfect", chance = 0.01, power = 1.5, stars = 4 },
	},
	-- shiny: visual diferente + força (multiplica com a qualidade). Não herda no cruzamento;
	-- pai/mãe shiny só aumentam a chance (shinyParentChance).
	shinyChance = 0.001,
	-- ovo de elemento (Robux): espécie escolhida e chances melhores (ainda é sorteio → mostra as chances)
	boosted = {
		shinyChance = 0.05,
		quality = { normal = 0.40, good = 0.35, great = 0.20, perfect = 0.05 },
	},
	shinyParentChance = 0.01,
	shinyPower = 2,

	-- incubadora: ovos esperando na fila (fora os que chocam). Upgrade de ouro +5, passe +10
	queueBase = 5,
}

-- chances de cada espécie num ovo dessa raridade, com os tipos do boss da vez pesando cycleWeight.
-- Mesma conta do HatchService.RollSpecies. Retorna { {species, %}, ... } do mais provável pro menos.
function Eggs.odds(tier: string, bossElements: { string }): { { any } }
	local Species = require(script.Parent.Species)
	local list, total = {}, 0
	for id, sp in Species do
		if sp.rarity == tier and Eggs.hatchable(sp) then
			local w = Eggs.weight(sp, bossElements)
			table.insert(list, { id, w })
			total += w
		end
	end
	for _, e in list do e[2] = e[2] / total * 100 end
	table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
	return list
end

-- espécie pode sair de ovo? (híbridos comuns só de cruzamento)
function Eggs.hatchable(sp): boolean
	return #sp.elements == 1 or Eggs.tiers[sp.rarity].anyElements == true
end

-- peso no sorteio da espécie: tem algum elemento do boss da vez = cycleWeight
function Eggs.weight(sp, bossElements: { string }): number
	for _, e in sp.elements do
		if table.find(bossElements, e) then return Eggs.cycleWeight end
	end
	return 1
end

-- raridade do ovo do boss mundial. share = fração do dano total (0..1). Retorna { [tier] = peso }
function Eggs.bossWeights(share: number): { [string]: number }
	local w = {}
	for tier, base in Eggs.worldBoss.base do w[tier] = base * (1 + Eggs.worldBoss.boost[tier] * share) end
	return w
end

-- nome do ovo: "Rare Egg", "Fire Egg", "Fire Egg ★★★" (espécie/qualidade fixas = ovo de Robux)
function Eggs.label(egg): string
	if not egg.species then return Eggs.tiers[egg.tier].name end
	local Species = require(script.Parent.Species)
	local name = Species[egg.species].name:gsub(" Dragon", "") .. " Egg"
	for _, q in Eggs.quality do
		if q.id == egg.quality then name ..= " " .. string.rep("★", q.stars) end
	end
	return name
end

-- força do dragão (multiplica vida e dano da tropa). Dragão antigo sem qualidade = normal.
function Eggs.power(dragon): number
	local p = 1
	for _, q in Eggs.quality do
		if q.id == dragon.quality then p = q.power end
	end
	return p * (if dragon.shiny then Eggs.shinyPower else 1)
end

function Eggs.stars(dragon): number
	for _, q in Eggs.quality do
		if q.id == dragon.quality then return q.stars end
	end
	return 1
end

return Eggs
