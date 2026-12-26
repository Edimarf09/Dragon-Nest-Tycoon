-- Placa de construção (pai). O que TODA placa faz: saber o tipo, aceitar ou não uma construção,
-- colocar/tirar o modelo e marcar se está liberada. As filhas (AltarSlot, BreedingSlot) definem o tipo
-- e, quando precisarem, comportamento próprio (ex.: breeding cruzar dragões).
-- Estado replicado nos atributos da peça: Unlocked (bool), Building (id ou nil) e o dragão dentro
-- (DragonUid, DragonSpecies). O client só lê.
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Buildings = require(game:GetService("ReplicatedStorage").Shared.Data.Buildings)
local Species = require(game:GetService("ReplicatedStorage").Shared.Data.Species)

local STATIONS = { -- Buildings.list[id].station → classe
	nest = require(script.Parent.NestStation),
}

local Slot = {}
Slot.__index = Slot
Slot.kind = nil -- cada filha define

function Slot.new(part: BasePart, plot)
	local self = setmetatable({}, Slot)
	self.part = part
	self.plot = plot
	self.name = part.Name -- ex.: Altar3 (é a chave no save)
	self.order = tonumber(part.Name:match("%d+")) -- ordem de liberação dentro do tipo
	return self
end

-- filha herda do pai: setmetatable(Filha, { __index = Slot })
function Slot.extend(kind: string)
	local Child = setmetatable({}, { __index = Slot })
	Child.__index = Child
	Child.kind = kind
	function Child.new(part, plot)
		return setmetatable(Slot.new(part, plot), Child)
	end
	return Child
end

function Slot:accepts(id: string): boolean
	local def = Buildings.list[id]
	local only = self.part:GetAttribute("Only") -- vaga fixa (ilha do breeding: centro = Incubator, lados = Soul Bond Nest)
	return def ~= nil and def.slot == self.kind and (only == nil or only == id)
end

function Slot:setUnlocked(unlocked: boolean?)
	self.part:SetAttribute("Unlocked", unlocked)
	self:decor()
end

-- peça em cima da vaga pelo estado (cofre "Modelo - Pedras das vagas"): trancada = monte de pedras com a placa de
-- madeira (com colisão), liberada e vazia = anel de pedrinhas (sem colisão), construída = nada. Só vagas de ninho.
-- Pivô no centro, 0,25 abaixo do topo da placa invisível, frente (−Z) virada pro altar (só na horizontal).
local DECOR = { altar = { locked = "SlotLocked", empty = "SlotRing" } }
function Slot:decor()
	local def = DECOR[self.kind]
	if not def then return end
	local want = if self.part:GetAttribute("Building") then nil
		elseif self.part:GetAttribute("Unlocked") then def.empty else def.locked
	local old = self.part:FindFirstChild("Decor")
	if old and old:GetAttribute("Kind") == want then return end
	if old then old:Destroy() end
	if not want then return end
	local decor = ServerStorage[want]:Clone()
	decor.Name = "Decor"
	decor:SetAttribute("Kind", want)
	local p = self.part.Position + Vector3.yAxis * (self.part.Size.Y / 2 - 0.25)
	local altar = self.plot.model.Altar.Position
	decor:PivotTo(CFrame.lookAt(p, Vector3.new(altar.X, p.Y, altar.Z)))
	decor.Parent = self.part
end

-- põe (ou tira, com id nil) o modelo da construção em cima da placa
-- fresh = acabou de comprar (ilha sobe de baixo e a ponte se monta); sem fresh = carregando o save, já no lugar
function Slot:place(id: string?, fresh: boolean?)
	local folder = self.plot.model:FindFirstChild("Buildings")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Buildings"
		folder.Parent = self.plot.model
	end
	local old = folder:FindFirstChild(self.name)
	if old then old:Destroy() end
	if self.station then
		self.station:stop()
		self.station = nil
	end
	self:setDragon(nil)
	self.part:SetAttribute("Building", id)
	self:decor()
	if not id then self:menuAt(nil) end
	if id then
		local point = Buildings.list[id].island and self.part:FindFirstChild("IslandPoint")
		local building
		if point then
			building = Slot.island(ServerStorage[Buildings.list[id].island], point.WorldCFrame, fresh)
		else
			building = ServerStorage.Buildings[id]:Clone()
			building:PivotTo(self.part.CFrame * CFrame.new(0, self.part.Size.Y / 2, 0))
		end
		building.Name = self.name
		building.Parent = folder
		if not point then Slot.ghostUntilClear(building) end -- ilha: sem colisão o player cairia (nasce onde não tem ninguém)
		self:menuAt(building:GetAttribute("MenuAt"))
		local class = STATIONS[Buildings.list[id].station]
		if class then
			self.station = class.new(building, self, Buildings.list[id])
		end
	end
