-- Desenha tropas e bichos a partir do que o servidor manda (BattleService). Sem Humanoid, sem física:
-- peças ancoradas só neste client. Tropa anda SOZINHA pelo caminho que o servidor mandou ("move": pontos +
-- velocidade + hora do servidor, conta em Shared.Route) → movimento liso, sem esperar pacote de posição.
-- Tropa = esfera da cor do elemento. Bicho = cubo (cor/tamanho por tipo). Placeholder até ter modelos.
-- Bicho da sacada (plotMob) = slime (ReplicatedStorage.SlimeModel, cofre "Modelo - Slime da sacada"): cor do
-- elemento no Jelly/Tint (nunca no Glow), Idle parado, Attack no "attack" (o dano sai no servidor no marker Hit),
-- Hit quando perde vida (sem cortar o Attack), Die no "despawn" com died = true (segura a última pose: poça).
-- Tropa de fogo = o dragão de verdade (ReplicatedStorage.DragonModel) animado pelo Animation Graph:
-- Speed/SpeedWas/Turn/Airborne/Hit/Attack/Charging/Dead viram parâmetros do grafo. Chão/ar vem da state tree do
-- servidor ("state"); pé no chão por raycast. Morreu: toca a morte (no ar cai até o chão) e some após CORPSE_TIME.
-- Toda entidade tem barra de vida em cima (ReplicatedStorage.UI.HealthBar); tropa também tem a barra
-- do ataque carregado (amarela).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Elements = require(ReplicatedStorage:WaitForChild("Shared").Data.Elements)

local DRAGON_SCALE = 0.024 -- tamanho aprovado (~27 studs, dá pra montar); ver cofre "Dragão - rig e animações"
local MAX_TURN = math.rad(120) -- giro/s que vale Turn = ±1
local CORPSE_TIME = 5 -- morto no chão: some depois disso (os últimos SINK_TIME afundando e ficando transparente)
local SINK_TIME = 2
local FLY_DIE = 0.8 -- dura o Flying_Die (24 frames); depois começa a cair (Fall_Die)
local CLOUD_Y = -450 -- abaixo da nuvem (Workspace.CloudFloor em -400): some na hora
local MAX_BLEND = 14.4 -- igual ao RUN do tools/build_dragon_graph.luau
local GRAVITY = 80
local SLIME_SCALE = 1.1 -- ~5,5 studs: um pouco maior que o player (o servidor usa o mesmo no SLIME_WALK)
local SLIME_WALK = 2.64 -- studs/s do Walk no tamanho 1 (pé parado no chão)
local SLIME_GREEN = Color3.fromRGB(119, 195, 99) -- neutro (sacada) = verde original do slime
local SLIME = { -- id, loop
	Idle = { "rbxassetid://134706305060685", true },
	Walk = { "rbxassetid://127651875159575", true },
	Attack = { "rbxassetid://140624260539183", false },
	Hit = { "rbxassetid://122298035830045", false },
	Die = { "rbxassetid://79772149451214", false },
}
local SLIME_GONE = 1.5 -- poça fica isso depois do Die antes de sumir
local MOBS = { -- visual → cor, tamanho
	plotMob = { Color3.fromRGB(200, 60, 60), 3 },
	looseMob = { Color3.fromRGB(230, 140, 50), 3.5 },
	strongMob = { Color3.fromRGB(150, 40, 40), 5 },
	miniBoss = { Color3.fromRGB(130, 60, 190), 8 },
	worldBoss = { Color3.fromRGB(90, 0, 20), 18 },
	treasure = { Color3.fromRGB(255, 205, 40), 3.5 },
}

local M = {}
local folder: Folder
local entities = {} -- [id] = { part, bar, route? } (+ model, track, yaw, speed, was, air no dragão)
local DragonAnim
local dying = {} -- [entity] = true: dragão morto terminando a animação
local rayParams = RaycastParams.new()
local ground
local Route = require(ReplicatedStorage:WaitForChild("Shared").Route)
local XZ = Vector3.new(1, 0, 1)

local function setBar(bar: Frame, fraction: number)
	bar.Fill.Size = UDim2.fromScale(fraction, 1)
end

