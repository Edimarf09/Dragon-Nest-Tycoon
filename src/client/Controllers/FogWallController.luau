-- Parede de neblina: um tubo aberto em cima e embaixo em volta da câmera, no alcance da neblina
-- (Lighting.FogEnd, que o SettingsController ajusta pelo Graphics). A neblina do Roblox não pinta o céu,
-- então sem isso o que está longe vira silhueta. O tubo tem a cor da neblina e some em degradê no topo,
-- deixando o céu aparecer por cima. Embaixo ele encontra o Workspace.CloudFloor (mesma cor).
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local SEGMENTS = 120
local BOTTOM, TOP = -450, 550 -- altura (mundo) do tubo
local FADE = 0.3 -- fração de cima que vai sumindo
local FOLLOW = 10 -- studs que a câmera anda antes do tubo acompanhar

local M = {}
local wall: Model?
local lastPos = Vector3.zero

local function build(radius: number)
	if wall then wall:Destroy() end
	wall = Instance.new("Model")
	wall.Name = "FogWall"
	-- largura exata pras bordas se encostarem sem sobrepor (sobreposição transparente vira risco claro)
	local width = 2 * radius * math.tan(math.pi / SEGMENTS)
	local height = TOP - BOTTOM
	for i = 1, SEGMENTS do
		local angle = i / SEGMENTS * 2 * math.pi
		local pos = Vector3.new(math.cos(angle) * radius, (TOP + BOTTOM) / 2, math.sin(angle) * radius)
		local panel = Instance.new("Part")
		panel.Anchored, panel.CanCollide, panel.CanQuery, panel.CanTouch, panel.CastShadow = true, false, false, false, false
		panel.Transparency = 1
		panel.Size = Vector3.new(width, height, 1)
		panel.CFrame = CFrame.lookAt(pos, Vector3.new(0, pos.Y, 0)) -- frente virada pra câmera
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0 -- sem luz/sombra: cor exata da neblina
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 1
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BorderSizePixel = 0
		fill.BackgroundColor3 = Lighting.FogColor
		local gradient = Instance.new("UIGradient")
		gradient.Rotation = 90 -- de cima (0) pra baixo (1)
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(FADE, 0),
			NumberSequenceKeypoint.new(1, 0),
		})
		gradient.Parent = fill
		fill.Parent = gui
		gui.Parent = panel
		panel.Parent = wall
	end
	wall.WorldPivot = CFrame.new() -- pivô no chão do centro: PivotTo move em X/Z (e sobe com a câmera acima de 300)
	wall.Parent = workspace.CurrentCamera -- só existe neste client
	lastPos = Vector3.new(math.huge, 0, 0) -- força reposicionar
end

function M.Init(_all) end

function M.Start()
	build(Lighting.FogEnd)
	Lighting:GetPropertyChangedSignal("FogEnd"):Connect(function()
		build(Lighting.FogEnd)
	end)
	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera.CFrame.Position
		local flat = Vector3.new(cam.X, math.max(0, cam.Y - 300), cam.Z) -- lá no alto (ilha central) o tubo sobe junto
		if wall and (flat - lastPos).Magnitude > FOLLOW then
			lastPos = flat
			wall:PivotTo(CFrame.new(flat))
		end
	end)
end

return M
