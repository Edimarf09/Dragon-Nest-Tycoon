-- DT: loja premium (Robux). id = 0 → ainda não criado no Roblox: no STUDIO a compra é simulada
-- (o servidor entrega direto); no jogo publicado item com id = 0 é recusado.
-- Preços em Robux PROVISÓRIOS.
local Premium = {
	-- PERMANENTES (compra única). TUDO é developer product UNLISTED (só compra pelo botão do jogo, que bloqueia
	-- o que a pessoa já tem; posse salva no save "permanents"). Nada de game pass: game pass aparece sempre na
	-- loja do Roblox e lá não dá pra impedir comprar 2× a mesma coisa (pacote/degrau/combo).
	passes = {
		-- incubadora: chocar mais ovos AO MESMO TEMPO (todas as incubadoras). Pacote = +1 e +2 juntos
		hatchPlus1 = { name = "Hatch +1 egg at once", robux = 99, id = 0, order = 1, grants = { hatchSlots = 1 } },
		hatchPlus2 = { name = "Hatch +2 eggs at once", robux = 199, id = 0, order = 2, grants = { hatchSlots = 2 } },
		hatchBundle = { name = "Hatch +3 eggs at once (bundle)", robux = 249, id = 0, order = 3, includes = { "hatchPlus1", "hatchPlus2" } },
		queuePlus10 = { name = "Incubator queue +10", robux = 99, id = 0, order = 4, grants = { incubatorQueue = 10 } },
		keepEggProgress = { name = "Keep egg progress", robux = 99, id = 0, order = 5, grants = { keepEggProgress = 1 } },
		-- ouro/XP x2 permanente (o "B" da fórmula do EconomyService). Pacote = os dois
		goldX2 = { name = "Gold x2 forever", robux = 799, id = 0, order = 6 },
		xpX2 = { name = "XP x2 forever", robux = 299, id = 0, order = 6.1 },
		goldXpX2 = { name = "Gold + XP x2 forever", robux = 899, id = 0, order = 6.2, includes = { "goldX2", "xpX2" } },
		-- ganho offline: degraus (vale o maior). Ter o de 9 h bloqueia o de 3 h (replaces), mas dá pra subir pro de 21 h
		offline3h = { name = "Offline earnings +3 h", robux = 99, id = 0, order = 6.5, grants = { offlineCap = 10800 } },
		offline9h = { name = "Offline earnings +9 h", robux = 199, id = 0, order = 6.6, grants = { offlineCap = 32400 }, replaces = { "offline3h" } },
		offline21h = { name = "Offline earnings +21 h", robux = 349, id = 0, order = 6.7, grants = { offlineCap = 75600 }, replaces = { "offline3h", "offline9h" } },
		-- altar: mais tropas ao mesmo tempo (base 5, ouro +5, Robux +10). Pacotes incluem as partes
		altarPlus1 = { name = "+1 troop on the altar", robux = 99, id = 0, order = 7, grants = { altarCap = 1 } },
		altarPlus2 = { name = "+2 troops on the altar", robux = 199, id = 0, order = 8, grants = { altarCap = 2 } },
		altarPlus3 = { name = "+3 troops on the altar", robux = 299, id = 0, order = 9, grants = { altarCap = 3 } },
		altarPlus4 = { name = "+4 troops on the altar", robux = 399, id = 0, order = 10, grants = { altarCap = 4 } },
		altarBundle123 = { name = "+6 troops (1+2+3 bundle)", robux = 499, id = 0, order = 11, includes = { "altarPlus1", "altarPlus2", "altarPlus3" } },
		altarBundleAll = { name = "+10 troops (full bundle)", robux = 799, id = 0, order = 12, includes = { "altarPlus1", "altarPlus2", "altarPlus3", "altarPlus4" } },
		-- sortes permanentes (+50% cada; Shared.Data.Luck). Poder = P2W → caro
		luckEggDrop = { name = "Egg drop luck +50% forever", robux = 599, id = 0, order = 13, grants = { luck_eggDrop = 0.5 } },
		luckDropRarity = { name = "Drop rarity luck +50% forever", robux = 599, id = 0, order = 13.1, grants = { luck_dropRarity = 0.5 } },
		luckHatchRarity = { name = "Hatch luck +50% forever", robux = 799, id = 0, order = 13.2, grants = { luck_hatchRarity = 0.5 } },
		luckStars = { name = "Star luck +50% forever", robux = 599, id = 0, order = 13.3, grants = { luck_stars = 0.5 } },
		luckShiny = { name = "Shiny luck +50% forever", robux = 999, id = 0, order = 13.4, grants = { luck_shiny = 0.5 } },
		luckBreed = { name = "Soul Bond luck +50% forever", robux = 799, id = 0, order = 13.5, grants = { luck_breed = 0.5 } },
	},
	-- developer products (compra repetida; ProcessReceipt com PurchaseId salvo = nunca entrega 2x)
	products = {
		-- pacote de ouro = ouro de N minutos de jogo pela renda do jogador (EconomyService.PackGold, com piso)
		gold1 = { name = "Gold · 30 min", robux = 49, id = 0, order = 20, goldMinutes = 30, paidCurrency = true },
		gold2 = { name = "Gold · 1 h", robux = 89, id = 0, order = 20.1, goldMinutes = 60, paidCurrency = true },
		gold3 = { name = "Gold · 2 h", robux = 159, id = 0, order = 20.2, goldMinutes = 120, paidCurrency = true },
		gold4 = { name = "Gold · 3 h", robux = 219, id = 0, order = 20.3, goldMinutes = 180, paidCurrency = true },
		gold5 = { name = "Gold · 6 h", robux = 399, id = 0, order = 20.4, goldMinutes = 360, paidCurrency = true },
		gold6 = { name = "Gold · 12 h", robux = 699, id = 0, order = 20.5, goldMinutes = 720, paidCurrency = true },
		gold7 = { name = "Gold · 24 h", robux = 1199, id = 0, order = 20.6, goldMinutes = 1440, paidCurrency = true },
		uncommonEgg = { name = "Uncommon Egg", robux = 39, id = 0, order = 21.5, egg = "uncommon", randomItem = true },
		rareEgg = { name = "Rare Egg", robux = 99, id = 0, order = 22, egg = "rare", randomItem = true },
		epicEgg = { name = "Epic Egg", robux = 299, id = 0, order = 22.1, egg = "epic", randomItem = true },
		legendaryEgg = { name = "Legendary Egg", robux = 599, id = 0, order = 22.2, egg = "legendary", randomItem = true },
		mythicEgg = { name = "Mythic Egg", robux = 1299, id = 0, order = 22.3, egg = "mythic", randomItem = true },
		-- ovo de elemento: vira ITEM; ao usar, a pessoa escolhe o elemento (espécie garantida).
		-- eggPick "boosted" = qualidade/shiny sorteados com chance melhor | "great" = ★★★ fixo, sem sorteio
		elementEgg = { name = "Element Egg", robux = 349, id = 0, order = 22.5, item = true, eggPick = "boosted", randomItem = true },
		elementEgg3 = { name = "Element Egg ★★★", robux = 499, id = 0, order = 22.6, item = true, eggPick = "great" },
		-- chocar agora: vira ITEM no inventário (items.<chave>); gasta no menu da incubadora,
		-- no ovo chocando da mesma raridade
		rushCommon = { name = "Hatch now (Common)", robux = 9, id = 0, order = 23, item = true },
		rushUncommon = { name = "Hatch now (Uncommon)", robux = 19, id = 0, order = 24, item = true },
		rushRare = { name = "Hatch now (Rare)", robux = 39, id = 0, order = 25, item = true },
		rushEpic = { name = "Hatch now (Epic)", robux = 59, id = 0, order = 25.1, item = true },
		rushLegendary = { name = "Hatch now (Legendary)", robux = 99, id = 0, order = 25.2, item = true },
		rushMythic = { name = "Hatch now (Mythic)", robux = 149, id = 0, order = 25.3, item = true },
		-- cruzamento: terminar agora (qualquer raridade) | Lucky Breed = chances especiais ×2 num cruzamento (sorte paga)
		breedNow = { name = "Bond now", robux = 49, id = 0, order = 25.5, item = true },
		luckyBreed = { name = "Lucky Bond", robux = 99, id = 0, order = 25.6, item = true, randomItem = true },
		breedLuckyBundle = { name = "Bond now + Lucky", robux = 129, id = 0, order = 25.7, items = { "breedNow", "luckyBreed" }, randomItem = true },
		-- Premium do Passe da temporada (sem order = não aparece na loja; compra pela tela do Passe).
		-- Temporada nova = produto novo (Season.productKey); o antigo sai de venda no Creator Hub.
		-- sorte do servidor: TODO MUNDO do servidor ganha +50% em todas as sortes por 30 min (compras somam o tempo)
		serverLuck = { name = "Server luck · 30 min (everyone!)", robux = 299, id = 0, order = 26, serverLuck = true },
		seasonPass1 = { name = "Premium Pass · Season 1", robux = 449, id = 0, seasonPass = true },
	},
}

