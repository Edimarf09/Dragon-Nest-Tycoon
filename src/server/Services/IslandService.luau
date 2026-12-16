-- Monta as ilhas que somem e voltam. O 3D é feito no EDITOR:
--   Workspace.MiniBossIslandTemplate / MobIslandTemplate / TreasureIslandTemplate = modelos pai (PrimaryPart = Base)
--   Workspace.Islands.MiniBoss = marcadores (meio de cada aresta); atributo HeightJitter = ± studs sorteados
--   Workspace.Islands.MobZone  = cilindro dos mobs soltos, fatiado em setores (classe Sector)
--     atributos: InnerRadius, MinGap, Sectors (8), IslandsPerSector (2), ThirdIslandChance (0..1)
-- Ilha tesouro: a cada Economy.treasureInterval nasce num setor aleatório; bichos dão Economy.treasureMultiplier×.
-- Arena (Workspace.Arena) e anel (Workspace.Ring) são fixos, direto no mapa.
local ServerStorage = game:GetService("ServerStorage")
local Economy = require(game:GetService("ReplicatedStorage").Shared.Data.Economy)
local SpawnIsland = require(script.Parent.Parent.Classes.SpawnIsland)
local Sector = require(script.Parent.Parent.Classes.Sector)

local M = {}
local sectors = {}
local root

-- guarda o pai fora do mapa (as cópias saem dele a cada respawn)
local function stash(name: string): Model
	local template = workspace:WaitForChild(name)
	template.Parent = ServerStorage
	return template
end

-- mini boss: lugar fixo, só a altura é sorteada a cada volta
local function miniBosses(folder: Folder)
	local template = stash("MiniBossIslandTemplate")
	local jitter = folder:GetAttribute("HeightJitter") or 0
	for _, marker in folder:GetChildren() do
		local cf = marker.CFrame
		local function spot()
			return cf + Vector3.yAxis * math.random(-jitter, jitter)
		end
		local island = SpawnIsland.new(marker.Name, template, folder, 1, function(cleared)
			task.delay(math.random(Economy.miniBossRespawn[1], Economy.miniBossRespawn[2]), function()
				cleared:spawnAt(spot(), true)
			end)
		end)
		marker:Destroy()
		island:spawnAt(spot())
	end
end

local function mobZone(zonePart: BasePart)
	local template = stash("MobIslandTemplate")
	local folder = Instance.new("Folder")
	folder.Name = "Mobs"
	folder.Parent = zonePart.Parent
	local zone = {
		center = zonePart.Position,
		outer = zonePart.Size.Y / 2,
		height = zonePart.Size.X, -- cilindro em pé: altura = Size.X
		inner = zonePart:GetAttribute("InnerRadius") or 0,
		gap = zonePart:GetAttribute("MinGap") or 0,
		sectors = zonePart:GetAttribute("Sectors") or 8,
	}
	local base = zonePart:GetAttribute("IslandsPerSector") or 2
	local thirdChance = zonePart:GetAttribute("ThirdIslandChance") or 0
	zonePart:Destroy()
	for s = 0, zone.sectors - 1 do
		table.insert(sectors, Sector.new(s, zone, template, folder, base, thirdChance, Economy.mobIslandCount, Economy.mobIslandRespawn))
	end
end

-- acima dos setores: uma ilha tesouro de cada vez, num setor sorteado
local function treasureLoop()
	local treasure, home
	treasure = SpawnIsland.new("Treasure", stash("TreasureIslandTemplate"), root, Economy.treasureMobCount, function(cleared)
		home:remove(cleared) -- limpou: não volta sozinha, espera o próximo ciclo
	end)
	treasure.rewardMultiplier = Economy.treasureMultiplier
	while true do
		task.wait(Economy.treasureInterval)
		if not treasure.model then -- ponytail: se a anterior ainda está viva, pula este ciclo
			home = sectors[math.random(#sectors)]
			home:spawnIsland(treasure, true)
		end
	end
end

function M.Init(_all)
	root = workspace:WaitForChild("Islands")
	miniBosses(root:WaitForChild("MiniBoss"))
	mobZone(root:WaitForChild("MobZone"))
end

function M.Start()
	task.spawn(treasureLoop)
end

return M
