-- DT: loja premium (Robux). id = 0 → ainda não criado no Roblox: no STUDIO a compra é simulada
-- (o servidor entrega direto); no jogo publicado a loja só aparece quando Config.premiumShop liga.
-- Preços em Robux PROVISÓRIOS.
local Premium = {
	-- game passes (compra única; dono consultado no MarketplaceService, não vai pro save)
	passes = {
		-- incubadora: chocar mais ovos AO MESMO TEMPO (todas as incubadoras). Pacote = +1 e +2 juntos
		hatchPlus1 = { name = "Hatch +1 egg at once", robux = 99, id = 0, order = 1, grants = { hatchSlots = 1 } },
		hatchPlus2 = { name = "Hatch +2 eggs at once", robux = 199, id = 0, order = 2, grants = { hatchSlots = 2 } },
		hatchBundle = { name = "Hatch +3 eggs at once (bundle)", robux = 250, id = 0, order = 3, includes = { "hatchPlus1", "hatchPlus2" } },
		queuePlus10 = { name = "Incubator queue +10", robux = 199, id = 0, order = 4, grants = { incubatorQueue = 10 } },
		keepEggProgress = { name = "Keep egg progress", robux = 149, id = 0, order = 5, grants = { keepEggProgress = 1 } },
		-- ouro/XP x2 permanente (o "B" da fórmula do EconomyService). Pacote = os dois
		goldX2 = { name = "Gold x2 forever", robux = 299, id = 0, order = 6 },
		xpX2 = { name = "XP x2 forever", robux = 299, id = 0, order = 6.1 },
		goldXpX2 = { name = "Gold + XP x2 forever", robux = 449, id = 0, order = 6.2, includes = { "goldX2", "xpX2" } },
		-- altar: mais tropas ao mesmo tempo (base 5, ouro +5, Robux +10). Pacotes incluem as partes
		altarPlus1 = { name = "+1 troop on the altar", robux = 99, id = 0, order = 7, grants = { altarCap = 1 } },
		altarPlus2 = { name = "+2 troops on the altar", robux = 199, id = 0, order = 8, grants = { altarCap = 2 } },
		altarPlus3 = { name = "+3 troops on the altar", robux = 299, id = 0, order = 9, grants = { altarCap = 3 } },
		altarPlus4 = { name = "+4 troops on the altar", robux = 399, id = 0, order = 10, grants = { altarCap = 4 } },
		altarBundle123 = { name = "+6 troops (1+2+3 bundle)", robux = 499, id = 0, order = 11, includes = { "altarPlus1", "altarPlus2", "altarPlus3" } },
		altarBundleAll = { name = "+10 troops (full bundle)", robux = 799, id = 0, order = 12, includes = { "altarPlus1", "altarPlus2", "altarPlus3", "altarPlus4" } },
	},
	-- developer products (compra repetida; ProcessReceipt com PurchaseId salvo = nunca entrega 2x)
	products = {
		gold1 = { name = "5,000 gold", robux = 49, id = 0, order = 20, gold = 5000, paidCurrency = true },
		gold2 = { name = "30,000 gold", robux = 199, id = 0, order = 21, gold = 30000, paidCurrency = true },
		rareEgg = { name = "Rare Egg", robux = 149, id = 0, order = 22, egg = "rare", randomItem = true },
		-- chocar agora: vira ITEM no inventário (items.<chave>); gasta no menu da incubadora,
		-- no ovo chocando da mesma raridade
		rushCommon = { name = "Hatch now (Common)", robux = 15, id = 0, order = 23, item = true },
		rushUncommon = { name = "Hatch now (Uncommon)", robux = 39, id = 0, order = 24, item = true },
		rushRare = { name = "Hatch now (Rare)", robux = 79, id = 0, order = 25, item = true },
	},
}

-- boosts x2 por tempo (o "D" da fórmula): vão pro inventário (aba Boosts); usar soma o tempo
-- (só corre com o jogador online). boost = { gold = s, xp = s }. Pacote ouro+XP ≈ 75% da soma.
local BOOSTS = { -- { sufixo, nome, segundos, preço ouro/xp, preço pacote }
	{ "30m", "30 min", 1800, 49, 75 },
	{ "1h", "1 h", 3600, 79, 119 },
	{ "2h", "2 h", 7200, 129, 195 },
	{ "5h", "5 h", 18000, 249, 375 },
}
for i, b in BOOSTS do
	local suffix, label, s, price, bundle = b[1], b[2], b[3], b[4], b[5]
	Premium.products["goldBoost" .. suffix] = { name = "Gold x2 · " .. label, robux = price, id = 0, order = 30 + i, boost = { gold = s } }
	Premium.products["xpBoost" .. suffix] = { name = "XP x2 · " .. label, robux = price, id = 0, order = 40 + i, boost = { xp = s } }
	Premium.products["goldXpBoost" .. suffix] = { name = "Gold + XP x2 · " .. label, robux = bundle, id = 0, order = 50 + i, boost = { gold = s, xp = s } }
end

-- item que choca um ovo dessa raridade: "rare" → "rushRare"
function Premium.rushKey(tier: string): string
	return "rush" .. tier:sub(1, 1):upper() .. tier:sub(2)
end

return Premium
