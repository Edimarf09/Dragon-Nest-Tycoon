-- Logo animada (tipo rig 2D): asas batendo, rabo balançando, luz girando atrás e estrelinhas piscando.
-- Só no menu (MainMenu.Home.Logo). No loading a logo é parada (pedido do usuário: animada lá ficava feia).
-- Visual no editor: um Frame "Logo" com Rays, Glow, Body, WingL, WingR, Tail (ImageLabel) e Sparkles (Frame
-- com ImageLabels). As peças são recortes da logo com o PIVÔ NO CENTRO (o Roblox gira pelo centro).
-- Uso: require(ReplicatedFirst.LogoAnim)(frameLogo)
local RunService = game:GetService("RunService")

local FLAP, FLAP_SPEED = 7, 2.4 -- graus, rad/s
local TAIL, TAIL_SPEED = 5, 1.7
local RAYS_SPEED = 10 -- graus/s
local SPARK_LIFE = 1.2 -- segundos de cada piscada

return function(logo: GuiObject)
	local wingL, wingR, tail = logo:FindFirstChild("WingL"), logo:FindFirstChild("WingR"), logo:FindFirstChild("Tail")
	local rays, glow = logo:FindFirstChild("Rays"), logo:FindFirstChild("Glow")
	local sparks = {}
	for _, s in (logo:FindFirstChild("Sparkles") or logo):GetChildren() do
		if s:IsA("ImageLabel") and s.Name == "Sparkle" then
			table.insert(sparks, { gui = s, size = s.Size, born = -math.random() * SPARK_LIFE * 2 })
		end
	end
	local t0 = os.clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not logo.Parent then conn:Disconnect() return end
		if not logo.Visible then return end
		local t = os.clock() - t0
		local flap = math.sin(t * FLAP_SPEED) * FLAP
		if wingL then wingL.Rotation = flap end
		if wingR then wingR.Rotation = -flap end
		if tail then tail.Rotation = math.sin(t * TAIL_SPEED + 1) * TAIL end
		if rays then
			rays.Rotation = t * RAYS_SPEED % 360
			rays.ImageTransparency = 0.25 + math.sin(t * 1.3) * 0.1
		end
		if glow then glow.ImageTransparency = 0.12 + math.sin(t * 0.9) * 0.08 end
		-- estrelinha: cresce e some girando; quando acaba renasce em outro lugar em volta da logo
		for _, s in sparks do
			local k = (t - s.born) / SPARK_LIFE
			if k >= 1 then
				s.born = t + math.random() * 0.6 -- pausa antes de piscar de novo
				local a = math.random() * math.pi * 2
				s.gui.Position = UDim2.fromScale(0.5 + math.cos(a) * (0.35 + math.random() * 0.2), 0.45 + math.sin(a) * (0.45 + math.random() * 0.25))
				k = 0
			end
			local p = math.max(k, 0)
			local pop = math.sin(p * math.pi) -- 0 → 1 → 0
			s.gui.Size = UDim2.new(s.size.X.Scale * pop, 0, s.size.Y.Scale * pop, 0)
			s.gui.Rotation = p * 90
			s.gui.Visible = k > 0
		end
	end)
end
