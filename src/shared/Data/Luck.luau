-- DT: sortes (cofre "Sistema de sorte", aprovado 2026-12-26). Cada sorte = multiplicador:
--   1 + upgrade de ouro + passes (grants luck_<sorte>) + poção ativa (boosts.luck_<sorte>) + sorte do servidor, até o teto.
-- Chance simples: chance × sorte. Tabela de raridades: Luck.push (só as faixas acima da base crescem).
-- Números PROVISÓRIOS.
local Luck = {
	kinds = {
		eggDrop = { name = "Egg drop luck", cap = 3, upgrade = "eggDropLuck" }, -- bicho dropar ovo
		dropRarity = { name = "Drop rarity luck", cap = 3, upgrade = "dropRarityLuck" }, -- raridade do ovo dropado
		hatchRarity = { name = "Hatch luck", cap = 3, upgrade = "hatchRarityLuck" }, -- pirâmide do ovo ao chocar
		stars = { name = "Star luck", cap = 3, upgrade = "starLuck" }, -- ★★ a ★★★★ ao chocar
		shiny = { name = "Shiny luck", cap = 5, upgrade = "shinyLuck" }, -- shiny ao chocar (ovo e Soul Bond)
		breed = { name = "Soul Bond luck", cap = 3, upgrade = "breedLuck" }, -- filhote especial no Soul Bond
	},
	potion = 1, -- poção ativa: +100%
	server = 0.5, -- sorte do servidor (alguém comprou): +50% em todas, pra todo mundo
	serverTime = 1800, -- segundos de cada compra da sorte do servidor (soma)
}

local ORDER = { common = 1, uncommon = 2, rare = 3, epic = 4, legendary = 5, mythic = 6 }

-- tabela { [raridade] = peso }: as raridades acima de `base` × luck; devolve uma cópia (soma igual à original)
function Luck.push(weights: { [string]: number }, base: string, luck: number): { [string]: number }
	local out, before, after = {}, 0, 0
	for tier, w in weights do
		before += w
		out[tier] = if ORDER[tier] > ORDER[base] then w * luck else w
		after += out[tier]
	end
	for tier, w in out do out[tier] = w * before / after end
	return out
end

return Luck
