-- DT: upgrades que o player compra na evolução. perLevel = bônus por nível comprado.
-- Lista inicial de exemplo: completar no design.
return {
	xpPerKill = { name = "+XP", perLevel = 0.05, maxLevel = 10, baseCost = 500, costGrowth = 1.6 },
	goldPerKill = { name = "+Gold", perLevel = 0.05, maxLevel = 10, baseCost = 500, costGrowth = 1.6 },
	nestSpeed = { name = "Faster nest", perLevel = 0.08, maxLevel = 10, baseCost = 800, costGrowth = 1.7 },
	altarCap = { name = "Altar troops", perLevel = 1, maxLevel = 5, baseCost = 3000, costGrowth = 2 }, -- +1 tropa (passes dão +10)
	offlineTime = { name = "Offline earnings time", perLevel = 1800, maxLevel = 4, baseCost = 5000, costGrowth = 2 }, -- +30 min (até 3 h)
	incubatorQueue = { name = "Incubator queue", perLevel = 1, maxLevel = 5, baseCost = 2000, costGrowth = 1.8 }, -- +1 na fila (passe dá +10)
	plotMobTier = { name = "Plot mob tier", perLevel = 1, maxLevel = 4, baseCost = 1000, costGrowth = 2.5 },
	breedSpeed = { name = "Faster Soul Bond", perLevel = 0.05, maxLevel = 10, baseCost = 1500, costGrowth = 1.7 }, -- -5% do tempo (até -50%)
	breedLuck = { name = "Soul Bond luck", perLevel = 0.01, maxLevel = 10, baseCost = 3000, costGrowth = 1.8 }, -- +1% das chances especiais (até +10%: 3% → 3,3%)
}
