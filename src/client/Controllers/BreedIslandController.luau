-- Ilha de breeding (tag "SoulBondIsland"): balanço, runas, luzes, ovo e faíscas. Só no client.
-- O servidor liga/desliga com o atributo do modelo: island:SetAttribute("Working", true/false).
-- O ovo: qualquer BasePart/Model ANCORADO dentro da pasta `Egg`, com o pivô no fundo do ovo, embala no cesto.
-- Fórmulas da prévia aprovada: Concepts/Island/Breeding/anim/FX_SPEC.md.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local FAR = 350 -- studs da câmera; mais longe que isso a ilha fica parada
local BLEND = 0.8
local DIM, LIT = Color3.fromRGB(85, 90, 100), Color3.fromRGB(205, 190, 150) -- DIM puxa pro azul: Neon escuro com vértice dourado vira vermelho
local RUNE_FADE = 0.65 -- transparência das runas apagadas (o chão aparece e elas ficam discretas)
local BEAT = 16 / 3
local EGG = Vector3.new(0, 8.2, 11)
local MOTES = 18
local SWAY = { -- pivô, sobe {idle, working}, gX {idle, working, período, fase}, gY {idem}
	CanopyL = { Vector3.new(22, 34, 13), { 0.2, 0.4 }, { 0.25, 0.6, 8, 0.3 }, { 0.5, 1.2, BEAT, 0.2 }, 0 },
	CanopyR = { Vector3.new(-22, 34, 13), { 0.2, 0.4 }, { 0.25, 0.6, 8, 0.3 }, { 0.5, 1.2, BEAT, 0.2 }, 0.19 },
	TuftL = { Vector3.new(38.5, 24, 12.8), { 0, 0 }, { 0.6, 0.8, BEAT, 0.3 }, { 1.5, 1.8, 4, 0 }, 0.1 },
	TuftR = { Vector3.new(-39, 23.5, 11.5), { 0, 0 }, { 0.6, 0.8, BEAT, 0.3 }, { 1.5, 1.8, 4, 0 }, 0.43 },
}
for i, d in { -- lanternas: pivô, período, fase
	{ Vector3.new(16.4, 26.36, 13), 3.2, 0 }, { Vector3.new(8.5, 29.99, 13), 4, 0.35 },
	{ Vector3.new(-0.2, 32.66, 13), 3.2, 0.62 }, { Vector3.new(-7.6, 30.45, 13), 4, 0.81 },
	{ Vector3.new(-16, 26.36, 13), 3.2, 0.27 }, { Vector3.new(35.6, 16.98, 14.8), 3.2, 0.48 },
	{ Vector3.new(-36.2, 18.42, 10.6), 3.2, 0.9 },
} do
	local def = { d[1], { 0, 0 }, { 0.8, 2, d[2], 0.2 }, { 2, 5, d[2], 0 }, d[3] }
	SWAY["Lantern" .. i], SWAY["LanternGlow" .. i] = def, def
end
local SPIN = { RuneOuterL = 1, RuneInnerR = 1, RuneInnerL = -1, RuneOuterR = -1 }
local GLOW = { -- atraso da onda de luz (s), fase da respiração
	RuneOuterL = { 0, 0 }, RuneInnerL = { 0, 0 }, RuneOuterR = { 0, 0 }, RuneInnerR = { 0, 0 },
	PedRune = { 0.35, 0.1 }, BellGlow = { 0.7, 0.2 },
	LanternGlow6 = { 1.1, 0.78 }, LanternGlow7 = { 1.1, 0.91 }, LanternGlow1 = { 1.5, 0.13 }, LanternGlow5 = { 1.5, 0.65 },
	LanternGlow2 = { 1.9, 0.26 }, LanternGlow4 = { 1.9, 0.52 }, LanternGlow3 = { 2.3, 0.39 },
}

local M = {}
local islands = {} -- [Model] = estado

local function smooth(a, b, x)
	local k = math.clamp((x - a) / (b - a), 0, 1)
	return k * k * (3 - 2 * k)
end
local function mix(a, b, w) return a + (b - a) * w end
local function wave(t, period, phase) return math.sin(2 * math.pi * (t / period + phase)) end
local function tilt(gx, gy) return CFrame.Angles(0, 0, math.rad(gy)) * CFrame.Angles(-math.rad(gx), 0, 0) end

-- faísca i (0..17): CFrame na ilha e altura; sai da beirada do ninho e entra no ovo
local function mote(i, tw, w)
	local s = if i % 2 == 0 then -1 else 1
	local k = i // 2
	local j = k % 3
	local c = tw - ((i * 0.618) % 1) * 4.5
	local u = (c % 4.5) / 4
	if c < 0 or u >= 1 then return nil, 0 end
	local a = math.rad(-58 + 24 * k + (if s < 0 then 0 else 10))
	local e = math.rad(10 + 20 * j)
	local out = Vector3.new(-s * math.cos(e), 0, -math.sin(e))
	local p0 = Vector3.new(-s * (24 - 13 * math.cos(a)), 0.8, -8 + 13 * math.sin(a))
	local p1 = p0 + Vector3.new(0, 9 + 1.5 * j, 0)
	local p3 = Vector3.new(0, 14.4 + 0.5 * j, 11) + out * 3.3
	local p2 = p3 + out * 5 + Vector3.new(0, 6, 0)
	local v = 0.4 * u + 0.6 * smooth(0, 1, u)
	local q = 1 - v
	local g = i * 2.4 + 2 * math.pi * u
	local r = 0.25 * (1 - u)
	local pos = p0 * q ^ 3 + p1 * (3 * q * q * v) + p2 * (3 * q * v * v) + p3 * v ^ 3
		+ Vector3.new(-r * math.cos(g), 0, r * math.sin(g))
	local height = (0.85 + 0.35 * ((i * 0.382) % 1)) * smooth(0, 0.15, u) * (1 - smooth(0.65, 1, u)) * w
	return CFrame.new(pos) * CFrame.Angles(0, math.rad(120) * u + g, 0), height
