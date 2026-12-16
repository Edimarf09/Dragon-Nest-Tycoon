-- Barrinha de progresso em cima das estações (ninhos, incubadoras...): enche até 100% e volta.
-- Só aparece de perto (MaxDistance do BillboardGui). Visual no editor: ReplicatedStorage.UI.StationBar.
-- Lê os atributos CycleStart/CycleTime que o servidor põe no modelo; a conta é toda aqui no client.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Elements = require(ReplicatedStorage:WaitForChild("Shared").Data.Elements)
local Buildings = require(ReplicatedStorage.Shared.Data.Buildings)

local M = {}
local bars = {} -- [modelo] = Fill

local function attach(building: Instance)
	if not building:IsA("Model") or bars[building] then return end
	local plot = building.Parent and building.Parent.Parent
	local slot = plot and plot:FindFirstChild("Slots") and plot.Slots:FindFirstChild(building.Name)
	local def = slot and Buildings.list[slot:GetAttribute("Building")]
	if not def or not def.station then return end
	local bar = ReplicatedStorage.UI.StationBar:Clone()
	bar.Adornee = building.PrimaryPart
	if def.element then bar.Back.Fill.BackgroundColor3 = Elements.color(def.element) end
	bar.Parent = building
	bars[building] = bar.Back.Fill
	building.Destroying:Once(function() bars[building] = nil end)
end

function M.Init(_all) end

function M.Start()
	ReplicatedStorage:WaitForChild("UI"):WaitForChild("StationBar")
	local plots = workspace:WaitForChild("Plots")
	-- qualquer construção em qualquer plot (dá pra ver a dos vizinhos chegando perto)
	for _, d in plots:GetDescendants() do
		if d.Parent and d.Parent.Name == "Buildings" then attach(d) end
	end
	plots.DescendantAdded:Connect(function(d)
		if d.Parent and d.Parent.Name == "Buildings" then task.defer(attach, d) end
	end)

	RunService.RenderStepped:Connect(function()
		local now = workspace:GetServerTimeNow()
		for building, fill in bars do
			local start, duration = building:GetAttribute("CycleStart"), building:GetAttribute("CycleTime")
			local progress = if start and duration then math.clamp((now - start) / duration, 0, 1) else 0
			fill.Size = UDim2.fromScale(progress, 1)
		end
	end)
end

return M
