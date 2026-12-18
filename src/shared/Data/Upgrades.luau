-- DT: upgrades que o player compra na evolução. perLevel = bônus por nível comprado.
-- Lista inicial de exemplo: completar no design.
return {
	xpPerKill = { name = "+XP per kill", perLevel = 0.05, maxLevel = 10, baseCost = 500, costGrowth = 1.6 },
	goldPerKill = { name = "+Gold per kill", perLevel = 0.05, maxLevel = 10, baseCost = 500, costGrowth = 1.6 },
	nestSpeed = { name = "Faster nest", perLevel = 0.08, maxLevel = 10, baseCost = 800, costGrowth = 1.7 },
	-- incubadora (vão ser vendidos por Robux/passe na parte de monetização)
	incubatorQueue = { name = "Incubator queue", perLevel = 1, maxLevel = 2, robux = true }, -- +1 ovo na fila por nível
	keepEggProgress = { name = "Keep egg progress", perLevel = 1, maxLevel = 1, robux = true }, -- ovo que volta pra fila não zera
	plotMobTier = { name = "Plot mob tier", perLevel = 1, maxLevel = 4, baseCost = 1000, costGrowth = 2.5 },
}
