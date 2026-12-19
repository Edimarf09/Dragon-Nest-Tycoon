-- "Banco de dados": formato do perfil salvo de cada player (ProfileStore).
-- Regras: só o que não dá pra recalcular. Nível = calculado a partir do xp.
-- Game passes NÃO ficam aqui (consulta o MarketplaceService).
-- Mudou o formato? Sobe o version e migra no DataService.
return {
	version = 2,

	gold = 300, -- dá pro 1º ninho (250); sem isso o jogador novo trava (sem tropa = sem ouro)
	xp = 0,

	-- coleção. uid = string única (HttpService:GenerateGUID)
	dragons = {}, -- [uid] = { species = "fire", obtainedAt = os.time() }
	eggs = {}, -- [uid] = { tier = "common", source = "looseMob" | "worldBoss" | ..., progress = s, incubator = placa? }
	items = {}, -- [itemKey] = quantidade: itens comprados com Robux (rushCommon...: chocar agora; goldBoost30m...)
	boosts = { gold = 0, xp = 0 }, -- segundos de x2 ativo (EconomyService; só corre online)
	album = {}, -- [speciesId] = true (espécies já descobertas)

	-- ilha
	incubators = {}, -- [placa] = { queue = { uid, ... }, startedAt = os.time() } (HatchService)
	breeding = nil, -- { parentA = uid, parentB = uid, readyAt = timestamp } ou nil
	buildings = {}, -- [nome da placa] = { id = "fireNest", level = 1 }  (ex.: Altar1, Breeding2)
	unlocked = {}, -- [nome da placa] = true: placas COMPRADAS (as grátis do começo não entram)
	builtOnce = {}, -- [buildingId] = true: já construiu esse tipo (as próximas dão só 10% do XP)
	nestLevel = 1,
	nestSpecies = {}, -- espécies que o ninho gera como tropa (máx. 3, ver sinergia)
	plotMobs = { unlockedTier = 1, activeTier = 1 },
	upgrades = {}, -- [upgradeId] = nível
	troopConfig = { focus = "nearest", regions = { balcony = true } }, -- Shared.Data.TroopModes

	-- configurações do jogador (volumes 0..1; graphics é placeholder por enquanto)
	settings = { master = 1, music = 0.8, sfx = 1, graphics = "auto" },

	-- retorno
	lastOnline = 0, -- atualizado a cada 5 s online (EconomyService) e ao sair
	offlineRate = 0, -- ouro/min base (só upgrades e passes) pro ganho offline (EconomyService)
	daily = { streak = 0, lastClaim = 0 },

	-- segurança: compras já entregues (ProcessReceipt idempotente)
	purchases = {}, -- [PurchaseId] = true

	stats = { kills = 0, bossKills = 0, goldEarned = 0, playSeconds = 0 },
}