local function spawn(id: number, kind: string, visual: string, position: Vector3, hp: number?, route, air: boolean?)
	if entities[id] then return end
	local dragon = kind == "troop" and visual:match("^fire") and ReplicatedStorage:FindFirstChild("DragonModel")
	if dragon then
		local model = dragon:Clone()
		model:ScaleTo(DRAGON_SCALE)
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false end
		end
		model:PivotTo(CFrame.new(position))
		model.Parent = folder
		local bar = ReplicatedStorage.UI.HealthBar:Clone()
		bar.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y + 1, 0)
		setBar(bar.Health, hp or 1)
		setBar(bar.Charge, 0)
		bar.Adornee = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
		bar.Parent = model
		entities[id] = { part = model, model = model, bar = bar, pos = position,
			yaw = 0, speed = 0, was = 0, hp = hp or 1, ground = position.Y, air = air or false,
			route = route or Route.new({ position }, 0, 0), track = DragonAnim.Graph(model) }
		return
	end
	local slime = kind == "mob" and visual:match("^plotMob") and ReplicatedStorage:FindFirstChild("SlimeModel")
	if slime then
		local model = slime:Clone()
		model:ScaleTo(SLIME_SCALE)
		local element = string.split(string.split(visual, ":")[2] or "", ",")[1]
		local color = if Elements.colors[element] and element ~= "neutral" then Elements.color(element) else SLIME_GREEN
		model.Jelly.Color, model.Tint.Color = color, color
		model.Parent = folder
		local e = { part = model, model = model, hp = hp or 1, anims = {}, yaw = 0,
			route = route or Route.new({ position }, 0, 0) }
		local pos = Vector3.new(position.X, ground(e, position), position.Z) -- servidor manda 2 acima do chão
		model:PivotTo(CFrame.new(pos))
		local animator = model:FindFirstChildWhichIsA("Animator", true)
		for name, a in SLIME do
			local anim = Instance.new("Animation")
			anim.AnimationId = a[1]
			local track = animator:LoadAnimation(anim)
			track.Looped = a[2]
			e.anims[name] = track
		end
		e.anims.Idle:Play(0)
		local bar = ReplicatedStorage.UI.HealthBar:Clone()
		local top = model.Jelly.Position.Y + model.Jelly.Size.Y / 2 - pos.Y -- RootPart invisível é maior que o corpo
		bar.StudsOffsetWorldSpace = Vector3.new(0, top + 1, 0)
		bar.Charge.Visible = false
		setBar(bar.Health, hp or 1)
		bar.Adornee = model.RootPart
		bar.Parent = model
		e.bar, e.pos = bar, pos
		entities[id] = e
		return
	end
	local part = Instance.new("Part")
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	if kind == "troop" then
		part.Shape = Enum.PartType.Ball
		part.Size = Vector3.one * 3
		local base, effect = table.unpack(string.split(visual, "|")) -- "fire*|fire" = shiny + skin de fogo
		local element, shiny = base:gsub("%*$", "") -- "fire*" = shiny
		part.Color = Elements.color(element)
		if shiny > 0 then
			part.Material = Enum.Material.Neon
			Instance.new("Sparkles", part).SparkleColor = part.Color
		end
		if effect == "fire" then -- skin exclusiva da Season 1 (Ember Aura)
			local fire = Instance.new("Fire")
			fire.Size, fire.Heat = 4, 6
			fire.Parent = part
		end
	else
		local look_, elements = table.unpack(string.split(visual, ":")) -- "looseMob:fire,steel"
		local look = MOBS[look_] or MOBS.looseMob
		local first = elements and string.split(elements, ",")[1]
		-- cor do elemento (sem elemento ou tesouro = cor do tipo de bicho)
		part.Color = if first and Elements.colors[first] and look_ ~= "treasure" then Elements.color(first) else look[1]
		part.Size = Vector3.one * look[2]
	end
	part.CFrame = CFrame.new(position)
	local bar = ReplicatedStorage.UI.HealthBar:Clone()
	bar.StudsOffsetWorldSpace = Vector3.new(0, part.Size.Y / 2 + 1.5, 0)
	bar.Charge.Visible = kind == "troop"
	setBar(bar.Health, hp or 1)
	setBar(bar.Charge, 0)
	bar.Adornee = part
	bar.Parent = part
	part.Parent = folder
	entities[id] = { part = part, bar = bar,
		route = if kind == "troop" then route or Route.new({ position }, 0, 0) else nil }
end

local function hurt(e, hp) -- barra de vida; no dragão, perdeu vida = pulso do Hit no grafo
	setBar(e.bar.Health, hp)
	if e.track and hp < e.hp then
		e.track:SetParameter("Hit", true)
		task.delay(0.1, function() e.track:SetParameter("Hit", false) end)
	elseif e.anims and hp < e.hp and not (e.anims.Attack.IsPlaying and e.anims.Attack.TimePosition < 0.8) then
		e.anims.Walk:Stop(0.1) -- apanhou: corta o passeio na hora (o servidor também para a rota)
		e.anims.Attack:Stop(0.1) -- Hit só corta o golpe depois do impacto (marker Hit 0,733 s)
		e.anims.Hit:Play(0.1)
	end
	e.hp = hp
end

