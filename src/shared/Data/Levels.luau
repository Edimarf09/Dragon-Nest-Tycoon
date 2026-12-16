-- Nível calculado a partir do XP total (o save só guarda o xp). Números provisórios.
local Levels = {}

-- XP pra sair do nível `level` pro próximo
function Levels.toNext(level: number): number
	return math.floor(100 * level ^ 1.5)
end

-- nível atual, XP dentro do nível e XP que falta pro próximo
function Levels.fromXp(xp: number): (number, number, number)
	local level = 1
	while xp >= Levels.toNext(level) do
		xp -= Levels.toNext(level)
		level += 1
	end
	return level, xp, Levels.toNext(level)
end

return Levels
