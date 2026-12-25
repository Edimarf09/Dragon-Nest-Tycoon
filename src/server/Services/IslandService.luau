-- Monta as ilhas que somem e voltam. O 3D é feito no EDITOR:
--   Workspace.MiniBossIslandTemplate / MobIslandTemplate / TreasureIslandTemplate = modelos pai (PrimaryPart = Base)
--   Workspace.Islands.MiniBoss = marcadores (meio de cada aresta); atributo HeightJitter = ± studs sorteados
--   Workspace.Islands.MobZone  = cilindro dos mobs soltos, fatiado em setores (classe Sector)
--     atributos: InnerRadius, MinGap, Sectors (8), IslandsPerSector (3), ExtraIslandChance (0..1, chance da 4ª)
-- Ilha tesouro: a cada Economy.treasureInterval nasce num setor aleatório; bichos dão Economy.treasureMultiplier×.
-- Arena (Workspace.Arena) e anel (Workspace.Ring) são fixos, direto no mapa.
local ServerStorage = game:GetService("ServerStorage")
local Economy = require(game:GetService("ReplicatedStorage").Shared.Data.Economy)
local SpawnIsland = require(script.Parent.Parent.Classes.SpawnIsland)
local Sector = require(script.Parent.Parent.Classes.Sector)
local Clock = require(script.Parent.Parent.Clock)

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
	for i, marker in folder:GetChildren() do
		local cf = marker.CFrame
		local function spot()
			return cf + Vector3.yAxis * math.random(-jitter, jitter)
		end
		local island = SpawnIsland.new(marker.Name, template, folder, 1, function(cleared)
			Clock.delay(math.random(Economy.miniBossRespawn[1], Economy.miniBossRespawn[2]), function()
				cleared:spawnAt(spot(), true)
			end)
		end)
		island.mobKind = "miniBoss"
		island.elementSlot = i % 2 + 1 -- metade dos vértices com o 1º elemento do boss, metade com o 2º
		marker:Destroy()
		island:spawnAt(spot())
	end
end

local SHOW_SECTOR_WALLS = false -- true = mostra as divisas dos setores no Studio (pra depurar)

local function mobZone(zonePart: BasePart)
	local template = stash("MobIslandTemplate")
	local folder = Instance.new("Folder")
	folder.Name = "Mobs"
	folder.Parent = zonePart.Parent
	local zone = {
		center = zonePart.Position,
		outer = zonePart:GetAttribute("OuterRadius") or zonePart.Size.Y / 2, -- peça vai só até 2048 studs
		height = zonePart.Size.X, -- cilindro em pé: altura = Size.X
		inner = zonePart:GetAttribute("InnerRadius") or 0,
		gap = zonePart:GetAttribute("MinGap") or 0,
		wallMargin = zonePart:GetAttribute("WallMargin") or 40, -- distância mínima da divisa do setor
		sectors = zonePart:GetAttribute("Sectors") or 8,
	}
	local base = zonePart:GetAttribute("IslandsPerSector") or 3
	local extraChance = zonePart:GetAttribute("ExtraIslandChance") or 0
	zonePart:Destroy()
	if SHOW_SECTOR_WALLS and game:GetService("RunService"):IsStudio() then -- paredes na divisa dos setores (debug)
		local len = zone.outer - zone.inner
		for s = 0, zone.sectors - 1 do
			local angle = s * 2 * math.pi / zone.sectors
			local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local wall = Instance.new("Part")
			wall.Name = "SectorWall" .. s
			wall.Anchored, wall.CanCollide, wall.CanQuery, wall.CanTouch, wall.CastShadow = true, false, false, false, false
			wall.Transparency, wall.Color, wall.Material = 0.8, Color3.fromRGB(255, 60, 60), Enum.Material.Neon
			wall.Size = Vector3.new(1, zone.height, len)
			wall.CFrame = CFrame.lookAt(zone.center + dir * (zone.inner + len / 2), zone.center + dir * zone.outer)
			wall.Parent = folder
		end
	end
	for s = 0, zone.sectors - 1 do
		table.insert(sectors, Sector.new(s, zone, template, folder, base, extraChance, Economy.mobIslandCount, Economy.mobIslandRespawn))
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
		Clock.wait(Economy.treasureInterval)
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
	if Economy.treasureEnabled then task.spawn(treasureLoop) end
end

return M