function ground(e, pos: Vector3): (number, boolean) -- altura do chão embaixo da tropa (raycast, sem física)
	local ignore = { folder }
	for _, p in game:GetService("Players"):GetPlayers() do if p.Character then table.insert(ignore, p.Character) end end
	rayParams.FilterDescendantsInstances = ignore
	local hit = workspace:Raycast(pos + Vector3.yAxis * 6, Vector3.yAxis * -80, rayParams)
	e.ground = if hit then hit.Position.Y else pos.Y
	return e.ground, hit ~= nil
end

local function despawn(id: number, died: boolean?)
	local e = entities[id]
	if not e then return end
	entities[id] = nil
	if e.anims and died then -- slime: Die até a poça, segura a última pose (senão volta em pé) e some
		e.bar:Destroy()
		for _, t in e.anims do t:Stop(0.1) end
		local die = e.anims.Die
		die:Play(0.1)
		task.delay(die.Length - 0.05, function() die:AdjustSpeed(0) end)
		task.delay(die.Length + SLIME_GONE, function() e.part:Destroy() end)
		return
	end
	if not e.track then e.part:Destroy() return end
	dying[e] = true -- dragão: morre de verdade e só some depois (loop do RenderStepped)
	e.bar:Destroy()
	e.vy, e.deadAt, e.height = 0, os.clock(), e.model:GetExtentsSize().Y
	e.track:SetParameter("Dead", true)
	e.track:SetParameter("Speed", 0)
	e.fade = {}
	for _, p in e.model:GetDescendants() do if p:IsA("BasePart") then e.fade[p] = p.Transparency end end
end

function M.Init(all)
	DragonAnim = all.DragonAnimController
end

