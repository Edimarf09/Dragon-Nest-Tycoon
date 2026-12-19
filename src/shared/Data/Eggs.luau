-- DT: ovos. O ovo guarda só a raridade; a espécie é sorteada ao chocar (entre as básicas dessa
-- raridade em Shared.Data.Species). Números PROVISÓRIOS.
local Eggs = {
	-- hatch = segundos chocando
	tiers = {
		common = { name = "Common Egg", hatch = 60, color = Color3.fromRGB(235, 230, 210) },
		uncommon = { name = "Uncommon Egg", hatch = 300, color = Color3.fromRGB(90, 200, 120) },
		rare = { name = "Rare Egg", hatch = 900, color = Color3.fromRGB(170, 110, 240) },
	},

	-- drop por tipo de bicho (Shared.Data.Mobs): chance de cair 1 ovo e o peso de cada raridade
	drops = {
		plotMob = { chance = 0.005, tiers = { common = 1 } }, -- sacada: farm infinito, chance menor
		looseMob = { chance = 0.01, tiers = { common = 1 } }, -- mini ilhas
		miniBoss = { chance = 0.10, tiers = { uncommon = 0.85, rare = 0.15 } }, -- nunca comum
		strongMob = { chance = 0.04, tiers = { uncommon = 0.7, rare = 0.3 } }, -- anel
	},

	-- boss mundial: todo participante ganha 1 ovo. Chance de raro = base + bonus * fração do dano dele.
	worldBoss = { rareBase = 0.1, rareBonus = 0.6 },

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
		if sp.rarity == tier and #sp.elements == 1 then
			local w = if table.find(bossElements, id) then Eggs.cycleWeight else 1
			table.insert(list, { id, w })
			total += w
		end
	end
	for _, e in list do e[2] = e[2] / total * 100 end
	table.sort(list, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
	return list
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
