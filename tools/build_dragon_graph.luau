-- Monta o Animation Graph do dragão (state machine + blend spaces). Roda no Studio (Edit) via MCP/command bar.
-- Alvo: ServerStorage.RBX_ANIMSAVES.Dragon_idle_Grounded.DragonGraph (criado 1x no Graph Editor). Depois: publicar no Graph Editor.
-- Velocidades medidas no Blender (pé parado no chão): Walk 4.66 studs/s, Run 14.4 studs/s.
local HttpService = game:GetService("HttpService")
local A = require(game.ReplicatedStorage.Shared.Data.DragonAnimations)
local T = Enum.AnimationNodeType
local WALK, RUN = 4.66, 14.4

local home = game.ServerStorage.RBX_ANIMSAVES.Dragon_idle_Grounded
-- reaproveita o grafo criado no Graph Editor (atributos RBX_ só o Studio escreve); limpa e remonta
local g = home:WaitForChild("DragonGraph")
for _, c in g:GetChildren() do if not (c:IsA("AnimationRigData") or c.Name:find("^Parameter_")) then c:Destroy() end end
for k in g:GetAttributes() do if k:sub(1, 4) ~= "RBX_" then g:SetAttribute(k, nil) end end

local ny = 0
local function cfg(inst, x, y)
	local c = Instance.new("Configuration")
	c:SetAttribute("AnimGraph_Position", Vector2.new(x, y))
	c:SetAttribute("AnimGraph_Size", Vector2.new(200, 100))
	c:SetAttribute("AnimGraph_ZIndex", 1)
	c.Parent = inst
end
local function node(name, t, x, y)
	local n = Instance.new("AnimationNodeDefinition")
	n.Name = name
	n.NodeId = HttpService:GenerateGUID(false)
	n.NodeType = t
	if not y then ny += 120; y = ny end
	cfg(n, x or -900, y)
	n.Parent = g
	return n
end
local function link(dst, pin, src, attrs)
	local o = Instance.new("ObjectValue")
	o.Name = pin
	o.Value = src
	o:SetAttribute("InputId", HttpService:GenerateGUID(false))
	for k, v in attrs or {} do o:SetAttribute(k, v) end
	o.Parent = dst
	if not table.find(dst:GetOrderedInputPinNames(), pin) then dst:AddInputPin(pin) end
	return o
end
local function expr(dst, prop, text) -- liga uma propriedade do nó a uma expressão dos parâmetros
	local v = Instance.new("AnimationValueNodeDefinition")
	v.Name = dst.Name .. "_" .. prop
	v.NodeId = HttpService:GenerateGUID(false)
	v.NodeType = Enum.AnimationValueNodeType.Expression
	v:SetAttribute("Expression", text)
	ny += 120; cfg(v, -1200, ny)
	local out = Instance.new("AnimationValueOutputDefinition")
	out.Name = "Instance"
	out.Parent = v
	v.Parent = g
	local o = Instance.new("ObjectValue"); o.Name = prop; o.Value = out; o.Parent = dst
end
local function clip(name, once)
	local n = node("Clip_" .. name, T.ClipNode)
	n:SetAttribute("AnimationId", assert(A[name].id ~= "" and A[name].id, name))
	n:SetAttribute("PlayMode", once and Enum.AnimationNodePlayMode.OnceAndHold or Enum.AnimationNodePlayMode.Loop)
	return n
end
local function blend1d(name, param, inputs) -- inputs = { {pos, node}, ... }
	local b = node(name, T.Blend1DNode, -600)
	for i, p in inputs do link(b, "In" .. i, p[2], { Position = p[1] }) end
	expr(b, "Position", param)
	return b
end
-- parâmetro: o RBX_IsParameterDefinition só o Studio escreve, então clona um Parameter_* do mesmo tipo
-- criado à mão no Graph Editor (precisa existir 1 Number e 1 Boolean)
local function param(name, kind, default)
	g:SetAttribute(name, default)
	if g:FindFirstChild("Parameter_" .. name) then return end
	local tpl
	for _, c in g:GetChildren() do
		if c.Name:find("^Parameter_") and c:GetAttribute("AnimGraph_ParameterType") == kind then tpl = c end
	end
	local f = assert(tpl, "crie 1 parâmetro " .. kind .. " no Graph Editor"):Clone()
	f.Name = "Parameter_" .. name
	f:SetAttribute("AnimGraph_BindingName", name)
	f.Parent = g
