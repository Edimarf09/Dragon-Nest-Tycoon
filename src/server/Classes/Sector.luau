-- Uma fatia da zona dos mobs soltos (8 setores = "octodrante"). Tem a sua lista de ilhas e sabe
-- onde elas podem nascer. Quando uma ilha some, espera o timer e a faz nascer em outro lugar do setor.
-- Regra anti "sem mob pra farmar": se o setor ficar sem nenhuma ilha viva, uma surge na hora.
local SpawnIsland = require(script.Parent.SpawnIsland)
local Clock = require(script.Parent.Parent.Clock)

local Sector = {}
Sector.__index = Sector

-- zone = { center, inner, outer, height, gap, sectors } (do cilindro MobZone)
-- count ilhas garantidas + 1 reserva, que nasce por sorteio (extraChance) toda vez que uma ilha do setor morre
function Sector.new(index: number, zone, template: Model, folder: Instance, count: number, extraChance: number, mobCount: number, respawn: { number })
	local self = setmetatable({ index = index, zone = zone, respawn = respawn, extraChance = extraChance, islands = {} }, Sector)
	local function make(i)
		return SpawnIsland.new("S" .. index .. "_" .. i, template, folder, mobCount, function(cleared)
			self:onCleared(cleared)
		end)
	end
	for i = 1, count do
		self:spawnIsland(make(i))
	end
	self.extra = make(count + 1)
	if math.random() < extraChance then
		self:spawnIsland(self.extra)
	end
	return self
end

-- lugar aleatório dentro desta fatia do cilindro, longe das outras ilhas do setor
function Sector:randomSpot(): CFrame
	local z = self.zone
	local width = 2 * math.pi / z.sectors
	local pos
	for _ = 1, 30 do -- ponytail: tentativa e erro, só olha o próprio setor (a margem da divisa evita encostar no vizinho)
		local r = math.sqrt(math.random() * (z.outer ^ 2 - z.inner ^ 2) + z.inner ^ 2) -- uniforme na área
		local margin = math.min(z.wallMargin / r, width / 2) -- longe da divisa (em ângulo, nesse raio)
		local angle = self.index * width + margin + math.random() * (width - 2 * margin)
		pos = z.center + Vector3.new(math.cos(angle) * r, (math.random() - 0.5) * z.height, math.sin(angle) * r)
		local free = true
		for _, other in self.islands do
			local p = other:position()
			if p and (p - pos).Magnitude < z.gap then free = false break end
		end
		if free then break end
	end
	return CFrame.new(pos) * CFrame.Angles(0, math.random() * math.pi * 2, 0)
end

-- também serve pra ilhas de fora (ex.: ilha tesouro): ela passa a contar no espaçamento do setor
function Sector:spawnIsland(island, rise: boolean?)
	if not table.find(self.islands, island) then
		table.insert(self.islands, island)
	end
	local cf = self:randomSpot()
	-- tier pela distância: borda = 1, perto do centro = 3 (Shared.Data.Mobs.looseMob)
	local z = self.zone
	local r = (Vector3.new(cf.X, 0, cf.Z) - Vector3.new(z.center.X, 0, z.center.Z)).Magnitude
	island.tier = 1 + math.clamp(math.floor((z.outer - r) / (z.outer - z.inner) * 3), 0, 2)
	island:spawnAt(cf, rise)
end

function Sector:remove(island)
	local i = table.find(self.islands, island)
	if i then table.remove(self.islands, i) end
end

function Sector:onCleared(island)
	local anyAlive = false
	for _, other in self.islands do
		if other.model then anyAlive = true break end
	end
	if not anyAlive then -- nunca deixa o setor sem ilha pra farmar: a que morreu volta na hora
		self:spawnIsland(island, true)
	elseif island ~= self.extra then -- as garantidas sempre voltam
		Clock.delay(math.random(self.respawn[1], self.respawn[2]), function()
			self:spawnIsland(island, true)
		end)
	end
	-- a reserva: sorteio a cada morte no setor (se não estiver viva nem já agendada)
	if self.extra.model or self.extraPending or math.random() >= self.extraChance then return end
	self.extraPending = true
	Clock.delay(math.random(self.respawn[1], self.respawn[2]), function()
		self.extraPending = false
		self:spawnIsland(self.extra, true)
	end)
end

return Sector
