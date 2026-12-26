-- DT: upgrades que o player compra com ouro. perLevel = bônus por nível. Preço: Shop.upgradeCost (base × growth^nível).
-- Muitos níveis com passo pequeno (Cofre: Balanceamento → "Upgrades v2"): o número sempre sobe.
-- cat = aba/ordem no painel (dragons, mobs, economy). Chaves antigas mantidas (o save guarda upgrades[chave] = nível).
-- Custos: simulação da progressão (Cofre: Balanceamento → Teste 7): tudo no máximo ≈ 240 h. Números PROVISÓRIOS.
-- mult = true: cada nível multiplica o anterior ((1 + perLevel)^nível); sem mult, soma (nível × perLevel).
local function up(cat, order, name, perLevel, maxLevel, baseCost, costGrowth, mult)
	return { cat = cat, order = order, name = name, perLevel = perLevel, maxLevel = maxLevel, baseCost = baseCost,
		costGrowth = costGrowth, mult = mult }
end

return {
	-- dragões (tropas): BattleService.spawnTroop / Troop
	troopDamage = up("dragons", 1, "Dragon damage", 0.05, 50, 10, 1.45, true), -- ×1,05 dano (nível 50 = ×11). 1º nível = 2 tropas comuns mortas
	troopHp = up("dragons", 2, "Dragon HP", 0.05, 50, 10, 1.45, true), -- ×1,05 vida
	attackSpeed = up("dragons", 3, "Attack speed", 0.006, 50, 80, 1.4), -- −0,6% do tempo entre golpes
	specialCharge = up("dragons", 4, "Special charge", 0.02, 50, 80, 1.4), -- +2% velocidade da barra do especial
	specialPower = up("dragons", 5, "Special power", 0.04, 50, 100, 1.4), -- +4% do dano do especial (3× → 9×)
	wingSpeed = up("dragons", 6, "Wing speed", 0.01, 50, 60, 1.4), -- +1% velocidade de voo
	nestSpeed = up("dragons", 7, "Faster nest", 0.01, 50, 100, 1.4), -- −1% do tempo do ninho
	lastBreath = up("dragons", 8, "Last breath", 0.1, 50, 40, 1.4), -- +10% ouro/XP quando a tropa morre
	altarCap = up("dragons", 9, "Altar troops", 1, 5, 3000, 6), -- +1 tropa em campo (passes dão +10)

	-- bichos da sacada: bicho mais difícil = drop maior (drop = bônus de ouro/XP por nível)
	plotMobTier = up("mobs", 1, "Plot mob tier", 1, 4, 1500, 6), -- libera o próximo tier (o dono escolhe qual usar)
	mobHp = { cat = "mobs", order = 2, name = "Mob HP (+drop)", perLevel = 0.03, drop = 0.02, maxLevel = 50, baseCost = 80, costGrowth = 1.4, mult = true },
	mobDamage = { cat = "mobs", order = 3, name = "Mob damage (+drop)", perLevel = 0.03, drop = 0.02, maxLevel = 50, baseCost = 80, costGrowth = 1.4, mult = true },
	mobGold = up("mobs", 4, "Mob gold", 0.01, 50, 60, 1.4), -- +1% ouro do bicho
	mobXp = up("mobs", 5, "Mob XP", 0.01, 50, 60, 1.4), -- +1% XP do bicho
	moreMobs = up("mobs", 6, "More mobs", 1, 4, 2000, 5), -- +1 bicho na sacada (4 → 8)
	mobRespawn = up("mobs", 7, "Faster respawn", 0.1, 25, 150, 1.9), -- −0,1 s pro bicho voltar (5 s → 2,5 s)

	-- economia e outros
	goldPerKill = up("economy", 1, "+Gold", 0.05, 50, 100, 1.45, true), -- ×1,05 em todo ouro ganho
	xpPerKill = up("economy", 2, "+XP", 0.01, 50, 100, 1.4), -- +1% de todo XP ganho
	offlineTime = up("economy", 3, "Offline earnings time", 1800, 4, 5000, 8), -- +30 min (até 3 h)
	incubatorQueue = up("economy", 4, "Incubator queue", 1, 5, 2000, 4), -- +1 na fila (passe dá +10)
	breedSpeed = up("economy", 5, "Faster Soul Bond", 0.01, 50, 300, 1.4), -- −1% do tempo (até −50%)
	breedLuck = up("economy", 6, "Soul Bond luck", 0.002, 50, 500, 1.4), -- +0,2% das chances especiais (até +10%)

	-- sortes (Shared.Data.Luck; cofre "Sistema de sorte"): +1% por nível, até +50% (grátis e lento)
	eggDropLuck = up("economy", 7, "Egg drop luck", 0.01, 50, 400, 1.4), -- bicho dropar ovo
	dropRarityLuck = up("economy", 8, "Drop rarity luck", 0.01, 50, 600, 1.4), -- raridade do ovo dropado
	hatchRarityLuck = up("economy", 9, "Hatch luck", 0.01, 50, 600, 1.4), -- pirâmide do ovo ao chocar
	starLuck = up("economy", 10, "Star luck", 0.01, 50, 500, 1.4), -- estrelas ao chocar
	shinyLuck = up("economy", 11, "Shiny luck", 0.01, 50, 1000, 1.45), -- shiny ao chocar
}
