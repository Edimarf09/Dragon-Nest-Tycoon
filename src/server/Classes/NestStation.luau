-- Ninho de elemento: com um dragão dentro (do mesmo elemento), a cada ciclo produz uma tropa daquela espécie.
-- Sem dragão = parado.
-- Altar cheio → espera na fila com a barra em 100%. Tem vaga → orbe voa até o altar → tropa nasce lá.
-- Fogo/água/ar/terra são a MESMA classe: elemento, cor e tempo vêm do catálogo (Shared.Data.Buildings).
local TweenService = game:GetService("TweenService")
local Station = require(script.Parent.Station)
local Elements = require(game:GetService("ReplicatedStorage").Shared.Data.Elements)
local BattleService = require(script.Parent.Parent.Services.BattleService)
local EconomyService = require(script.Parent.Parent.Services.EconomyService)

local Species = require(game:GetService("ReplicatedStorage").Shared.Data.Species)
local Eggs = require(game:GetService("ReplicatedStorage").Shared.Data.Eggs)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local NestStation = Station.extend()

function NestStation:canRun(): boolean
	return self.slot.species ~= nil
end

local ORB_TIME = 1.2

-- upgrade "Faster nest": −1% do ciclo por nível
function NestStation:cycleTime(): number
	local owner = self.plot.owner
	return self.def.cycle * (1 - (if owner then EconomyService.UpgradeBonus(owner, "nestSpeed") else 0))
end

function NestStation:onCycle()
	local species = self.slot.species
	if not species or not BattleService.reserve(self.plot) then return end -- espera vaga no altar (fila)
	local altar = self.plot.model:FindFirstChild("Altar")
	if not self.active or not altar then
		BattleService.release(self.plot)
		return
	end
	-- orbe da cor do elemento voando até o altar = a tropa sendo entregue
	local orb = Instance.new("Part")
	orb.Name = "Orb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(2, 2, 2)
	orb.Material = Enum.Material.Neon
	orb.Color = Elements.color(Species[species].elements[1])
	orb.Anchored, orb.CanCollide, orb.CanQuery, orb.CanTouch = true, false, false, false
	orb.Position = self.model:GetPivot().Position + Vector3.yAxis * 8
	orb.Parent = self.plot.model
	local tween = TweenService:Create(orb, TweenInfo.new(ORB_TIME, Enum.EasingStyle.Sine), {
		Position = altar.Position + Vector3.yAxis * 4,
	})
	tween:Play()
	tween.Completed:Wait()
	orb:Destroy()
	local owner = self.plot.owner
	local dragon = owner and self.slot.dragon and PlayerData.IsLoaded(owner) and PlayerData.Get(owner, "dragons." .. self.slot.dragon)
	if self.active and dragon then
		BattleService.spawnTroop(self.plot, species, Eggs.power(dragon), dragon.shiny)
	else
		BattleService.release(self.plot)
	end
end

return NestStation