end

-- construção que é uma ilha (incubadora = ilha de lótus): ponte (ServerStorage.LotusBridge, pivô no começo, vai pra
-- frente do `at`, atributo Length) saindo da ponta da ilha intermediária (`at` = Attachment IslandPoint da placa, olhando
-- pra fora) e a ilha com o BridgePoint encostado no fim da ponte, a frente (deck, −Z) virada pra ponte.
-- Comprou (fresh): sobe de 500 abaixo em RISE_TIME (igual às mini ilhas) e a ponte se monta no client depois
-- (atributo BuildAt da ponte: BridgeController). Atributo MenuAt = onde fica o botão da placa (Root.MenuPoint).
local RISE_FROM, RISE_TIME = 500, 4
function Slot.island(template: Model, at: CFrame, fresh: boolean?): Model
	local island = template:Clone()
	local bridge = ServerStorage.LotusBridge:Clone()
	local finish = at * CFrame.new(0, 0, -bridge:GetAttribute("Length"))
	local bp = island:GetPivot():PointToObjectSpace(island:FindFirstChild("BridgePoint", true).WorldPosition)
	local target = CFrame.lookAt(finish.Position, finish.Position - at.LookVector) * CFrame.new(-bp)
	island:PivotTo(target)
	bridge:PivotTo(at)
	bridge.Parent = island
	local menu = island:FindFirstChild("MenuPoint", true)
	if menu then island:SetAttribute("MenuAt", menu.WorldPosition) end
	if fresh then
		bridge:SetAttribute("BuildAt", workspace:GetServerTimeNow() + RISE_TIME)
		island:PivotTo(target - Vector3.yAxis * RISE_FROM)
		task.defer(function() -- já está no workspace (quem chamou pôs o Parent)
			local start = os.clock()
			while island.Parent and os.clock() - start < RISE_TIME do
				local t = TweenService:GetValue((os.clock() - start) / RISE_TIME, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
				island:PivotTo(target - Vector3.yAxis * RISE_FROM * (1 - t))
				RunService.Heartbeat:Wait()
			end
			if island.Parent then island:PivotTo(target) end
		end)
	end
	return island
end

-- botão "E" da placa (Attachment PromptPoint) vai pra `at` (ex.: escadinha da ilha de lótus); nil = volta pro lugar dela
function Slot:menuAt(at: Vector3?)
	local point = self.part:FindFirstChild("PromptPoint")
	if not point then return end
	if not point:GetAttribute("Home") then point:SetAttribute("Home", point.Position) end
	if at then point.WorldPosition = at else point.Position = point:GetAttribute("Home") end
end

-- construção nasce sem colisão; liga quando nenhum personagem estiver dentro dela (não prende ninguém)
function Slot.ghostUntilClear(building: Model)
	local solid = {}
	for _, p in building:GetDescendants() do
		if p:IsA("BasePart") and p.CanCollide then
			p.CanCollide = false
			table.insert(solid, p)
		end
	end
	if #solid == 0 then return end
	task.spawn(function()
		local inside = true
		while inside and building.Parent do
			task.wait(0.5)
			local cf, size = building:GetBoundingBox()
			inside = false
			for _, player in Players:GetPlayers() do
				local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
				local d = root and cf:PointToObjectSpace(root.Position):Abs()
				if d and d.X < size.X / 2 + 3 and d.Y < size.Y / 2 + 4 and d.Z < size.Z / 2 + 3 then inside = true end
			end
		end
		for _, p in solid do p.CanCollide = true end
	end)
end

-- dragão colocado na construção (ninho usa a espécie pra gerar tropa)
function Slot:setDragon(uid: string?, species: string?)
	self.dragon, self.species = uid, species
	self.part:SetAttribute("DragonUid", uid)
	self.part:SetAttribute("DragonSpecies", species)
end

-- o dragão serve nessa construção? (ninho de fogo aceita qualquer dragão que tenha fogo)
function Slot:acceptsDragon(species: string): boolean
	local def = Buildings.list[self.part:GetAttribute("Building")]
	local sp = Species[species]
	return def ~= nil and def.station == "nest" and sp ~= nil and table.find(sp.elements, def.element) ~= nil
end

return Slot