-- poções de sorte: +100% numa sorte por 30 min (inventário, aba Boosts; só corre online). P2W → caro
for i, kind in { "eggDrop", "dropRarity", "hatchRarity", "stars", "shiny", "breed" } do
	local names = { eggDrop = "Egg drop", dropRarity = "Drop rarity", hatchRarity = "Hatch", stars = "Star", shiny = "Shiny", breed = "Soul Bond" }
	Premium.products["luckPotion_" .. kind] = { name = names[kind] .. " luck x2 · 30 min", robux = if kind == "shiny" then 199 else 149,
		id = 0, order = 60 + i, boost = { ["luck_" .. kind] = 1800 } }
end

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

-- ids dos developer products criados no Creator Hub (Monetization → Developer Products, todos Unlisted).
-- Item novo fica com id = 0 (compra simulada no Studio) até entrar aqui.
local IDS = {
	gold3 = 3748866212,
	gold4 = 3748867364,
	gold5 = 3748868829,
	gold6 = 3748869727,
	gold7 = 3748870631,
	breedNow = 3748815182,
	luckyBreed = 3748825168,
	breedLuckyBundle = 3748825677,
	altarBundle123 = 3748320929,
	altarBundleAll = 3748321493,
	altarPlus1 = 3748316709,
	altarPlus2 = 3748317021,
	altarPlus3 = 3748317310,
	altarPlus4 = 3748317620,
	elementEgg = 3748357839,
	elementEgg3 = 3748358905,
	epicEgg = 3748351903,
	gold1 = 3748323003,
	gold2 = 3748325128,
	goldBoost1h = 3748368389,
	goldBoost2h = 3748368905,
	goldBoost30m = 3748367806,
	goldBoost5h = 3748369364,
	goldX2 = 3748276221,
	goldXpBoost1h = 3748376409,
	goldXpBoost2h = 3748376784,
	goldXpBoost30m = 3748376112,
	goldXpBoost5h = 3748377195,
	goldXpX2 = 3748301518,
	hatchBundle = 3748268382,
	hatchPlus1 = 3748265358,
	hatchPlus2 = 3748267749,
	keepEggProgress = 3748274432,
	legendaryEgg = 3748354053,
	mythicEgg = 3748355842,
	offline21h = 3748312220,
	offline3h = 3748308228,
	offline9h = 3748310628,
	queuePlus10 = 3748272449,
	rareEgg = 3748330152,
	rushCommon = 3748362347,
	rushEpic = 3748363560,
	rushLegendary = 3748363903,
	rushMythic = 3748364296,
	rushRare = 3748363174,
	rushUncommon = 3748362728,
	seasonPass1 = 3748379492,
	uncommonEgg = 3748327130,
	xpBoost1h = 3748372545,
	xpBoost2h = 3748372983,
	xpBoost30m = 3748372180,
	xpBoost5h = 3748373327,
	xpX2 = 3748293793,
}
for key, id in IDS do
	(Premium.passes[key] or Premium.products[key]).id = id
