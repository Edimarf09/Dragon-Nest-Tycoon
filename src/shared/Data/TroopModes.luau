-- DT: como as tropas escolhem alvo. Foco = critério na hora de ESCOLHER o alvo (em combate não muda).
-- Região = onde a tropa pode ir. O jogador configura (painel TROOPS); o servidor guarda e valida.
return {
	focus = { "nearest", "lowestHp", "highestHp", "advantage" },
	focusNames = {
		nearest = "Nearest",
		lowestHp = "Lowest HP",
		highestHp = "Highest HP",
		advantage = "Element advantage", -- prefere quem o elemento da tropa derrota
	},

	regions = { "balcony", "islands", "miniBoss", "ring", "greatIsle" },
	regionNames = {
		balcony = "Balconies",
		islands = "Floating islands",
		miniBoss = "Mini bosses",
		ring = "Ring",
		greatIsle = "Great Isle",
	},
	-- tipo de bicho (Shared.Data.Mobs) → região
	mobRegion = {
		plotMob = "balcony",
		looseMob = "islands",
		miniBoss = "miniBoss",
		strongMob = "ring",
		worldBoss = "greatIsle",
	},
}
