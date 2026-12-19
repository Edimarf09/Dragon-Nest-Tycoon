-- Desenha tropas e bichos a partir do que o servidor manda (BattleService). Sem Humanoid, sem física:
-- peças ancoradas só neste client, movidas todas de uma vez por frame (BulkMoveTo) com suavização,
-- então o movimento fica liso mesmo com o servidor mandando posição só 10× por segundo.
-- Tropa = esfera da cor do elemento. Bicho = cubo (cor/tamanho por tipo). Placeholder até ter modelos.
-- Toda entidade tem barra de vida em cima (ReplicatedStorage.UI.HealthBar); tropa também tem a barra
-- do ataque carregado (amarela).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Elements = require(ReplicatedStorage:WaitForChild("Shared").Data.Elements)

local SMOOTH = 12 -- quanto maior, mais rápido alcança a posição do servidor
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
local entities = {} -- [id] = { part, target }

local function setBar(bar: Frame, fraction: number)
	bar.Fill.Size = UDim2.fromScale(fraction, 1)
end

local function spawn(id: number, kind: string, visual: string, position: Vector3, hp: number?)
	if entities[id] then return end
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
	entities[id] = { part = part, bar = bar, target = position, moves = kind == "troop" }
end

local function despawn(id: number)
	local e = entities[id]
	if e then
		e.part:Destroy()
		entities[id] = nil
	end
end

function M.Init(_all) end

function M.Start()
	folder = Instance.new("Folder")
	folder.Name = "Battle"
	folder.Parent = workspace
	ReplicatedStorage:WaitForChild("UI"):WaitForChild("HealthBar")
	local remotes = ReplicatedStorage:WaitForChild("Remotes")

	remotes:WaitForChild("Battle").OnClientEvent:Connect(function(action, id, kind, visual, position, hp)
		if action == "spawn" then
			spawn(id, kind, visual, position, hp)
		elseif action == "despawn" then
			despawn(id)
		end
	end)
	remotes:WaitForChild("BattleSnap").OnClientEvent:Connect(function(buf: buffer)
		for o = 0, buffer.len(buf) - 1, 18 do -- id u32, x y z f32, vida u8, carga u8
			local e = entities[buffer.readu32(buf, o)]
			if e then
				e.target = Vector3.new(buffer.readf32(buf, o + 4), buffer.readf32(buf, o + 8), buffer.readf32(buf, o + 12))
				setBar(e.bar.Health, buffer.readu8(buf, o + 16) / 255)
				setBar(e.bar.Charge, buffer.readu8(buf, o + 17) / 255)
			end
		end
	end)
	remotes:WaitForChild("BattleHp").OnClientEvent:Connect(function(buf: buffer)
		for o = 0, buffer.len(buf) - 1, 5 do -- id u32, vida u8
			local e = entities[buffer.readu32(buf, o)]
			if e then setBar(e.bar.Health, buffer.readu8(buf, o + 4) / 255) end
		end
	end)
	for _, info in remotes:WaitForChild("BattleSync"):InvokeServer() do
		spawn(info[1], info[2], info[3], info[4], info[5])
	end

	local parts, cframes = {}, {}
	RunService.RenderStepped:Connect(function(dt)
		table.clear(parts)
		table.clear(cframes)
		local alpha = 1 - math.exp(-SMOOTH * dt)
		for _, e in entities do
			if e.moves then
				table.insert(parts, e.part)
				table.insert(cframes, CFrame.new(e.part.Position:Lerp(e.target, alpha)))
			end
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return M
