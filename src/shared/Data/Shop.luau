-- DT: loja em ouro. Preços PROVISÓRIOS (balancear depois). Upgrades: Shared.Data.Upgrades.
local Shop = {}

-- ovo por ouro: incomum e raro bem mais caros (continuam saindo de mini boss/anel/boss)
Shop.eggs = { common = 3000, uncommon = 50000, rare = 5000000 }
Shop.eggOrder = { "common", "uncommon", "rare" }

-- preço do próximo nível de um upgrade (sobe a cada compra)
function Shop.upgradeCost(def, level: number): number
	return math.floor(def.baseCost * def.costGrowth ^ level)
end

return Shop
