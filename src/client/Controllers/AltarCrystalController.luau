-- Cristal do altar de cada plot (PlotTemplate.Visual.Altar_Crystal, origem no centro): gira e flutua devagar.
-- Só no client (peça ancorada, nada replica). Com streaming, pega o cristal quando ele chega.
local RunService = game:GetService("RunService")

local SPIN = math.rad(20) -- graus/s
local BOB, BOB_SPEED = 1.5, 0.8 -- studs de sobe-desce, ciclos/s ÷ 2π

local M = {}
local crystals = {} -- [MeshPart] = CFrame original

local function add(d)
	if d.Name == "Altar_Crystal" and d:IsA("BasePart") and not crystals[d] then crystals[d] = d.CFrame end
end

function M.Start()
	local plots = workspace:WaitForChild("Plots")
	for _, d in plots:GetDescendants() do add(d) end
	plots.DescendantAdded:Connect(add)
	plots.DescendantRemoving:Connect(function(d) crystals[d] = nil end)
	local parts, cframes = {}, {}
	RunService.RenderStepped:Connect(function()
		table.clear(parts)
		table.clear(cframes)
		local t = os.clock()
		for part, home in crystals do
			table.insert(parts, part)
			table.insert(cframes, home * CFrame.new(0, math.sin(t * BOB_SPEED) * BOB, 0) * CFrame.Angles(0, t * SPIN, 0))
		end
		workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
	end)
end

return M
