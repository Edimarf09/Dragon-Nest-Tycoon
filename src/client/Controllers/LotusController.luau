-- Ilha de lótus (tag "LotusIsland"): animação da flor, ondas e brilhos. Só no client.
-- O servidor liga/desliga com o atributo do modelo: island:SetAttribute("Working", true/false).
-- O ovo: qualquer BasePart/Model ANCORADO dentro da pasta `Egg`, com o pivô no fundo do ovo, acompanha o balanço.
-- Números da prévia aprovada: Concepts/Island/Lotus/anim/FX_SPEC.md.
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local FADE = 0.5
local FAR = 350 -- studs da câmera; mais longe que isso os efeitos param (a flor continua)
local POOL = Vector3.new(0, 2.81, 3) -- centro do lago, relativo ao pivô da ilha
local RIPPLES = { -- shift = centro da caixa da malha - centro do lago (os arcos são tortos)
	{ name = "Lotus_Ripple1", radius = 4.6, reach = 12, shift = Vector3.new(-0.014, 0, 0) },
	{ name = "Lotus_Ripple2", radius = 7.6, reach = 18, shift = Vector3.new(0.018, 0, -0.079) },
	{ name = "Lotus_Ripple3", radius = 11.2, reach = 23.5, shift = Vector3.new(0.08, 0, -0.637) },
}
local WAVES = { idle = { life = 6, every = 2, alpha = 0.6 }, working = { life = 4, every = 2 / 3, alpha = 0.85 } }
local SPARKS = { -- x, y, z relativos ao pivô, tamanho, atraso
	{ -4.415, 3.671, -10.286, 1, 0 }, { 2.941, 3.453, -13.236, 0.763, 2.5 },
	{ -11.671, 3.525, -15.176, 0.84, 1 }, { -12.802, 3.489, 6.96, 0.801, 3.5 },
	{ -7.428, 3.671, 22.107, 1, 1.5 }, { 7.573, 3.453, 15.948, 0.763, 3 },
	{ 20.771, 3.58, -3.617, 0.9, 0.5 }, { 10.144, 3.416, -16.522, 0.719, 2 },
}
local SPARK_LIFE, SPARK_CYCLE, SPARK_RISE = 3.2, 4, 3.5

local M = {}
local islands = {} -- [Model] = estado

local function smooth(a, b, x)
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function setWorking(s, on)
	if s.working == on then return end
	s.working = on
	if on then s.sparkStart = s.now end
	local from, to = if on then s.idle else s.work, if on then s.work else s.idle
	from:Stop(FADE)
	to:Play(FADE)
end

local function spark(folder, template, p, size, delay)
	local part = template:Clone()
	part.Transparency = 1
	part.Parent = folder
	return { part = part, pos = p, full = template.Size * size * 1.35, delay = delay }
end

function M.Add(model)
	if islands[model] then return end
	local flower = model:WaitForChild("Flower", 30)
	local fx = model:WaitForChild("FX", 30)
	if not (flower and fx) or islands[model] or not model:IsDescendantOf(workspace) then return end
	local animator = flower.AnimationController.Animator
	local folder = Instance.new("Folder")
	folder.Name = "FXLive"
	local s = {
		model = model, egg = model:WaitForChild("Egg"), bone = flower:FindFirstChild("EggPoint", true),
		idle = animator:LoadAnimation(flower.Idle), work = animator:LoadAnimation(flower.Working),
		fx = fx, folder = folder, now = 0, waves = {}, free = { {}, {}, {} }, lane = 0, nextWave = 0,
		sparks = {}, glow = 0, sparkStart = 0, working = false,
	}
	s.idle.Looped, s.work.Looped = true, true
	for _, d in SPARKS do
		local p = Vector3.new(d[1], d[2], d[3])
		table.insert(s.sparks, spark(folder, fx.Lotus_Sparkle1, p, d[4], d[5]))
		local flat = CFrame.Angles(0, 0.45, 0) * Vector3.new(p.X, 0, p.Z - POOL.Z) * 0.8 -- cópia mais perto do caule
		table.insert(s.sparks, spark(folder, fx.Lotus_Sparkle1, Vector3.new(flat.X, p.Y, flat.Z + POOL.Z), d[4], d[5] + 0.23))
	end
	folder.Parent = model
	islands[model] = s
	s.idle:Play(0)
	setWorking(s, model:GetAttribute("Working") == true)
	s.conn = model:GetAttributeChangedSignal("Working"):Connect(function()
		setWorking(s, model:GetAttribute("Working") == true)
	end)
	return s
