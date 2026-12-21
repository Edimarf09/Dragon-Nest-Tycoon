-- Ciclo do boss mundial (Workspace.Arena = Great Isle).
-- Boss morreu (ou foi embora) → sorteia os 2 elementos do PRÓXIMO e começa a contagem (Economy.worldBossInterval).
-- Os bichos que nascem nesse meio tempo herdam os elementos do próximo boss:
--   sacada = nenhum · mini ilhas = 1 dos 2 (sorteado) · mini boss = metade dos vértices A, metade B · anel e boss = os 2.
-- Anel (Workspace.Ring): Economy.ringMobs bichos com os 2 elementos = prévia do boss. Somem quando o boss
-- nasce e voltam com os elementos novos quando ele morre.
-- Ninguém matou em Economy.worldBossStay → vai embora sem drop e o ciclo recomeça.
-- Drop: todo mundo que bateu ganha 1 ovo (HatchService.BossDrops, raro pesa pelo dano).
-- Pro client (timer no topo): workspace.BossElements = "fire,ghost", BossAt = hora do servidor
-- (GetServerTimeNow) em que nasce, BossAlive = true enquanto está vivo.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared.Data
local Elements = require(Shared.Elements)
local Economy = require(Shared.Economy)
local Clock = require(script.Parent.Parent.Clock)

local M = {}
local BattleService, HatchService, EconomyService, QuestService, Analytics
local Mobs = require(Shared.Mobs)
local pair = {} -- elementos do boss atual/próximo
local skipWait = false -- Test: pula a contagem
local ring = {} -- [mob] = true: bichos vivos no anel
local ringOpen = false -- false enquanto o boss está vivo

-- ponto aleatório em cima do anel (raio/altura medidos no mapa: atributos RingInner/RingOuter/RingTop no Ring)
local function ringSpot(): Vector3
	local model = workspace.Ring
	local r = math.random(model:GetAttribute("RingInner") or 360, model:GetAttribute("RingOuter") or 400)
	local a = math.random() * math.pi * 2
	local c = model:GetPivot().Position
	return Vector3.new(c.X + math.cos(a) * r, (model:GetAttribute("RingTop") or 102) + 3, c.Z + math.sin(a) * r)
end

local function spawnRingMob()
	local alive = 0
	for _ in ring do alive += 1 end
	if not ringOpen or alive >= Economy.ringMobs then return end -- respawn atrasado de um ciclo antigo
	local mob
	mob = BattleService.spawnMob("strongMob", nil, ringSpot(), {
		onDeath = function()
			ring[mob] = nil
			Clock.delay(math.random(Economy.ringRespawn[1], Economy.ringRespawn[2]), spawnRingMob)
		end,
	})
	ring[mob] = true
end

local function openRing()
	ringOpen = true
	for _ = 1, Economy.ringMobs do spawnRingMob() end
end

local function closeRing()
	ringOpen = false
	for mob in ring do BattleService.removeMob(mob) end
	table.clear(ring)
end

local function rollPair()
	local old = table.concat(pair, ",")
	repeat
		local a = Elements.list[math.random(#Elements.list)]
		local b
		repeat b = Elements.list[math.random(#Elements.list)] until b ~= a
		pair = { a, b }
	until table.concat(pair, ",") ~= old and table.concat({ b, a }, ",") ~= old -- não repete o par anterior
	workspace:SetAttribute("BossElements", table.concat(pair, ","))
end

-- elementos de um bicho que está nascendo agora. slot = 1/2 pra fixar qual dos dois (mini boss por vértice)
function M.ElementsFor(kind: string, slot: number?): { string }
	if kind == "plotMob" then return { "neutral" } end
	if #pair == 0 then rollPair() end -- servidor abrindo: as ilhas nascem antes do ciclo começar
	if kind == "strongMob" or kind == "worldBoss" then return table.clone(pair) end
	return { pair[slot or math.random(2)] }
end

local function spawnBoss()
	local base = workspace.Arena.PrimaryPart
	local boss
	boss = BattleService.spawnMob("worldBoss", nil, base.Position + Vector3.yAxis * (base.Size.X / 2 + 8), {
		onDeath = function()
			HatchService.BossDrops(boss.contribution)
			-- ouro = minutos da própria renda (Economy.worldBossMinutes), XP dividido pela % de dano de cada um (o último golpe não leva nada a mais)
			local total, fighters = 0, 0
			for _, d in boss.contribution do
				total += d
				fighters += 1
			end
			for player, d in boss.contribution do
				if player.Parent and total > 0 then
					Analytics.Mark(player, "boss")
					local _, xpBonus = BattleService.DropBonus(player)
					-- a renda já tem upgrades e passe: aqui só entra o boost temporário (total / base)
					local mult, base = EconomyService.Multiplier(player, "gold")
					local gold = math.floor(boss.rates[player] * Economy.worldBossMinutes * math.min(1, d / total * fighters) * mult / base)
					EconomyService.AddGold(player, gold, "Boss")
					QuestService.Track(player, "goldEarned", gold)
					EconomyService.Earn(player, "xp", Mobs.worldBoss.xp * xpBonus * d / total, true)
				end
			end
		end,
	})
	boss.gold, boss.xp = 0, 0 -- recompensa sai no onDeath, não pro último golpe
	-- contribuição de dano de cada jogador (drop por participação)
	boss.contribution = {}
	boss.rates = {} -- [Player] = renda no 1º golpe (durante a luta ele não farma e a renda cai)
	local takeDamage = boss.takeDamage
	function boss:takeDamage(amount, element, attacker)
		local before = self.hp
		local died = takeDamage(self, amount, element, attacker)
		local owner = attacker and attacker.owner
		if owner and not self.rates[owner] then self.rates[owner] = EconomyService.RewardRate(owner) end
		if owner then self.contribution[owner] = (self.contribution[owner] or 0) + before - math.max(self.hp, 0) end
		return died
	end
	return boss
end

local function cycle()
	while true do
		if #pair == 0 then rollPair() end
		openRing()
		workspace:SetAttribute("BossAlive", false)
		local at = Clock.now() + Economy.worldBossInterval
		workspace:SetAttribute("BossAt", workspace:GetServerTimeNow() + Economy.worldBossInterval)
		skipWait = false
		while not skipWait and Clock.now() < at do Clock.wait(1) end
		closeRing()
		local boss = spawnBoss()
		M.boss = boss
		workspace:SetAttribute("BossAlive", true)
		local leaveAt = Clock.now() + Economy.worldBossStay
		while boss.hp > 0 and Clock.now() < leaveAt do Clock.wait(1) end
		if boss.hp > 0 then BattleService.removeMob(boss) end -- ninguém matou: vai embora sem drop
		M.boss = nil
		rollPair() -- elementos do próximo (nunca o mesmo par seguido)
	end
end

-- Test (só Studio): boss nasce agora / boss vivo (ou nil)
function M.SpawnNow() skipWait = true end
function M.Current() return M.boss end

function M.Init(all)
	BattleService = all.BattleService
	HatchService = all.HatchService
	EconomyService = all.EconomyService
	QuestService = all.QuestService
	Analytics = all.Analytics
end

function M.Start()
	workspace:WaitForChild("Arena")
	workspace:WaitForChild("Ring")
	cycle()
end

return M
