-- Nível calculado a partir do XP total (o save só guarda o xp). Números provisórios.
local Levels = {}

-- XP pra sair do nível `level` pro próximo
-- curva: nível 100 ≈ 20 h e nível 1000 ≈ 1.000 h de jogo (medido 2026-12-20, Cofre: Balanceamento 2b)
function Levels.toNext(level: number): number
	return math.floor(50 + 7 * level ^ 1.36)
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