end

function M.Remove(model)
	local s = islands[model]
	if not s then return end
	islands[model] = nil
	s.conn:Disconnect()
	s.folder:Destroy()
	s.idle:Stop(0)
	s.work:Stop(0)
end

local function stepWaves(s, home, parts, cframes)
	local mode = if s.working then WAVES.working else WAVES.idle
	s.nextWave = math.min(s.nextWave, s.now + mode.every) -- entrou no Working: não espera o ritmo calmo acabar
	if s.now >= s.nextWave then
		s.nextWave = s.now + mode.every
		local kind = s.lane % 3 + 1
		local part = table.remove(s.free[kind])
		if not part then
			part = s.fx[RIPPLES[kind].name]:Clone()
			part.Parent = s.folder
		end
		table.insert(s.waves, { part = part, kind = kind, born = s.now, mode = mode, turn = CFrame.Angles(0, s.lane * 2.4, 0) })
		s.lane += 1
	end
	for i = #s.waves, 1, -1 do
		local w = s.waves[i]
		local def = RIPPLES[w.kind]
		local u = (s.now - w.born) / w.mode.life
		if u >= 1 then
			w.part.Transparency = 1
			table.insert(s.free[w.kind], w.part)
			table.remove(s.waves, i)
			continue
		end
		local k = (2.4 + (def.reach - 2.4) * (1 - (1 - u) ^ 1.4)) / def.radius
		local size = s.fx[def.name].Size
		w.part.Size = Vector3.new(size.X * k, size.Y, size.Z * k)
		w.part.Transparency = 1 - w.mode.alpha * smooth(0, 0.12, u) * (1 - smooth(0.5, 1, u))
		table.insert(parts, w.part)
		table.insert(cframes, home * CFrame.new(POOL) * w.turn * CFrame.new(def.shift * k))
	end
end

local function stepSparks(s, dt, home, parts, cframes)
	s.glow = math.clamp(s.glow + (if s.working then dt else -dt) / 0.6, 0, 1)
	for _, p in s.sparks do
		local age = s.now - s.sparkStart - p.delay
		local u = if age < 0 then 1 else (age % SPARK_CYCLE) / SPARK_LIFE
		local k = if u >= 1 then 0 else s.glow * (1.15 * smooth(0, 0.08, u) - 0.15 * smooth(0.08, 0.16, u) - smooth(0.62, 1, u))
		if k < 0.02 then
			p.part.Transparency = 1
			continue
		end
		p.part.Transparency = 0
		p.part.Size = p.full * k
		local a = u * 2 * math.pi
		table.insert(parts, p.part)
		table.insert(cframes, home * CFrame.new(p.pos + Vector3.new(math.cos(a) * 0.25, SPARK_RISE * u, math.sin(a) * 0.25))
			* CFrame.Angles(0, math.rad(100) * u, 0))
	end
end

function M.Step(dt)
	local parts, cframes = {}, {}
	local eye = workspace.CurrentCamera.CFrame.Position
	for model, s in islands do
		local home = model:GetPivot()
		if (home.Position - eye).Magnitude > FAR then continue end
		s.now += dt
		stepWaves(s, home, parts, cframes)
		stepSparks(s, dt, home, parts, cframes)
		local at = s.bone.TransformedWorldCFrame
		for _, egg in s.egg:GetChildren() do
			if egg:IsA("PVInstance") then egg:PivotTo(at) end
		end
	end
	workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

function M.Start()
	local function add(model)
		if model:IsDescendantOf(workspace) then M.Add(model) end -- o molde no ServerStorage/ReplicatedStorage não conta
	end
	CollectionService:GetInstanceAddedSignal("LotusIsland"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("LotusIsland"):Connect(M.Remove)
	for _, model in CollectionService:GetTagged("LotusIsland") do task.spawn(add, model) end
	RunService.PreRender:Connect(M.Step)
end

return M