function M.Start()
	folder = Instance.new("Folder")
	folder.Name = "Battle"
	folder.Parent = workspace
	ReplicatedStorage:WaitForChild("UI"):WaitForChild("HealthBar")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")

	remotes:WaitForChild("Battle").OnClientEvent:Connect(function(action, id, kind, visual, position, hp)
		if action == "move" and entities[id] then -- caminho novo: kind = pontos, visual = velocidade, position = hora
			entities[id].route = Route.new(kind, visual, position, hp) -- hp = velocidade inicial
		elseif action == "spawn" then
			spawn(id, kind, visual, position, hp)
		elseif action == "state" and entities[id] then -- kind = voando? (state tree do servidor)
			entities[id].air = kind
		elseif action == "attack" and entities[id] and entities[id].anims then -- slime: vira pro alvo e golpeia
			local e = entities[id]
			local f = (visual - e.pos) * XZ
			if f.Magnitude > 0.1 then e.yaw = math.atan2(-f.X, -f.Z) end
			e.anims.Walk:Stop(0.1)
			e.anims.Hit:Stop(0.1)
			e.anims.Attack:Play(0.1)
		elseif action == "attack" and entities[id] and entities[id].track then -- kind = golpe carregado?
			local track = entities[id].track
			entities[id].face = visual -- vira pro alvo enquanto ataca
			local param = if kind then "Charging" else "Attack"
			track:SetParameter(param, true)
			task.delay(if kind then 0.8 else 0.1, function() track:SetParameter(param, false) end)
		elseif action == "despawn" then
			despawn(id, kind) -- kind = morreu (toca a morte)
		end
	end)
	remotes:WaitForChild("BattleSnap").OnClientEvent:Connect(function(buf: buffer)
		for o = 0, buffer.len(buf) - 1, 6 do -- id u32, vida u8, carga u8 (posição: cada lado calcula pelo caminho)
			local e = entities[buffer.readu32(buf, o)]
			if e then
				hurt(e, buffer.readu8(buf, o + 4) / 255)
				setBar(e.bar.Charge, buffer.readu8(buf, o + 5) / 255)
			end
		end
	end)
	remotes:WaitForChild("BattleHp").OnClientEvent:Connect(function(buf: buffer)
		for o = 0, buffer.len(buf) - 1, 5 do -- id u32, vida u8
			local e = entities[buffer.readu32(buf, o)]
			if e then hurt(e, buffer.readu8(buf, o + 4) / 255) end
		end
	end)
	for _, info in remotes:WaitForChild("BattleSync"):InvokeServer() do
		spawn(info[1], info[2], info[3], info[4], info[5], info[6] and Route.new(info[6], info[7], info[8], info[10]), info[9])
	end

	local parts, cframes = {}, {}
	RunService.RenderStepped:Connect(function(dt)
		table.clear(parts)
		table.clear(cframes)
		local now = workspace:GetServerTimeNow()
		for _, e in entities do
			if e.anims then -- slime: passeia pela rota do servidor; Walk andando, Idle parado
				local pos, done, dir, speed = Route.at(e.route, now)
				local walking = not done and speed > 0.05
				if walking then
					e.pos = Vector3.new(pos.X, ground(e, pos), pos.Z)
					if (dir * XZ).Magnitude > 0.1 then
						local turn = (math.atan2(-dir.X, -dir.Z) - e.yaw + math.pi) % (2 * math.pi) - math.pi
						e.yaw += turn * math.min(1, 6 * dt)
					end
					if not e.anims.Walk.IsPlaying then e.anims.Idle:Stop(0.2); e.anims.Walk:Play(0.2) end
					e.anims.Walk:AdjustSpeed(speed / (SLIME_WALK * SLIME_SCALE)) -- acelera/freia com a rota
				elseif e.anims.Walk.IsPlaying then
					e.anims.Walk:Stop(0.2)
				end
				if not e.anims.Walk.IsPlaying and not e.anims.Idle.IsPlaying then e.anims.Idle:Play(0.2) end
				if walking or e.yaw ~= e.shownYaw then -- parado e sem girar: não mexe
					e.shownYaw = e.yaw
					e.model:PivotTo(CFrame.new(e.pos) * CFrame.Angles(0, e.yaw, 0))
				end
			elseif e.model then
				local pos, done, dir, speed, cruise = Route.at(e.route, now)
				if not e.air then pos = Vector3.new(pos.X, ground(e, pos), pos.Z) end -- pé no chão
				local yaw = e.yaw
				if not done and (dir * XZ).Magnitude > 0.1 then
					yaw = math.atan2(-dir.X, -dir.Z) -- frente = -Z
					e.face = nil
				elseif e.face then
					local f = (e.face - pos) * XZ
					if f.Magnitude > 0.1 then yaw = math.atan2(-f.X, -f.Z) end
				end
				local turn = (yaw - e.yaw + math.pi) % (2 * math.pi) - math.pi
				local a = math.min(1, 4 * dt)
				e.yaw += turn * a -- vira suave
				e.turnRate = (e.turnRate or 0) + (turn * a / dt - (e.turnRate or 0)) * a
				e.pos = pos
				e.speed = speed -- a rota já acelera e freia
				e.was += (e.speed - e.was) * math.min(1, 3 * dt) -- ~0,3 s atrás: escolhe Walk_End x Run_End
				e.model:PivotTo(CFrame.new(pos) * CFrame.Angles(0, e.yaw, 0))
				if e.track then
					local s = 0.024 / DRAGON_SCALE -- grafo mede em studs do dragão tamanho Blender
					-- teto = último ponto dos blends (Run/FlyForward 14,4): acima disso o Blend1D EXTRAPOLA a pose
					-- (voando a 40 o dragão embicava: cabeça 53° → 26°)
					e.track:SetParameter("Speed", math.min(e.speed * s, MAX_BLEND))
					e.track:SetParameter("SpeedWas", math.min(e.was * s, MAX_BLEND))
					e.track:SetParameter("Turn", math.clamp(e.turnRate / MAX_TURN, -1, 1))
					e.track:SetParameter("Airborne", e.air)
					-- freando: a rota está desacelerando pro fim → Walk_End / FlyForward_End
					e.track:SetParameter("Braking", not done and cruise <= 0)
					-- plana só descendo, já na velocidade cheia e com folga antes de frear (volta pro loop e freia)
					e.track:SetParameter("Gliding", e.air and not done and dir.Y < -0.1
						and speed >= e.route.speed * 0.98 and cruise > 0.5)
				end
			elseif e.route then
				table.insert(parts, e.part)
				table.insert(cframes, CFrame.new((Route.at(e.route, now)) + Vector3.yAxis * 1.5)) -- bolinha em cima do chão
			end
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
		-- morto: no ar → Flying_Die, depois cai (Fall_Die) do lugar onde estava; bateu no chão fica na pose de queda;
		-- passou da nuvem some na hora. No chão: CORPSE_TIME e some afundando + transparente.
		for e in dying do
			local t = os.clock()
			if e.air then
				if t - e.deadAt > FLY_DIE then
					e.vy -= GRAVITY * dt
					local y, hit = ground(e, e.pos)
					local nextY = e.pos.Y + e.vy * dt
					if hit and nextY <= y then
						nextY, e.air, e.landedAt = y, false, t -- Airborne fica true no grafo: segura o Fall_Die
					end
					e.pos = Vector3.new(e.pos.X, nextY, e.pos.Z)
					if e.pos.Y < CLOUD_Y then
						dying[e] = nil
						e.part:Destroy()
						continue
					end
				end
			else
				local since = t - (e.landedAt or e.deadAt)
				local k = (since - (CORPSE_TIME - SINK_TIME)) / SINK_TIME
				if k >= 1 then
					dying[e] = nil
					e.part:Destroy()
					continue
				elseif k > 0 then
					e.sink = k * e.height * 0.5
					for p, t0 in e.fade do p.Transparency = t0 + (1 - t0) * k end
				end
			end
			e.model:PivotTo(CFrame.new(e.pos - Vector3.yAxis * (e.sink or 0)) * CFrame.Angles(0, e.yaw, 0))
		end
	end)
end

return M
