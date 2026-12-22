-- "Banco de dados": formato do perfil salvo de cada player (ProfileStore).
-- Regras: só o que não dá pra recalcular. Nível = calculado a partir do xp.
-- Game passes NÃO ficam aqui (consulta o MarketplaceService).
-- Mudou o formato? Sobe o version e migra no DataService.
return {
	version = 2,

	gold = 0, -- o 1º ninho é de graça (BuildService.GiveStarterNest); o 1º upgrade vem das 2 primeiras tropas mortas
	xp = 0,

	-- coleção. uid = string única (HttpService:GenerateGUID)
	dragons = {}, -- [uid] = { species = "fire", obtainedAt = os.time() }
	eggs = {}, -- [uid] = { tier = "common", source = "looseMob" | "worldBoss" | ..., progress = s, incubator = placa? }
	items = {}, -- [itemKey] = quantidade: itens comprados com Robux (rushCommon...: chocar agora; goldBoost30m...)
	boosts = { gold = 0, xp = 0 }, -- segundos de x2 ativo (EconomyService; só corre online)
	album = {}, -- [speciesId] = true (espécies já descobertas)

	-- ilha
	incubators = {}, -- [placa] = { queue = { uid, ... }, startedAt = os.time() } (HatchService)
	breeding = {}, -- [placa] = { a, b = uid dos pais, fromA, fromB = ninho de onde saíram, startedAt, duration, luck } (BreedService)
	buildings = {}, -- [nome da placa] = { id = "fireNest", level = 1 }  (ex.: Altar1, Breeding2)
	unlocked = {}, -- [nome da placa] = true: placas COMPRADAS (as grátis do começo não entram)
	builtOnce = {}, -- [buildingId] = true: já construiu esse tipo (as próximas dão só 10% do XP)
	nestLevel = 1,
	nestSpecies = {}, -- espécies que o ninho gera como tropa (máx. 3, ver sinergia)
	plotTier = 0, -- tier escolhido da sacada (0 = o maior liberado pelo upgrade "Plot mob tier"). BattleService
	upgrades = {}, -- [upgradeId] = nível
	troopConfig = { focus = "nearest", regions = { balcony = true } }, -- Shared.Data.TroopModes

	-- configurações do jogador (volumes 0..1; graphics é placeholder por enquanto)
	settings = { master = 1, music = 0.8, sfx = 1, graphics = "auto" },

	-- retorno
	lastOnline = 0, -- atualizado a cada 5 s online (EconomyService) e ao sair
	offlineRate = 0, -- ouro/min base (só upgrades e passes) pro ganho offline (EconomyService)
	daily = { streak = 0, lastClaim = 0 },

	-- Passe da temporada (SeasonService). id diferente da Season atual = zera. tier/premiumTier = até onde já entregou
	season = { id = 0, xp = 0, tier = 0, premiumTier = 0, special = {} }, -- special[questId] = { progress, claimed }
	seasonPremium = {}, -- [productKey da temporada] = true (comprou o premium daquela temporada)
	permanents = {}, -- [chave de Premium.passes] = true: permanentes já comprados (todos são developer product)
	cosmetics = { owned = {}, equipped = {} }, -- skins exclusivas: owned[skinId] = true, equipped[kind] = skinId
	-- quests (QuestService): quests[sistema][período] = { key, list = { { id, progress, claimed } } }
	quests = { pass = {}, game = {} },

	-- segurança: compras já entregues (ProcessReceipt idempotente)
	purchases = {}, -- [PurchaseId] = true

	-- firstJoin = os.time() da 1ª entrada; robuxSpent = Robux gastos (telemetria: pagou ou não)
	stats = { kills = 0, bossKills = 0, goldEarned = 0, playSeconds = 0, firstJoin = 0, robuxSpent = 0 },
	rankStart = { id = 0, gold = 0, xp = 0 }, -- totais no começo da temporada `id` (RankService: ranking da temporada)
	marcos = {}, -- [marco] = stats.playSeconds quando chegou (Analytics.Mark; ex. level_100, rarity_epic)
}