end

-- ícone de cada item (card da loja/inventário): assets/game/<chave>.png (fundo transparente; o original de
-- fundo branco, pro Creator Hub, fica em Concepts/images/icones).
local ICONS = {
	gold3 = "rbxassetid://119252608501186",
	gold4 = "rbxassetid://115285809966697",
	gold5 = "rbxassetid://136163505454880",
	gold6 = "rbxassetid://115598451686751",
	gold7 = "rbxassetid://108126510409837",
	breedNow = "rbxassetid://113581438298404",
	luckyBreed = "rbxassetid://88492549726250",
	breedLuckyBundle = "rbxassetid://115567987727524",
	altarBundle123 = "rbxassetid://109217581073499",
	altarBundleAll = "rbxassetid://71357701311309",
	altarPlus1 = "rbxassetid://84591482962961",
	altarPlus2 = "rbxassetid://91251217149153",
	altarPlus3 = "rbxassetid://136993153403778",
	altarPlus4 = "rbxassetid://138229732686470",
	elementEgg = "rbxassetid://112203157336060",
	elementEgg3 = "rbxassetid://131032339980427",
	epicEgg = "rbxassetid://76526407592265",
	gold1 = "rbxassetid://107186474506303",
	gold2 = "rbxassetid://72138354763703",
	goldBoost1h = "rbxassetid://132018497999414",
	goldBoost2h = "rbxassetid://125524730765767",
	goldBoost30m = "rbxassetid://127770339980972",
	goldBoost5h = "rbxassetid://100175210509993",
	goldX2 = "rbxassetid://128979540073163",
	goldXpBoost1h = "rbxassetid://88613318936816",
	goldXpBoost2h = "rbxassetid://105707438063535",
	goldXpBoost30m = "rbxassetid://94991822708537",
	goldXpBoost5h = "rbxassetid://122558703830325",
	goldXpX2 = "rbxassetid://121911865413074",
	hatchBundle = "rbxassetid://80425982865786",
	hatchPlus1 = "rbxassetid://100006283472188",
	hatchPlus2 = "rbxassetid://136164559360910",
	keepEggProgress = "rbxassetid://110079379822207",
	legendaryEgg = "rbxassetid://129386662500089",
	mythicEgg = "rbxassetid://102647091805396",
	offline21h = "rbxassetid://107633384247913",
	offline3h = "rbxassetid://94250034729028",
	offline9h = "rbxassetid://96691018472450",
	queuePlus10 = "rbxassetid://73510150874876",
	rareEgg = "rbxassetid://109158925788084",
	rushCommon = "rbxassetid://112617660589292",
	rushEpic = "rbxassetid://98918508803789",
	rushLegendary = "rbxassetid://120868992486403",
	rushMythic = "rbxassetid://106639482522842",
	rushRare = "rbxassetid://101693034760806",
	rushUncommon = "rbxassetid://138399500001634",
	seasonPass1 = "rbxassetid://109105969064319",
	uncommonEgg = "rbxassetid://110643390681643",
	xpBoost1h = "rbxassetid://128814205908070",
	xpBoost2h = "rbxassetid://75717730447563",
	xpBoost30m = "rbxassetid://137006563248665",
	xpBoost5h = "rbxassetid://93583303292409",
	xpX2 = "rbxassetid://93992393445861",
}
local DESC = { -- [chave] = descrição (janela de confirmação)
	breedNow = "Goes to your inventory. Use it on a Soul Bond Nest to finish the Soul Bond instantly.",
	luckyBreed = "Goes to your inventory. Use it on a Soul Bond Nest while the egg is being made: doubles the chance of a special dragon (Light/Dark, Legendary, Mythic). The odds are shown on the nest.",
	breedLuckyBundle = "Gives 1 Lucky Bond + 1 Bond now. Use Lucky first, then Bond now: special chance x2 and the egg is ready instantly.",
	hatchPlus1 = "Hatch 1 more egg at the same time in every incubator. Forever.",
	hatchPlus2 = "Hatch 2 more eggs at the same time in every incubator. Forever.",
	hatchBundle = "Both incubator passes together: hatch 3 more eggs at the same time. Cheaper than buying them apart!",
	queuePlus10 = "Every incubator queue holds 10 more eggs waiting to hatch. Forever.",
	keepEggProgress = "Taking an egg out of the incubator no longer resets it: it keeps its hatching progress. Forever.",
	goldX2 = "Double ALL the gold you earn. Forever.",
	xpX2 = "Double ALL the XP you earn. Forever.",
	goldXpX2 = "Gold x2 and XP x2 together, forever. Cheaper than buying them apart!",
	altarPlus1 = "Your altar sends 1 more dragon to battle at the same time. Forever.",
	altarPlus2 = "Your altar sends 2 more dragons to battle at the same time. Forever.",
	altarPlus3 = "Your altar sends 3 more dragons to battle at the same time. Forever.",
	altarPlus4 = "Your altar sends 4 more dragons to battle at the same time. Forever.",
	altarBundle123 = "The +1, +2 and +3 altar passes together: 6 more dragons in battle. You can still buy +4 later!",
	altarBundleAll = "All four altar passes together: 10 more dragons in battle at the same time. Best value!",
	offline3h = "Keep earning gold while you are away (30% of your income): +3 hours of offline earnings. Forever.",
	offline9h = "Keep earning gold while you are away (30% of your income): +9 hours of offline earnings (replaces +3 h). Forever.",
	offline21h = "Keep earning gold while you are away (30% of your income): +21 hours of offline earnings (replaces +3 h and +9 h). With the max upgrade: a full day! Forever.",

	uncommonEgg = "Get 1 Uncommon Egg. It hatches into a random uncommon dragon — see the odds below before buying.",
	rareEgg = "Get 1 Rare Egg. It hatches into a random rare dragon — see the odds below before buying.",
	epicEgg = "Get 1 Epic Egg. It hatches into a random epic dragon — see the odds below before buying.",
	legendaryEgg = "Get 1 Legendary Egg. It hatches into a random legendary dragon — see the odds below before buying.",
	mythicEgg = "Get 1 Mythic Egg. It hatches into the rarest dragon in the game — see the odds below before buying.",
	elementEgg = "Goes to your inventory. When used, YOU choose the element: the egg hatches that dragon, with much better quality and shiny odds (see below).",
	elementEgg3 = "Goes to your inventory. When used, YOU choose the element: the egg hatches that dragon with ★★★ quality guaranteed. No luck involved.",
	rushCommon = "Goes to your inventory. Use it on a hatching Common Egg to finish it instantly.",
	rushUncommon = "Goes to your inventory. Use it on a hatching Uncommon Egg to finish it instantly.",
	rushRare = "Goes to your inventory. Use it on a hatching Rare Egg to finish it instantly.",
	rushEpic = "Goes to your inventory. Use it on a hatching Epic Egg to finish it instantly.",
	rushLegendary = "Goes to your inventory. Use it on a hatching Legendary Egg to finish it instantly.",
	rushMythic = "Goes to your inventory. Use it on a hatching Mythic Egg to finish it instantly.",
}
for key, def in Premium.passes do def.image, def.desc = ICONS[key], DESC[key] end
for key, def in Premium.products do
	def.image, def.desc = ICONS[key], DESC[key]
	if def.boost and not (def.boost.gold or def.boost.xp) then -- poção de sorte
		local _, secs = next(def.boost)
		def.desc = "Goes to your inventory. When used, doubles your " .. def.name:match("^(.-) x2") .. " for " .. secs // 60
			.. " minutes of play time (only counts while online). Using more adds time."
	elseif def.boost then
		local secs = def.boost.gold or def.boost.xp
		def.desc = "Goes to your inventory. When used, doubles your " .. (if def.boost.gold and def.boost.xp then "gold and XP"
			elseif def.boost.gold then "gold" else "XP") .. " for " .. secs // 60 .. " minutes of play time (only counts while online). Using more adds time."
	end
	if def.goldMinutes then
		local m = def.goldMinutes
		def.desc = "Instantly get the gold you would earn in " .. (if m < 60 then m .. " minutes" elseif m == 60 then "1 hour" else m // 60 .. " hours")
			.. " of play (based on your current income, without temporary boosts)."
	end
end

-- aba da loja premium: Passes (permanentes) | Boosts | Items
function Premium.tab(key: string): string
	if Premium.passes[key] then return "Passes" end
	return if Premium.products[key].boost then "Boosts" else "Items"
end

-- item que choca um ovo dessa raridade: "rare" → "rushRare"
function Premium.rushKey(tier: string): string
	return "rush" .. tier:sub(1, 1):upper() .. tier:sub(2)
end

return Premium
