-- Combate. Tropas e bichos são SÓ DADOS no servidor (sem peças, sem Humanoid, sem física):
-- um loop a 10 Hz move em linha reta, aplica dano/cooldown. Quem desenha é o client (TroopRenderer).
-- Alvos: a tropa ataca TUDO que tem vida (bichos e tropas de outros jogadores), menos o próprio dono
-- e a party (Player.PartyId), seguindo a regra do dono (Shared.Data.TroopModes):
--   foco = critério só na hora de ESCOLHER o alvo; região = onde a tropa pode ir.
--   ATAQUE = botão: por 1 min as tropas só vão no jogador escolhido (com foco/região do ataque).
-- Novato (20 min no servidor) não é alvo de tropa nem de ataque, até ele mesmo atacar alguém.
-- Bichos revidam na tropa mais perto.
-- Rede: Battle (confiável) = spawn/despawn; BattleSnap (não confiável) = tropas em bytes
-- (posição + vida + carga); BattleHp (não confiável) = vida dos bichos que levaram dano;
-- BattleSync = estado completo pra quem acabou de entrar.
-- Altar: até ALTAR_CAP tropas por plot; ninho pronto com altar cheio espera numa FILA (reserve).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Classes = script.Parent.Parent.Classes
local Troop = require(Classes.Troop)
local Elements = require(ReplicatedStorage.Shared.Data.Elements)
local Mob = require(Classes.Mob)
local Players = game:GetService("Players")
local Shared = ReplicatedStorage.Shared.Data
local TroopModes = require(Shared.TroopModes)
local Economy = require(Shared.Economy)
local Levels = require(Shared.Levels)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local TICK = 0.1
local TROOP_SPEED = 40 -- studs/s
local TROOP_RANGE = 7 -- distância de ataque
local TROOP_COOLDOWN = 1 -- s entre golpes
local MOB_RANGE = 10
local MOB_COOLDOWN = 1.5
local ALTAR_CAP = 5 -- tropas em campo por plot (+ upgrade de ouro altarCap + passes altarPlus)
local ALTAR_INTERVAL = 1.5 -- s entre uma tropa e a próxima saindo do altar (upgrade futuro diminui)
local PLOT_MOBS = 4 -- bichos na sacada
local PLOT_MOB_RESPAWN = 5 -- s
local FLY_HEIGHT = 4 -- tropa voa um pouco acima do alvo
local SNAP_BYTES = 18 -- id u32 + x,y,z f32 + vida u8 + carga u8
local SNAP_MAX = 48 -- tropas por pacote (limite do evento não confiável ~900 bytes)
local HP_BYTES = 5 -- id u32 + vida u8
local HP_MAX = 170

local M = {}
local troops = {} -- [id] = Troop
local mobs = {} -- [id] = Mob
local altars = {} -- [plot] = { used = n, queue = { thread } }
local plotMobs = {} -- [plot] = { [Mob] = true }
local hurtMobs = {} -- bichos que levaram dano neste tick (manda a vida no fim)
local configs = {} -- [player] = { focus, regions = { [region] = true } }
local attacks = {} -- [player] = { target, focus, regions, ends }
local joinedAt, attackedSomeone, lastAttack, lastAttackOn = {}, {}, {}, {} -- lastAttackOn[player][userId]
local EconomyService, PlotService, HatchService, PremiumService, QuestService, SeasonService
local Season = require(ReplicatedStorage.Shared.Data.Season)
local BossService = require(script.Parent.BossService) -- direto: as ilhas já criam bichos no Init

-- remotes criados ao carregar o módulo (outros services podem spawnar bichos já no Init)
local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage
local event = Instance.new("RemoteEvent")
event.Name = "Battle"
event.Parent = remotes
local snap = Instance.new("UnreliableRemoteEvent")
snap.Name = "BattleSnap"
snap.Parent = remotes
local hpEvent = Instance.new("UnreliableRemoteEvent")
hpEvent.Name = "BattleHp"
hpEvent.Parent = remotes
local troopRemote = Instance.new("RemoteFunction")
troopRemote.Name = "Troops"
troopRemote.Parent = remotes
local sync = Instance.new("RemoteFunction")
sync.Name = "BattleSync"
sync.Parent = remotes

-- ===== altar (fila dos ninhos) =====

