-- Uma ilha com bichos. Só cuida de si: nasce num lugar, spawna os bichos e, quando o último morre,
-- se destrói e avisa o dono (onCleared). Quem decide ONDE e QUANDO ela volta é o dono (ex.: Quadrant).
-- Os bichos ficam em <ilha>.Mobs.
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local RISE_FROM = 500 -- studs abaixo do lugar final (o Workspace.CloudFloor fica em y -400: nasce escondida)
local RISE_TIME = 4
local SINK_TIME = 3

-- desliza a ilha de um CFrame pro outro
local function glide(model: Model, from: CFrame, to: CFrame, duration: number, direction: Enum.EasingDirection)
	local start = os.clock()
	while os.clock() - start < duration and model.Parent do
		local t = TweenService:GetValue((os.clock() - start) / duration, Enum.EasingStyle.Quint, direction)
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
		rewardMultiplier = 1, -- ilha tesouro = 2 (os bichos leem o atributo RewardMultiplier da ilha)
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
	local target = cf * island:GetPivot().Rotation -- mantém o pai em pé
	island:PivotTo(target)
	local mobs = Instance.new("Folder")
	mobs.Name = "Mobs"
	mobs.Parent = island
	self.model = island
	self:spawnMobs(mobs)
	self.conn = mobs.ChildRemoved:Connect(function()
		if #mobs:GetChildren() == 0 then
			self:destroy()
		end
	end)
	if rise then
		island:PivotTo(target - Vector3.yAxis * RISE_FROM)
		island.Parent = self.parent
		task.spawn(glide, island, island:GetPivot(), target, RISE_TIME, Enum.EasingDirection.Out)
	else
		island.Parent = self.parent
	end
end

-- TODO parte 4: bichos de verdade (classe Mob/MiniBoss). Por enquanto: bloco vermelho no topo.
function SpawnIsland:spawnMobs(folder: Folder)
	local base = self.model.PrimaryPart
	local top = base.Position + Vector3.yAxis * (base.Size.X / 2 + 2) -- cilindro em pé: altura = Size.X
	local spread = base.Size.Y * 0.3
	for _ = 1, self.mobCount do
		local mob = Instance.new("Part")
		mob.Name = "Mob"
		mob.Anchored = true
		mob.Size = Vector3.new(4, 4, 4)
		mob.Color = if self.rewardMultiplier > 1 then Color3.fromRGB(255, 200, 40) else Color3.fromRGB(200, 50, 50)
		mob.Position = top + Vector3.new(math.random(-spread, spread), 0, math.random(-spread, spread))
		mob.Parent = folder
	end
end

function SpawnIsland:destroy()
	if not self.model then return end
	self.conn:Disconnect()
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