end

-- Parâmetros (o DragonAnimController preenche com SetParameter)
param("Speed", "Number", 0)      -- studs/s no plano (já dividido pela escala do modelo)
param("SpeedWas", "Number", 0)   -- Speed de ~0,3 s atrás (escolhe Walk_End x Run_End / FlyForward_End)
param("Turn", "Number", 0)       -- -1 esquerda .. 1 direita
param("Airborne", "Boolean", false)
param("Gliding", "Boolean", false)
param("Braking", "Boolean", false) -- rota desacelerando pro fim (Shared.Route): toca o End
param("Attack", "Boolean", false) -- pulso de 1 frame
param("Charging", "Boolean", false)
param("Hit", "Boolean", false)    -- pulso de 1 frame
param("Dead", "Boolean", false)
param("Ritual", "Boolean", false)

-- Blend spaces
local walkB = blend1d("WalkTurn", "Turn", { { -1, clip("Walk_TurnL") }, { 0, clip("Walk") }, { 1, clip("Walk_TurnR") } })
local runB = blend1d("RunTurn", "Turn", { { -1, clip("Run_TurnL") }, { 0, clip("Run") }, { 1, clip("Run_TurnR") } })
local groundMove = blend1d("GroundMove", "Speed", { { 0, clip("idle_Grounded") }, { WALK, walkB }, { RUN, runB } })