local function altarOf(plot)
	altars[plot] = altars[plot] or { used = 0, queue = {}, nextRelease = 0 }
	return altars[plot]
end

-- reserva uma vaga no altar; se estiver cheio, ESPERA na fila (yield). false = desistiu (plot solto).
function M.reserve(plot): boolean
	local altar = altarOf(plot)
	local owner = plot.owner -- base 5 + upgrade de ouro (até +5) + passes (até +10)
	local cap = ALTAR_CAP + (if owner then EconomyService.UpgradeBonus(owner, "altarCap") + PremiumService.Bonus(owner, "altarCap") else 0)
	if altar.used >= cap then
		table.insert(altar.queue, coroutine.running())
		if not coroutine.yield() then return false end
	end
	altar.used += 1
	return true
end

-- devolve a vaga e acorda o primeiro da fila
function M.release(plot)
	local altar = altars[plot]
	if not altar then return end
	altar.used = math.max(altar.used - 1, 0)
	local nextThread = table.remove(altar.queue, 1)
	if nextThread then task.spawn(nextThread, true) end
end

-- tropa nasce no altar (com vaga já reservada) e vai pelo caminho até a saída da sacada
function M.spawnTroop(plot, speciesId: string, power: number?, shiny: boolean?)
	local owner = plot.owner
	local altar, path, base = plot.model:FindFirstChild("Altar"), plot.model:FindFirstChild("Path"), plot.model:FindFirstChild("Base")
	if not owner or not altar or not path then
		M.release(plot)
		return
	end
	-- o altar solta uma de cada vez (sem duas saindo juntas)
	local altarState = altarOf(plot)
	local now = os.clock()
	local releaseAt = math.max(now, altarState.nextRelease)
	altarState.nextRelease = releaseAt + ALTAR_INTERVAL
	if releaseAt > now then
		task.wait(releaseAt - now)
		if plot.owner ~= owner then return end -- plot foi solto enquanto esperava
	end
	local troop = Troop.new(speciesId, owner, power)
	local aura = Season.skins[SeasonService.Equipped(owner, "dragon") or ""]
	-- "*" = shiny (o client brilha); "|fire" = efeito da skin de dragão equipada
	troop.visual = troop.elements[1] .. (if shiny then "*" else "") .. (if aura then "|" .. aura.effect else "")
	troop.plot = plot
	troop.cooldown = 0
	troop.position = altar.Position + Vector3.yAxis * FLY_HEIGHT
	troop.region = "balcony" -- sai pela sacada
	troop.waypoint = path.Position + base.CFrame.LookVector * (path.Size.Z / 2 + 6) + Vector3.yAxis * FLY_HEIGHT
	troops[troop.id] = troop
	event:FireAllClients("spawn", troop.id, "troop", troop.visual, troop.position, 1)
end

local function removeTroop(troop)
	troops[troop.id] = nil
	event:FireAllClients("despawn", troop.id)
	M.release(troop.plot)
end

-- ===== bichos =====

-- opts = { plot?, reward? (multiplicador), onDeath?, elementSlot? (1/2: qual elemento do ciclo) }
function M.spawnMob(kind: string, tier: number?, position: Vector3, opts)
	local mob = Mob.new(kind, tier, opts and opts.plot, BossService.ElementsFor(kind, opts and opts.elementSlot))
	mob.position = position
	mob.cooldown = 0
	mob.reward = opts and opts.reward or 1
	mob.onDeath = opts and opts.onDeath
	-- "looseMob:fire" / "strongMob:fire,steel" (o client pinta pela cor do 1º elemento)
	mob.visual = (if mob.reward > 1 then "treasure" else kind) .. ":" .. table.concat(mob.elements, ",")
	mob.region = TroopModes.mobRegion[kind]
	mobs[mob.id] = mob
	event:FireAllClients("spawn", mob.id, "mob", mob.visual, position, 1)
	return mob
end

function M.removeMob(mob)
	if not mobs[mob.id] then return end
	mobs[mob.id] = nil
	event:FireAllClients("despawn", mob.id)
end

local function level(player: Player): number
	return (Levels.fromXp(player:GetAttribute("Xp") or 0))
end

-- mesmo dono ou mesma party = não se atacam
local function allies(a: Player?, b: Player?): boolean
	if not a or not b then return false end
	return a == b or (a.PartyId ~= "" and a.PartyId == b.PartyId)
end

