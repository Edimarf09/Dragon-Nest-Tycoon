-- Ponte que se monta (tag "AnimBridge"; ex.: ServerStorage.LotusBridge das ilhas ligadas na intermediária).
-- Atributo BuildAt (GetServerTimeNow) = quando começa; sem ele, ou já montada, só aparece. Ordem (pedido do usuário):
--   1. os postes (Post) surgem   2. as cordas (Rope) aparecem de transparente pro normal
--   3. as tábuas (Plank) caem do céu uma a uma, da ilha intermediária (pivô da ponte) até a outra ponta.
-- Só visual no client: o servidor já pôs tudo no lugar (até lá a ponte fica escondida aqui).
local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local POSTS, ROPES = 0.5, 0.8 -- segundos de cada etapa
local PLANK_EVERY, PLANK_FALL, PLANK_FROM = 0.12, 0.45, 40 -- intervalo, queda, altura de onde cai
local TOTAL = POSTS + ROPES + 30 * PLANK_EVERY + PLANK_FALL

local M = {}

local function animate(bridge: Model)
	local at = bridge:GetAttribute("BuildAt")
	if not at or workspace:GetServerTimeNow() > at + TOTAL then return end
	local posts, ropes, planks = {}, {}, {}
	for _, p in bridge:GetDescendants() do
		if p:IsA("BasePart") then
			local list = if p.Name == "Post" then posts elseif p.Name == "Rope" then ropes else planks
			table.insert(list, { part = p, alpha = p.Transparency })
			p.LocalTransparencyModifier = 1
		end
	end
	local start = bridge:GetPivot().Position
	table.sort(planks, function(a, b) return (a.part.Position - start).Magnitude < (b.part.Position - start).Magnitude end)
	local conn
	conn = RunService.RenderStepped:Connect(function()
		if not bridge.Parent then conn:Disconnect() return end
		local t = workspace:GetServerTimeNow() - at
		if t < 0 then return end -- a ilha ainda está subindo
		local function ease(x) return TweenService:GetValue(math.clamp(x, 0, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.Out) end
		for _, e in posts do e.part.LocalTransparencyModifier = 1 - ease(t / POSTS) end
		for _, e in ropes do e.part.LocalTransparencyModifier = 1 - ease((t - POSTS) / ROPES) end
		local done = t >= TOTAL
		for i, e in planks do
			local u = (t - POSTS - ROPES - (i - 1) * PLANK_EVERY) / PLANK_FALL
			if u <= 0 then
				e.part.LocalTransparencyModifier = 1
			else
				e.home = e.home or e.part.CFrame -- pega o lugar só aqui: a ilha já parou de subir
				local k = TweenService:GetValue(math.min(u, 1), Enum.EasingStyle.Quad, Enum.EasingDirection.In) -- cai acelerando
				e.part.LocalTransparencyModifier = 0
				e.part.CFrame = e.home + Vector3.yAxis * PLANK_FROM * (1 - k)
			end
		end
		if done then
			for _, e in planks do if e.home then e.part.CFrame = e.home end end
			conn:Disconnect()
		end
	end)
end

function M.Start()
	CollectionService:GetInstanceAddedSignal("AnimBridge"):Connect(animate)
	for _, b in CollectionService:GetTagged("AnimBridge") do task.spawn(animate, b) end
end

return M
