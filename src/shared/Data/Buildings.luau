-- DT: construções que vão nas placas do plot. Visual: ServerStorage.Buildings.<id> (editor).
-- Cada construção só entra no seu tipo de placa (slot). Dá pra liberar QUALQUER placa bloqueada;
-- o preço sobe conforme o tanto já liberado daquele tipo.
-- station = classe da estação (Classes/<Nome>Station) quando a construção é um timer; cycle = segundos.
-- cost = ouro. xp = XP da 1ª vez que constrói esse tipo; as próximas dão xp * repeatXp (anti-exploit).
-- Preços = minutos de renda na hora em que deveriam ser comprados (Cofre: Balanceamento → Teste 7). Provisórios.
local M = {
	repeatXp = 0.1, -- construir de novo um tipo já construído
	demolishRefund = 0.5, -- demolir devolve metade do ouro (menos do que custou: não vira loop)

	-- tipos de placa: start = as N primeiras já vêm grátis; costs[k] = preço da k-ésima placa comprada
	kinds = {
		altar = { start = 2, costs = { 4000, 100000, 2000000, 12000000 } }, -- em volta do altar (tropas)
		breeding = { start = 1, costs = { 2000, 5000000 } }, -- na ilha rosa (descobrir dragões)
	},

	list = {
		incubator = { name = "Incubator", slot = "breeding", cost = 300, xp = 50, order = 100, station = "incubator",
			island = "LotusIsland" }, -- vira a ilha de lótus na ponta da ilha intermediária (Slot:place)
		breedingNest = { name = "Soul Bond Nest", slot = "breeding", cost = 1000, xp = 150, order = 101, station = "breeder",
			island = "SoulBondIsland" }, -- BreedService; vira a ilha de breeding nas pontas laterais (Slot:place)
	},
}

-- 1 ninho por tipo de básico (fireNest, ghostNest...): preço e XP pela raridade da espécie
local Species = require(script.Parent.Species)
local Elements = require(script.Parent.Elements)
local NEST = { common = { cost = 300, xp = 100 }, uncommon = { cost = 1500, xp = 200 }, rare = { cost = 100000, xp = 400 }, epic = { cost = 5000000, xp = 800 } }
for i, element in Elements.list do
	local sp = Species[element]
	local tier = NEST[sp.rarity]
	M.list[element .. "Nest"] = {
		name = (sp.name:gsub(" Dragon", "")) .. " Nest", slot = "altar", cost = tier.cost, xp = tier.xp,
		order = i, element = element, station = "nest", cycle = 8,
	}
end

return M
