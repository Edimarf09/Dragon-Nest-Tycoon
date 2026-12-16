-- DT: construções que vão nas placas do plot. Visual: ServerStorage.Buildings.<id> (editor).
-- Cada construção só entra no seu tipo de placa (slot). Dá pra liberar QUALQUER placa bloqueada;
-- o preço sobe conforme o tanto já liberado daquele tipo.
-- station = classe da estação (Classes/<Nome>Station) quando a construção é um timer; cycle = segundos.
-- cost = ouro. xp = XP da 1ª vez que constrói esse tipo; as próximas dão xp * repeatXp (anti-exploit).
-- Números provisórios.
return {
	repeatXp = 0.1, -- construir de novo um tipo já construído
	demolishRefund = 0.5, -- demolir devolve metade do ouro (menos do que custou: não vira loop)

	-- tipos de placa: start = as N primeiras já vêm grátis; costs[k] = preço da k-ésima placa comprada
	kinds = {
		altar = { start = 2, costs = { 500, 1500, 4000, 10000 } }, -- em volta do altar (tropas)
		breeding = { start = 1, costs = { 800, 3000 } }, -- na ilha rosa (descobrir dragões)
	},

	list = {
		fireNest = { name = "Fire Nest", slot = "altar", cost = 250, xp = 100, order = 1, element = "fire", station = "nest", cycle = 8 },
		waterNest = { name = "Water Nest", slot = "altar", cost = 250, xp = 100, order = 2, element = "water", station = "nest", cycle = 8 },
		airNest = { name = "Air Nest", slot = "altar", cost = 250, xp = 100, order = 3, element = "air", station = "nest", cycle = 8 },
		earthNest = { name = "Earth Nest", slot = "altar", cost = 250, xp = 100, order = 4, element = "earth", station = "nest", cycle = 8 },
		incubator = { name = "Incubator", slot = "breeding", cost = 100, xp = 50, order = 10 },
		breedingNest = { name = "Breeding Nest", slot = "breeding", cost = 400, xp = 150, order = 11 },
	},
}
