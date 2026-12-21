-- Uma ilha com bichos. Só cuida de si: nasce num lugar, spawna os bichos e, quando o último morre,
-- se destrói e avisa o dono (onCleared). Quem decide ONDE e QUANDO ela volta é o dono (ex.: Quadrant).
-- Os bichos são dados no BattleService (o client desenha).
local TweenService = game:GetService("TweenService")
local BattleService = require(script.Parent.Parent.Services.BattleService)
local RunService = game:GetService("RunService")
local Clock = require(script.Parent.Parent.Clock)

local RISE_FROM = 500 -- studs abaixo do lugar final (o Workspace.CloudFloor fica em y -400: nasce escondida)
local RISE_TIME = 4
local SINK_TIME = 3

-- desliza a ilha de um CFrame pro outro
local function glide(model: Model, from: CFrame, to: CFrame, duration: number, direction: Enum.EasingDirection)
	local start = Clock.now()
	while Clock.now() - start < duration and model.Parent do
		local t = TweenService:GetValue((Clock.now() - start) / duration, Enum.EasingStyle.Quint, direction)
		model:PivotTo(from:Lerp(to, t))
		RunService.Heartbeat:Wait()
	end
	if model.Parent then model:PivotTo(to) end
end

local SpawnIsland = {}
SpawnIsland.__index = SpawnIsland

function SpawnIsland.new(name: string, template: Model, parent: Instance, mobCount: number, onCleared: (any) -> ())
	return setmetatable({
		name = name,
		template = template,
		parent = parent,
		mobCount = mobCount,
		onCleared = onCleared,
		rewardMultiplier = 1, -- ilha tesouro = 2 (bichos dão 2× XP e ouro)
		mobKind = "looseMob", -- Shared.Data.Mobs: looseMob (rochas), miniBoss...
	}, SpawnIsland)
end

function SpawnIsland:position(): Vector3?
	return self.model and self.model:GetPivot().Position
end

-- rise = true: sobe de baixo do chão de nuvem (respawn). false: já aparece no lugar (início do servidor).
function SpawnIsland:spawnAt(cf: CFrame, rise: boolean?)
	local island = self.template:Clone()
	island.Name = self.name
	island:SetAttribute("RewardMultiplier", self.rewardMultiplier)
	island:SetAttribute("Tier", self.tier) -- client pode mostrar o perigo
	local target = cf * island:GetPivot().Rotation -- mantém o pai em pé
	island:PivotTo(target)
	self.model = island
	self.alive = 0
	if rise then
		island:PivotTo(target - Vector3.yAxis * RISE_FROM)
		island.Parent = self.parent
		task.spawn(function()
			glide(island, island:GetPivot(), target, RISE_TIME, Enum.EasingDirection.Out)
			if self.model == island then self:spawnMobs() end -- bichos chegam quando a ilha para
		end)
	else
		island.Parent = self.parent
		self:spawnMobs()
	end
end

-- bichos em cima da ilha (dados no BattleService; o client desenha). Morreu o último → a ilha some.
function SpawnIsland:spawnMobs()
	local base = self.model.PrimaryPart
	local top = base.Position + Vector3.yAxis * (base.Size.X / 2 + 2) -- cilindro em pé: altura = Size.X
	local spread = base.Size.Y * 0.3
	local pack = if self.mobKind == "looseMob" then {} else nil -- ilhas comuns brigam em bando
	for _ = 1, self.mobCount do
		self.alive += 1
		local pos = top + Vector3.new(math.random(-spread, spread), 0, math.random(-spread, spread))
		BattleService.spawnMob(self.mobKind, self.tier, pos, {
			reward = self.rewardMultiplier,
			pack = pack,
			elementSlot = self.elementSlot, -- mini boss: elemento fixo pelo vértice
			onDeath = function()
				self.alive -= 1
				if self.alive == 0 then self:destroy() end
			end,
		})
	end
end

function SpawnIsland:destroy()
	if not self.model then return end
	local island = self.model
	self.model = nil
	task.spawn(function() -- afunda nas nuvens e some
		local from = island:GetPivot()
		glide(island, from, from - Vector3.yAxis * RISE_FROM, SINK_TIME, Enum.EasingDirection.In)
		island:Destroy()
	end)
	self.onCleared(self)
end

return SpawnIsland
