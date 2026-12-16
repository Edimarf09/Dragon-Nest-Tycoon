-- DT: NPCs do mapa. Números PROVISÓRIOS.
return {
	-- frente do plot: o tier sobe com upgrade (mais ouro, mais difícil); o dono pode voltar de tier
	plotMob = {
		{ maxHp = 50, damage = 4, xp = 1, gold = 2 },
		{ maxHp = 90, damage = 7, xp = 2, gold = 4 },
		{ maxHp = 150, damage = 11, xp = 3, gold = 7 },
		{ maxHp = 240, damage = 16, xp = 5, gold = 12 },
		{ maxHp = 380, damage = 23, xp = 8, gold = 20 },
	},
	looseMob = { maxHp = 120, damage = 9, xp = 3, gold = 5 }, -- soltos ao redor do centro
	strongMob = { maxHp = 400, damage = 25, xp = 10, gold = 18 }, -- perto do centro, somem quando o boss nasce
	miniBoss = { maxHp = 3000, damage = 60, xp = 80, gold = 150, eggDropChance = 0.05 },
	worldBoss = { maxHp = 40000, damage = 150, xp = 600, gold = 1500, eggDropChance = 0.25 },
}