-- alguém morreu: quem deu o ÚLTIMO golpe leva ouro/XP e carga do ataque (assistência não conta)
local function kill(victim, killer)
	if not (mobs[victim.id] or troops[victim.id]) then return end -- já morreu (ex.: Test matando de novo)
	if troops[victim.id] then
		removeTroop(victim)
	else
		M.removeMob(victim)
	end
	if not killer.owner then return end -- bicho matou tropa: sem recompensa
	killer:onKill()
	local owner, reward = killer.owner, victim.reward or 1
	local gold, xp = victim.gold * reward, victim.xp * reward
	-- bicho da sacada de outro jogador = roubo: o dono da sacada também leva uma parte
	local plotOwner = victim.plot and victim.plot.owner
	if plotOwner and plotOwner ~= owner and plotOwner.Parent then
		local gap = level(owner) - level(plotOwner) -- invasor bem mais alto → parte dele cai até 50%
		local share = Economy.invaderShareBase
			- (Economy.invaderShareBase - Economy.invaderShareMin) * math.clamp(gap / Economy.invaderLevelGap, 0, 1)
		EconomyService.Earn(plotOwner, "gold", gold * (1 - share))
		EconomyService.Earn(plotOwner, "xp", xp * Economy.ownerXpShare)
		gold, xp = gold * share, xp * Economy.invaderXpShare
	end
	if owner.Parent then
		EconomyService.Earn(owner, "gold", gold)
		EconomyService.Earn(owner, "xp", xp)
		if PlayerData.IsLoaded(owner) then PlayerData.Increment(owner, "stats.kills", 1) end
		QuestService.Track(owner, "kills", 1)
		if victim.kind then HatchService.RollDrop(owner, victim.kind) end -- quem matou leva o ovo
	end
	if victim.onDeath then victim.onDeath(victim) end
end

-- Test (só Studio): mata na hora, com o crédito pro killer ({ owner = player })
function M.kill(victim, killer)
	killer.onKill = killer.onKill or function() end
	kill(victim, killer)
end

-- bichos da sacada: nascem na área MobSpawn e renascem enquanto o plot tiver dono
local function spawnPlotMob(plot)
	local area = plot.model:FindFirstChild("MobSpawn")
	if not area or not plot.owner then return end
	local offset = Vector3.new((math.random() - 0.5) * area.Size.X, area.Size.Y / 2 + 2, (math.random() - 0.5) * area.Size.Z)
	local tier = 1 + EconomyService.UpgradeBonus(plot.owner, "plotMobTier") -- upgrade: sacada mais forte, mais ouro
	local mob = M.spawnMob("plotMob", tier, area.CFrame:PointToWorldSpace(offset), {
		plot = plot,
		onDeath = function(dead)
			plotMobs[plot][dead] = nil
			task.delay(PLOT_MOB_RESPAWN, function()
				if plotMobs[plot] then spawnPlotMob(plot) end
			end)
		end,
	})
	plotMobs[plot][mob] = true
end

-- ===== loop =====

-- novato protegido: pouco tempo no servidor e ainda não atacou ninguém
local function protected(player: Player): boolean
	return not attackedSomeone[player] and os.clock() - (joinedAt[player] or 0) < Economy.newbieProtection
end

-- regra em vigor pro dono: o ataque (se ativo) ou a configuração normal
local function rulesOf(owner: Player)
	local attack = attacks[owner]
	if attack and os.clock() < attack.ends and attack.target.Parent then return attack end
	attacks[owner] = nil
	return configs[owner] or { focus = "nearest", regions = { balcony = true } }
end

-- menor = melhor
local function score(focus: string, troop, candidate, dist: number): number
	if focus == "lowestHp" then return candidate.hp end
	if focus == "highestHp" then return -candidate.hp end
	if focus == "advantage" then
		return -Elements.multiplier(troop.elements[1], candidate.elements) * 1e6 + dist
	end
	return dist
end

