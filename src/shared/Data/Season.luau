-- DT: temporada do Passe (Battle Pass). ~3 meses; acabou → tira o produto antigo de venda e cria o novo
-- (productKey novo em Shared.Data.Premium). Premium valida pelo produto DA temporada (save seasonPremium[productKey]).
-- XP do passe vem SÓ das quests do passe (Shared.Data.Quests). Recompensa entra sozinha ao subir de nível;
-- comprou premium no meio → recebe na hora as premium dos níveis já passados. Acabou: progresso zera.
-- Recompensa: { goldMinutes = n } | { egg = tier } | { item = chave de Premium.products, count = n } | { skin = id }
local Season = {
	id = 1,
	name = "Season 1: Ember Skies",
	startsAt = 1797638400, -- 2026-12-19 00:00 UTC
	endsAt = 1805587200, -- 2027-03-21 00:00 UTC (~3 meses)
	productKey = "seasonPass1",
	tierXp = 500, -- XP do passe por nível
}

-- itens exclusivos da temporada (só dá pra ganhar neste passe). kind: dragon (efeito nas tropas),
-- island (chão do plot), station (ninhos e incubadoras)
Season.skins = {
	emberNests = { name = "Ember Nests", kind = "station", color = Color3.fromRGB(70, 30, 20), material = "CrackedLava" },
	emberAura = { name = "Ember Aura", kind = "dragon", effect = "fire" },
	volcanicIsland = { name = "Volcanic Island", kind = "island", color = Color3.fromRGB(45, 40, 40), material = "Basalt" },
}

-- 30 níveis: [n] = { free = recompensa?, premium = recompensa }
local G = function(min) return { goldMinutes = min } end -- N minutos da renda do jogador
Season.tiers = {
	{ free = G(5), premium = { item = "goldBoost30m" } },
	{ free = nil, premium = G(10) },
	{ free = { egg = "common" }, premium = { item = "rushCommon", count = 2 } },
	{ free = G(5), premium = { item = "xpBoost30m" } },
	{ free = { item = "goldBoost30m" }, premium = { egg = "uncommon" } },
	{ free = nil, premium = G(15) },
	{ free = G(10), premium = { item = "rushUncommon" } },
	{ free = { egg = "common" }, premium = { item = "goldXpBoost30m" } },
	{ free = nil, premium = G(20) },
	{ free = { egg = "uncommon" }, premium = { skin = "emberNests" } },
	{ free = G(10), premium = { item = "goldBoost1h" } },
	{ free = nil, premium = { egg = "uncommon" } },
	{ free = { item = "xpBoost30m" }, premium = G(25) },
	{ free = G(15), premium = { item = "rushRare" } },
	{ free = { egg = "uncommon" }, premium = { skin = "emberAura" } },
	{ free = nil, premium = { item = "goldXpBoost1h" } },
	{ free = G(15), premium = G(30) },
	{ free = { item = "rushCommon" }, premium = { egg = "rare" } },
	{ free = nil, premium = { item = "goldBoost2h" } },
	{ free = { egg = "uncommon" }, premium = { item = "elementEgg" } },
	{ free = G(20), premium = G(45) },
	{ free = nil, premium = { item = "xpBoost1h" } },
	{ free = { item = "goldBoost1h" }, premium = { egg = "rare" } },
	{ free = G(20), premium = { item = "rushRare", count = 2 } },
	{ free = { egg = "rare" }, premium = { item = "goldXpBoost2h" } },
	{ free = nil, premium = G(60) },
	{ free = G(30), premium = { item = "elementEgg" } },
	{ free = { item = "xpBoost1h" }, premium = { egg = "epic" } },
	{ free = nil, premium = { egg = "legendary" } },
	{ free = { skin = "emberNests" }, premium = { skin = "volcanicIsland" } },
}

-- quests especiais da temporada (fixas, uma vez só) → XP do passe
Season.special = {
	{ id = "s1_hatch10", text = "Hatch %d eggs", stat = "hatches", goal = 10, xp = 300 },
	{ id = "s1_boss3", text = "Fight %d World Bosses", stat = "bossKills", goal = 3, xp = 500 },
	{ id = "s1_kills1000", text = "Defeat %d monsters", stat = "kills", goal = 1000, xp = 500 },
	{ id = "s1_gold100k", text = "Earn %d gold", stat = "goldEarned", goal = 100000, xp = 600 },
	{ id = "s1_build10", text = "Build %d buildings", stat = "builds", goal = 10, xp = 300 },
	{ id = "s1_play600", text = "Play %d minutes", stat = "playMinutes", goal = 600, xp = 800 },
}

function Season.active(now: number): boolean
	return now >= Season.startsAt and now < Season.endsAt
end

function Season.tierOf(xp: number): number
	return math.min(#Season.tiers, xp // Season.tierXp)
end

-- texto curto da recompensa: "Gold · 5 min", "Uncommon Egg", "Gold x2 · 30 min ×2", "Ember Aura"
function Season.rewardName(r): string
	local Premium = require(script.Parent.Premium)
	local Eggs = require(script.Parent.Eggs)
	if r.goldMinutes then return `Gold · {r.goldMinutes} min` end -- mesmo nome dos pacotes da loja
	if r.egg then return Eggs.tiers[r.egg].name end
	if r.item then return Premium.products[r.item].name .. (if (r.count or 1) > 1 then " ×" .. r.count else "") end
	if r.skin then return Season.skins[r.skin].name end
	return "?"
end

return Season
