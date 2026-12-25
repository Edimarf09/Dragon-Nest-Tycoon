-- Caminho de uma tropa: pontos + velocidade máxima + hora de saída (hora do servidor) + velocidade inicial.
-- Servidor e client usam ESTA conta, então os dois veem a tropa no mesmo lugar sem mandar posição toda hora:
-- o servidor só manda a ordem ("move") quando o destino muda; o client anima sozinho.
-- Acelera de v0 até speed em RAMP s e freia até 0 em RAMP s no fim (≈ duração do FlyForward_Start/End e
-- Walk_Start/End); caminho curto = triângulo (não chega na velocidade máxima).
local M = {}
M.RAMP = 1.3

local function profile(r)
	local L = 0
	for i = 1, #r.points - 1 do L += (r.points[i + 1] - r.points[i]).Magnitude end
	local v, v0 = r.speed, math.min(r.v0 or 0, r.speed)
	local p = { L = L, v0 = v0, vp = 0, a = 1, ad = 1, t1 = 0, tc = 0, d1 = 0, dc = 0 }
	if L <= 0 or v <= 0 then return p end
	local a = v / M.RAMP
	local vp = math.min(v, math.sqrt((2 * a * L + v0 * v0) / 2))
	if vp < v0 then -- já vem rápido demais pra esse caminho: só freia
		p.vp, p.ad = v0, v0 * v0 / (2 * L)
		return p
	end
	p.vp, p.a, p.ad = vp, a, a
	p.t1 = (vp - v0) / a
	p.d1 = v0 * p.t1 + a * p.t1 * p.t1 / 2
	p.dc = math.max(0, L - p.d1 - vp * vp / (2 * a))
	p.tc = p.dc / vp
	return p
end

-- distância andada, velocidade agora, segundos até começar a frear (0 = freando/parado)
local function travel(r, t: number): (number, number, number)
	local p = r.p or profile(r)
	r.p = p
	if p.vp <= 0 then return 0, 0, 0 end
	if t < p.t1 then return p.v0 * t + p.a * t * t / 2, p.v0 + p.a * t, p.t1 + p.tc - t end
	if t < p.t1 + p.tc then return p.d1 + p.vp * (t - p.t1), p.vp, p.t1 + p.tc - t end
	local u = t - p.t1 - p.tc
	if u >= p.vp / p.ad then return p.L, 0, 0 end
	return math.min(p.L, p.d1 + p.dc + p.vp * u - p.ad * u * u / 2), p.vp - p.ad * u, 0
end

-- posição, chegou?, direção do trecho, velocidade agora, segundos até começar a frear
function M.at(route, now: number): (Vector3, boolean, Vector3, number, number)
	local pts = route.points
	local left, speed, cruise = travel(route, math.max(0, now - route.t0))
	for i = 1, #pts - 1 do
		local a, b = pts[i], pts[i + 1]
		local len = (b - a).Magnitude
		if left < len - 1e-6 then return a + (b - a) * (left / len), false, (b - a) / len, speed, cruise end
		left -= len
	end
	local n = #pts
	local dir = if n > 1 and (pts[n] - pts[n - 1]).Magnitude > 0 then (pts[n] - pts[n - 1]).Unit else Vector3.zero
	return pts[n], true, dir, 0, 0
end

function M.new(points: { Vector3 }, speed: number, t0: number, v0: number?)
	return { points = points, speed = speed, t0 = t0, v0 = v0 or 0 }
end

return M