end

function M.Add(model)
	if islands[model] then return end
	local moving = model:WaitForChild("Moving", 30)
	local egg = model:WaitForChild("Egg", 30)
	local fx = model:WaitForChild("FX", 30)
	if not (moving and egg and fx) or islands[model] or not model:IsDescendantOf(workspace) then return end
	local folder = Instance.new("Folder")
	folder.Name = "FXLive"
	local s = {
		model = model, egg = egg, folder = folder, now = 0, blend = 0, tw = 0, turn = 0, working = false,
		sway = {}, spin = {}, glow = {}, motes = {},
	}
	for _, part in moving:GetChildren() do
		local id = part.Name:gsub("^Breed_", "")
		local rest = part:GetAttribute("Rest") -- lugar na ilha (gravado no molde: a ilha pode estar subindo agora)
		if SWAY[id] then
			table.insert(s.sway, { part = part, def = SWAY[id], rest = CFrame.new(-SWAY[id][1]) * rest })
		elseif SPIN[id] then
			table.insert(s.spin, { part = part, dir = SPIN[id], rest = rest })
		end
		if GLOW[id] then table.insert(s.glow, { part = part, def = GLOW[id], fade = id:find("Rune") ~= nil }) end
	end
	for i = 0, MOTES - 1 do
		local part = fx.Breed_Mote:Clone()
		part.Transparency = 1
		part.Parent = folder
		s.motes[i] = part
	end
	folder.Parent = model
	local function sync()
		local on = model:GetAttribute("Working") == true
		if on and not s.working then s.tw = 0 end
		s.working = on
	end
	sync()
	s.conn = model:GetAttributeChangedSignal("Working"):Connect(sync)
	islands[model] = s
	return s
end

function M.Remove(model)
	local s = islands[model]
	if not s then return end
	islands[model] = nil
	s.conn:Disconnect()
	s.folder:Destroy()
end

function M.Step(dt)
	local parts, cframes = {}, {}
	local eye = workspace.CurrentCamera.CFrame.Position
	for model, s in islands do
		local home = model:GetPivot()
		if (home.Position - eye).Magnitude > FAR then continue end
		s.now += dt
		s.tw += dt
		s.blend = math.clamp(s.blend + (if s.working then dt else -dt) / BLEND, 0, 1)
		local t, w = s.now, smooth(0, 1, s.blend)
		s.turn += 2 * math.pi / 18.4 * w * dt
		for _, o in s.sway do
			local d, p = o.def, o.def[5]
			local up = mix(d[2][1], d[2][2], w) * wave(t, BEAT, p)
			local gx = mix(d[3][1], d[3][2], w) * wave(t, d[3][3], p + d[3][4])
			local gy = mix(d[4][1], d[4][2], w) * wave(t, d[4][3], p + d[4][4])
			table.insert(parts, o.part)
			table.insert(cframes, home * CFrame.new(d[1] + Vector3.new(0, up, 0)) * tilt(gx, gy) * o.rest)
		end
		for _, o in s.spin do
			table.insert(parts, o.part)
			table.insert(cframes, home * o.rest * CFrame.Angles(0, o.dir * s.turn, 0))
		end
		for _, o in s.glow do
			local u = (math.max(0, s.tw - o.def[1]) / 4) % 1
			local on = 0.6 + 0.4 * smooth(0, 0.3, u) * (1 - smooth(0.3, 1, u))
			o.part.Color = DIM:Lerp(LIT, mix(0.1 + 0.1 * wave(t, BEAT, o.def[2]), on, w))
			if o.fade then o.part.Transparency = RUNE_FADE * (1 - w) end
		end
		local lift = w * 0.075 * (1 - math.cos(2 * math.pi * t / BEAT))
		local at = home * CFrame.new(EGG + Vector3.new(0, lift, 0)) * tilt(w * wave(t, BEAT, 0.3), w * 4 * wave(t, 4, 0))
		for _, egg in s.egg:GetChildren() do
			if egg:IsA("PVInstance") then egg:PivotTo(at) end
		end
		for i, part in s.motes do
			local cf, height = mote(i, s.tw, w)
			if height < 0.02 then
				part.Transparency = 1
				continue
			end
			part.Transparency = 0
			part.Size = Vector3.new(0.533, 1, 0.533) * height
			table.insert(parts, part)
			table.insert(cframes, home * cf)
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function M.Start()
	local function add(model)
		if model:IsDescendantOf(workspace) then M.Add(model) end
	end
	CollectionService:GetInstanceAddedSignal("SoulBondIsland"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("SoulBondIsland"):Connect(M.Remove)
	for _, model in CollectionService:GetTagged("SoulBondIsland") do task.spawn(add, model) end
	RunService.PreRender:Connect(M.Step)
end

return M