-- State machine
local sm = node("Dragon", T.StateMachineNode, -300, 0)
local states = {}
local sx = 0
local function state(name, src)
	local o = link(sm, name, src)
	sx += 1
	cfg(o, (sx % 6) * 260, (sx // 6) * 140)
	states[name] = o
	return o
end
local function go(from, to, cond, dur, prio)
	local t = Instance.new("StateMachineTransitionDefinition")
	t.Name = (from or "Any") .. "_to_" .. to
	if from then t.From = states[from] end
	t.To = states[to]
	t.Priority = prio or 1
	if cond == "done" then
		t:SetAttribute("WaitFor", Enum.AnimationNodeWaitFor.Finished)
		t:SetAttribute("When", Enum.AnimationNodeTransitionWhen.BeforeFinished)
		t:SetAttribute("Expression", "")
	else
		t:SetAttribute("WaitFor", Enum.AnimationNodeWaitFor.Trigger)
		t:SetAttribute("When", Enum.AnimationNodeTransitionWhen.Finished)
		t:SetAttribute("Expression", cond)
	end
	t:SetAttribute("Duration", dur or 0.25)
	t:SetAttribute("Curve", Enum.PoseEasingStyle.CubicV2)
	t.Parent = sm
end

state("Idle", clip("idle_Grounded"))
state("WalkStart", clip("Walk_Start", true))
state("RunStart", clip("Run_Start", true))
state("Move", groundMove)
state("WalkEnd", clip("Walk_End", true))
state("RunEnd", clip("Run_End", true))
state("TakeOff", clip("Take_Off", true))
state("FlyIdle", clip("idle_Flying"))
state("FlyMove", clip("FlyForward"))
state("FlyStart", clip("FlyForward_Start", true))
state("FlyEnd", clip("FlyForward_End", true))
state("Glide", clip("Glide"))
state("Landing", clip("Landing", true))
state("GAttack", clip("Grounded_Attack", true))
state("GChargeStart", clip("Grounded_ChargedAttack_Start", true))
state("GChargeLoop", clip("Grounded_ChargedAttack_Middle"))
state("GChargeEnd", clip("Grounded_ChargedAttack_End", true))
state("FAttack", clip("Flying_Attack", true))
state("FChargeStart", clip("Flying_ChargedAttack_Start", true))
state("FChargeLoop", clip("Flying_ChargedAttack_Middle"))
state("FChargeEnd", clip("Flying_ChargedAttack_End", true))
state("Die", clip("Die", true))
state("FlyingDie", clip("Flying_Die", true))
state("FallDie", clip("Fall_Die"))
state("RitualStart", clip("Ritual_Start", true))
state("RitualLoop", clip("Ritual_Loop"))
state("RitualEnd", clip("Ritual_End", true))
sm:SetAttribute("EntryState", states.Idle)

-- A rota acelera e freia de verdade (Shared.Route): Start enquanto acelera, loop, End enquanto freia.
local moving = "Speed > 0.5 and not Braking"
local runFast = "Speed > " .. (WALK + RUN) / 2
go("Idle", "RunStart", runFast .. " and not Braking", 0.2, 2)
go("Idle", "WalkStart", moving, 0.2)
go("WalkStart", "Move", "done")
go("RunStart", "Move", "done")
go("WalkStart", "WalkEnd", "Braking", 0.2, 2) -- caminho curto: freia antes de terminar o start
go("Move", "RunEnd", "Braking and SpeedWas > " .. (WALK + RUN) / 2, 0.2, 2)
go("Move", "WalkEnd", "Braking", 0.2)
go("WalkEnd", "Idle", "done")
go("RunEnd", "Idle", "done")
go("WalkEnd", "WalkStart", moving, 0.2, 2) -- ordem nova durante a frenagem
go("RunEnd", "Move", moving, 0.2, 2)
for _, s in { "Idle", "WalkStart", "RunStart", "Move", "WalkEnd", "RunEnd" } do
	go(s, "TakeOff", "Airborne", 0.2, 5)
	go(s, "GAttack", "Attack and not Airborne", 0.15, 4)
	go(s, "GChargeStart", "Charging and not Airborne", 0.15, 4)
	go(s, "RitualStart", "Ritual", 0.4, 3)
end
go("TakeOff", "FlyIdle", "done")
-- voo: parado (idle_Flying) → Start → FlyForward em loop → End → parado. Glide = Gliding (descendo).
-- (antes FlyIdle era blend idle↔FlyForward e o Start voltava pra ele → entrava no Start de novo, sem fim)
-- voo A→B: FlyStart (acelera) → FlyForward em loop → Glide (só descendo, já rápido) → loop → FlyEnd (freia).
-- Quem decide o Glide e o Braking é o client (TroopRenderer), pela rota.
go("FlyIdle", "FlyStart", moving, 0.2)
go("FlyStart", "FlyMove", "done")
go("FlyStart", "FlyEnd", "Braking", 0.3, 2) -- voo curto
go("FlyMove", "Glide", "Gliding", 0.5, 2)
go("FlyMove", "FlyEnd", "Braking", 0.3)
go("Glide", "FlyMove", "not Gliding", 0.5)
go("FlyEnd", "FlyIdle", "done")
go("FlyEnd", "FlyStart", moving, 0.3, 2)
for _, s in { "FlyIdle", "FlyStart", "FlyMove", "Glide", "FlyEnd" } do
	go(s, "Landing", "not Airborne", 0.2, 5)
	go(s, "FAttack", "Attack and Airborne", 0.15, 4)
	go(s, "FChargeStart", "Charging and Airborne", 0.15, 4)
end
go("Landing", "Idle", "done")
-- ataques
go("GAttack", "Idle", "done")
go("GChargeStart", "GChargeLoop", "done")
go("GChargeLoop", "GChargeEnd", "not Charging", 0.1)
go("GChargeEnd", "Idle", "done")
go("FAttack", "FlyIdle", "done")
go("FChargeStart", "FChargeLoop", "done")
go("FChargeLoop", "FChargeEnd", "not Charging", 0.1)
go("FChargeEnd", "FlyIdle", "done")
-- ritual
go("RitualStart", "RitualLoop", "done")
go("RitualLoop", "RitualEnd", "not Ritual", 0.3)
go("RitualEnd", "Idle", "done")
-- morte (de qualquer estado vivo)
for name in states do
	if not ({ Die = 1, FlyingDie = 1, FallDie = 1 })[name] then
		go(name, "Die", "Dead and not Airborne", 0.2, 10)
		go(name, "FlyingDie", "Dead and Airborne", 0.2, 10)
	end
end
go("FlyingDie", "FallDie", "done")
go("FallDie", "Die", "not Airborne", 0.15)

-- Hit por cima de tudo (OneShot), chão ou ar pelo Airborne
local hit = blend1d("HitPick", "Airborne and 1 or 0", { { 0, clip("Grounded_Take_Hit", true) }, { 1, clip("Flying_Take_Hit", true) } })
local shot = node("HitShot", T.OneShotNode, -100, 0)
link(shot, "Base", sm)
link(shot, "OneShot", hit)
expr(shot, "Trigger", "Hit and not Dead")

local out = node("GraphOutput", T.GraphOutput, 200, 0)
link(out, "Pose", shot)

return "ok: " .. #g:GetChildren() .. " filhos"