-- escolhe o alvo segundo a regra do dono (só quando não tem alvo; em combate não troca)
local function chooseTarget(troop)
	local owner = troop.owner
	local rules = rulesOf(owner)
	local victim = rules.target -- nil fora de ataque
	local best, bestScore = nil, math.huge
	local function consider(candidate, region)
		if not region or not rules.regions[region] then return end
		local dist = (candidate.position - troop.position).Magnitude
		local sc = score(rules.focus, troop, candidate, dist)
		if sc < bestScore then best, bestScore = candidate, sc end
	end
	for _, mob in mobs do
		local mobOwner = mob.plot and mob.plot.owner
		if victim and mobOwner ~= victim then continue end -- em ataque: só a sacada da vítima
		if mobOwner and mobOwner ~= owner and (allies(owner, mobOwner) or protected(mobOwner)) then continue end
		consider(mob, mob.region)
	end
	local safe = protected(owner)
	for _, other in troops do
		if other == troop or other.waypoint or allies(owner, other.owner) then continue end
		if victim and other.owner ~= victim then continue end
		if safe or protected(other.owner) then continue end
		consider(other, other.region)
	end
	return best
end

local function alive(entity): boolean
	return troops[entity.id] == entity or mobs[entity.id] == entity
end

local function moveTowards(entity, goal: Vector3, dt: number): boolean
	local delta = goal - entity.position
	local step = TROOP_SPEED * dt
	if delta.Magnitude <= step then
		entity.position = goal
		return true
	end
	entity.position += delta.Unit * step
	return false
end

