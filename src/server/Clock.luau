-- Relógio da luta, dos ninhos e dos respawns. Velocidade 1 no jogo; só o Test (Studio) acelera, pra medir horas em minutos.
-- Fora dele (tempo real de propósito): ovos, Soul Bond, boosts, offline, quests (os.time).
local M = { speed = 1 }
local mark, base = os.clock(), 0

function M.now(): number
	return base + (os.clock() - mark) * M.speed
end

function M.wait(seconds: number)
	return task.wait(seconds / M.speed)
end

function M.delay(seconds: number, fn)
	return task.delay(seconds / M.speed, fn)
end

function M.setSpeed(speed: number)
	base, mark = M.now(), os.clock()
	M.speed = speed
end

return M
