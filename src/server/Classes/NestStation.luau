-- Ninho de elemento: a cada ciclo produz uma tropa do seu elemento e solta uma orbe até o altar.
-- Fogo/água/ar/terra são a MESMA classe: elemento, cor e tempo vêm do catálogo (Shared.Data.Buildings).
local TweenService = game:GetService("TweenService")
local Station = require(script.Parent.Station)
local Elements = require(game:GetService("ReplicatedStorage").Shared.Data.Elements)

local NestStation = Station.extend()

local ORB_TIME = 1.2

function NestStation:onCycle()
	local altar = self.plot.model:FindFirstChild("Altar")
	if not altar then return end
	-- orbe da cor do elemento voando até o altar (placeholder visual)
	local orb = Instance.new("Part")
	orb.Name = "Orb"
	orb.Shape = Enum.PartType.Ball
	orb.Size = Vector3.new(2, 2, 2)
	orb.Material = Enum.Material.Neon
	orb.Color = Elements.color(self.def.element)
	orb.Anchored, orb.CanCollide, orb.CanQuery, orb.CanTouch = true, false, false, false
	orb.Position = self.model:GetPivot().Position + Vector3.yAxis * 8
	orb.Parent = self.plot.model
	local tween = TweenService:Create(orb, TweenInfo.new(ORB_TIME, Enum.EasingStyle.Sine), {
		Position = altar.Position + Vector3.yAxis * 4,
	})
	tween:Play()
	tween.Completed:Once(function()
		orb:Destroy()
		-- TODO parte 4: a tropa nasce no altar e segue pelo caminho até a sacada
	end)
end

return NestStation
