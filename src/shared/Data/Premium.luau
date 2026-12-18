-- DT: loja premium (Robux). id = 0 → ainda não criado no Roblox: no STUDIO a compra é simulada
-- (o servidor entrega direto); no jogo publicado a loja só aparece quando Config.premiumShop liga.
-- Preços em Robux PROVISÓRIOS.
local Premium = {
	-- game passes (compra única; dono consultado no MarketplaceService, não vai pro save)
	passes = {
		incubatorPlus1 = { name = "Incubator queue +1", robux = 99, id = 0, order = 1, grants = { incubatorQueue = 1 } },
		incubatorPlus2 = { name = "Incubator queue +2", robux = 199, id = 0, order = 2, grants = { incubatorQueue = 1 } },
		keepEggProgress = { name = "Keep egg progress", robux = 149, id = 0, order = 3, grants = { keepEggProgress = 1 } },
		goldX2 = { name = "Gold x2", robux = 299, id = 0, order = 4 },
		altarPlus1 = { name = "+1 troop on the altar", robux = 249, id = 0, order = 5, grants = { altarCap = 1 } },
	},
	-- developer products (compra repetida; ProcessReceipt com PurchaseId salvo = nunca entrega 2x)
	products = {
		gold1 = { name = "5,000 gold", robux = 49, id = 0, order = 10, gold = 5000, paidCurrency = true },
		gold2 = { name = "30,000 gold", robux = 199, id = 0, order = 11, gold = 30000, paidCurrency = true },
		rareEgg = { name = "Rare Egg", robux = 149, id = 0, order = 12, egg = "rare", randomItem = true },
		-- chocar agora: vira ITEM no inventário (items.<chave>); gasta no menu da incubadora,
		-- no ovo chocando da mesma raridade
		rushCommon = { name = "Hatch now (Common)", robux = 15, id = 0, order = 13, item = true },
		rushUncommon = { name = "Hatch now (Uncommon)", robux = 39, id = 0, order = 14, item = true },
		rushRare = { name = "Hatch now (Rare)", robux = 79, id = 0, order = 15, item = true },
	},
}

-- item que choca um ovo dessa raridade: "rare" → "rushRare"
function Premium.rushKey(tier: string): string
	return "rush" .. tier:sub(1, 1):upper() .. tier:sub(2)
end

return Premium
