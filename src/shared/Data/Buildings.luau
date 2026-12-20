-- DT: construções que vão nas placas do plot. Visual: ServerStorage.Buildings.<id> (editor).
-- Cada construção só entra no seu tipo de placa (slot). Dá pra liberar QUALQUER placa bloqueada;
-- o preço sobe conforme o tanto já liberado daquele tipo.
-- station = classe da estação (Classes/<Nome>Station) quando a construção é um timer; cycle = segundos.
-- cost = ouro. xp = XP da 1ª vez que constrói esse tipo; as próximas dão xp * repeatXp (anti-exploit).
-- Números provisórios.
local M = {
	repeatXp = 0.1, -- construir de novo um tipo já construído
	demolishRefund = 0.5, -- demolir devolve metade do ouro (menos do que custou: não vira loop)

	-- tipos de placa: start = as N primeiras já vêm grátis; costs[k] = preço da k-ésima placa comprada
	kinds = {
		altar = { start = 2, costs = { 500, 1500, 4000, 10000 } }, -- em volta do altar (tropas)
		breeding = { start = 1, costs = { 800, 3000 } }, -- na ilha rosa (descobrir dragões)
	},

	list = {
		incubator = { name = "Incubator", slot = "breeding", cost = 100, xp = 50, order = 100, station = "incubator" },
		breedingNest = { name = "Soul Bond Nest", slot = "breeding", cost = 400, xp = 150, order = 101, station = "breeder" }, -- BreedService
	},
}

-- 1 ninho por tipo de básico (fireNest, ghostNest...): preço e XP pela raridade da espécie
local Species = require(script.Parent.Species)
local Elements = require(script.Parent.Elements)
local NEST = { common = { cost = 250, xp = 100 }, uncommon = { cost = 600, xp = 200 }, rare = { cost = 1500, xp = 400 }, epic = { cost = 4000, xp = 800 } }
for i, element in Elements.list do
	local sp = Species[element]
	local tier = NEST[sp.rarity]
	M.list[element .. "Nest"] = {
		name = (sp.name:gsub(" Dragon", "")) .. " Nest", slot = "altar", cost = tier.cost, xp = tier.xp,
		order = i, element = element, station = "nest", cycle = 8,
	}
end

return M
