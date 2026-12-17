-- Placa de construção (pai). O que TODA placa faz: saber o tipo, aceitar ou não uma construção,
-- colocar/tirar o modelo e marcar se está liberada. As filhas (AltarSlot, BreedingSlot) definem o tipo
-- e, quando precisarem, comportamento próprio (ex.: breeding cruzar dragões).
-- Estado replicado nos atributos da peça: Unlocked (bool), Building (id ou nil) e o dragão dentro
-- (DragonUid, DragonSpecies). O client só lê.
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")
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
	return def ~= nil and def.slot == self.kind
end

function Slot:setUnlocked(unlocked: boolean?)
	self.part:SetAttribute("Unlocked", unlocked)
end

-- põe (ou tira, com id nil) o modelo da construção em cima da placa
function Slot:place(id: string?)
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
	if id then
		local building = ServerStorage.Buildings[id]:Clone()
		building.Name = self.name
		building:PivotTo(self.part.CFrame * CFrame.new(0, self.part.Size.Y / 2, 0))
		building.Parent = folder
		Slot.ghostUntilClear(building)
		local class = STATIONS[Buildings.list[id].station]
		if class then
			self.station = class.new(building, self, Buildings.list[id])
		end
	end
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