local function step(dt: number)
	for _, troop in troops do
		if troop.waypoint then -- saindo pelo caminho (aqui depois entram os "modos")
			if moveTowards(troop, troop.waypoint, dt) then troop.waypoint = nil end
			continue
		end
		troop:addCharge(Troop.CHARGE_PER_SEC * dt)
		local target = troop.target
		if not target or not alive(target) then
			target = chooseTarget(troop) -- só escolhe de novo quando o alvo morre
			troop.target = target
			if target and mobs[target.id] then troop.region = target.region end
		end
		if not target then continue end
		local goal = target.position + Vector3.yAxis * (if mobs[target.id] then FLY_HEIGHT else 0)
		if (goal - troop.position).Magnitude > TROOP_RANGE then
			moveTowards(troop, goal, dt)
		else
			troop.cooldown -= dt
			if troop.cooldown <= 0 then
				troop.cooldown = TROOP_COOLDOWN
				if troop:attack(target) then
					kill(target, troop)
				elseif mobs[target.id] then
					hurtMobs[target] = true
				end
			end
		end
	end

	-- bichos revidam na tropa mais perto
	for _, mob in mobs do
		mob.cooldown -= dt
		if mob.cooldown > 0 then continue end
		local best, bestDist = nil, MOB_RANGE
		for _, troop in troops do
			local d = (troop.position - mob.position).Magnitude
			if d < bestDist then best, bestDist = troop, d end
		end
		if best then
			mob.cooldown = MOB_COOLDOWN
			if best:takeDamage(mob.damage, mob.elements[1], mob) then kill(best, mob) end
		end
	end

	-- posições das tropas em bytes, em pacotes pequenos
	local list = {}
	for _, troop in troops do table.insert(list, troop) end
	for first = 1, #list, SNAP_MAX do
		local last = math.min(first + SNAP_MAX - 1, #list)
		local buf = buffer.create((last - first + 1) * SNAP_BYTES)
		for i = first, last do
			local t, o = list[i], (i - first) * SNAP_BYTES
			buffer.writeu32(buf, o, t.id)
			buffer.writef32(buf, o + 4, t.position.X)
			buffer.writef32(buf, o + 8, t.position.Y)
			buffer.writef32(buf, o + 12, t.position.Z)
			buffer.writeu8(buf, o + 16, math.round(t:hpFraction() * 255))
			buffer.writeu8(buf, o + 17, math.round(t.charge * 255))
		end
		snap:FireAllClients(buf)
	end

	-- vida dos bichos que levaram dano (só os que mudaram)
	local hurt = {}
	for mob in hurtMobs do
		if mobs[mob.id] then table.insert(hurt, mob) end
	end
	table.clear(hurtMobs)
	for first = 1, #hurt, HP_MAX do
		local last = math.min(first + HP_MAX - 1, #hurt)
		local buf = buffer.create((last - first + 1) * HP_BYTES)
		for i = first, last do
			local o = (i - first) * HP_BYTES
			buffer.writeu32(buf, o, hurt[i].id)
			buffer.writeu8(buf, o + 4, math.round(hurt[i]:hpFraction() * 255))
		end
		hpEvent:FireAllClients(buf)
	end
end

-- valida foco/regiões vindos do client
local function cleanRules(focus, regions)
	if not table.find(TroopModes.focus, focus) or typeof(regions) ~= "table" then return nil end
	local clean = {}
	for _, region in TroopModes.regions do
		if regions[region] == true then clean[region] = true end
	end
	return if next(clean) then clean else nil
end

local function handleTroops(player: Player, action, a, b, c)
	if action == "get" then
		return configs[player] or { focus = "nearest", regions = { balcony = true } }
	elseif action == "config" then
		local regions = cleanRules(a, b)
		if not regions then return false, "Invalid" end
		configs[player] = { focus = a, regions = regions }
		PlayerData.Set(player, "troopConfig", { focus = a, regions = regions })
		return true
	elseif action == "attack" then
		local target, regions = a, cleanRules(b, c)
		if typeof(target) ~= "Instance" or not target:IsA("Player") or target == player or not target.Parent then
			return false, "Invalid target"
		end
		if not regions then return false, "Invalid" end
		if allies(player, target) then return false, "Same party" end
		if protected(target) then return false, "Player is protected (new)" end
		local now = os.clock()
		local readyIn = (lastAttack[player] or -math.huge) + Economy.attackCooldown - now
		if readyIn > 0 then return false, ("Cooldown: %ds"):format(math.ceil(readyIn)) end
		local sameIn = (lastAttackOn[player][target.UserId] or -math.huge) + Economy.attackSameTargetCooldown - now
		if sameIn > 0 then return false, ("Same player again in %ds"):format(math.ceil(sameIn)) end
		lastAttack[player] = now
		lastAttackOn[player][target.UserId] = now
		attackedSomeone[player] = true -- quem ataca perde a proteção de novato
		attacks[player] = { target = target, focus = b, regions = regions, ends = now + Economy.attackDuration }
		for _, troop in troops do
			if troop.owner == player then troop.target = nil end -- reescolhe já com o ataque
		end
		local server = workspace:GetServerTimeNow()
		player:SetAttribute("AttackEnds", server + Economy.attackDuration)
		player:SetAttribute("AttackReady", server + Economy.attackCooldown)
		return true
	end
	return false, "Invalid"
end

function M.Init(all)
	EconomyService = all.EconomyService
	PlotService = all.PlotService
	HatchService = all.HatchService
	PremiumService = all.PremiumService
	QuestService = all.QuestService
	SeasonService = all.SeasonService
	-- quem acabou de entrar recebe tudo que já existe
	sync.OnServerInvoke = function()
		local out = {}
		for _, t in troops do table.insert(out, { t.id, "troop", t.visual, t.position, t:hpFraction() }) end
		for _, m in mobs do table.insert(out, { m.id, "mob", m.visual, m.position, m:hpFraction() }) end
		return out
	end
end

function M.Start()
	local function added(player: Player)
		joinedAt[player] = os.clock()
		lastAttackOn[player] = {}
		task.spawn(function()
			while player.Parent and not PlayerData.IsLoaded(player) do task.wait(0.5) end
			if not player.Parent then return end
			local saved = PlayerData.Get(player, "troopConfig")
			local regions = saved and cleanRules(saved.focus, saved.regions)
			if regions then configs[player] = { focus = saved.focus, regions = regions } end
		end)
	end
	Players.PlayerAdded:Connect(added)
	for _, player in Players:GetPlayers() do added(player) end
	Players.PlayerRemoving:Connect(function(player)
		for _, t in { configs, attacks, joinedAt, attackedSomeone, lastAttack, lastAttackOn } do t[player] = nil end
	end)
	troopRemote.OnServerInvoke = handleTroops

	PlotService.OnClaimed(function(_player, plot)
		plotMobs[plot] = {}
		for _ = 1, PLOT_MOBS do spawnPlotMob(plot) end
	end)
	PlotService.OnReleased(function(_player, plot)
		for mob in plotMobs[plot] or {} do M.removeMob(mob) end
		plotMobs[plot] = nil
		for _, troop in troops do
			if troop.plot == plot then
				troops[troop.id] = nil
				event:FireAllClients("despawn", troop.id)
			end
		end
		local altar = altars[plot]
		altars[plot] = nil
		for _, thread in altar and altar.queue or {} do task.spawn(thread, false) end -- ninhos param de esperar
	end)

	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(TICK)
			local now = os.clock()
			step(now - last)
			last = now
		end
	end)
end

return M
