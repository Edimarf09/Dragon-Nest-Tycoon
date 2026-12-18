-- DT: ovos. O ovo guarda só a raridade; a espécie é sorteada ao chocar (entre as básicas dessa
-- raridade em Shared.Data.Species). Números PROVISÓRIOS.
return {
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

	-- incubadora: 1 ovo por vez; upgrades (Shared.Data.Upgrades) aumentam a fila e mantêm o progresso
	queueBase = 1,
}
