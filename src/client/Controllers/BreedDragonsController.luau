-- Ilha de breeding (tag "SoulBondIsland"): os 2 dragões do cruzamento no Ritual (decisão 2026-12-24, cofre
-- "Dragão - plano de animações"): chegam e deitam virados pro ovo (Ritual_Start), dormem tipo esfinge passando energia
-- (Ritual_Loop, olho Neon apagado, os 2 fora de sincronia) e no fim levantam felizes (Ritual_End) e somem.
-- Tudo pelo Animation Graph (parâmetro Ritual), o mesmo da tropa.
-- O servidor põe a espécie em DragonL / DragonR (BreedService.showCouple); o pé do dragão vai no Attachment
-- Root.DragonPointL / R, que já olha pro ovo (−Z = frente). Só visual no client.
-- ponytail: todas as espécies usam o mesmo ReplicatedStorage.DragonModel (só existe o de fogo); trocar por espécie
-- quando os outros modelos existirem.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anims = require(ReplicatedStorage.Shared.Data.DragonAnimations)

local SCALE = 0.024 -- mesmo tamanho da tropa (TroopRenderer.DRAGON_SCALE)
local START_EYE = 0.83 -- Ritual_Start f26: barriga toca o musgo → olho apaga (dormindo)
local END_TIME = 1.6 -- Ritual_End (40 f) + transição: depois disso o dragão some
local DARK_EYE = Color3.fromRGB(70, 50, 30)

local M = {}

local function show(island: Model, side: string)
	local old = island:FindFirstChild("Couple" .. side)
	if old then
		old.Name = "Leaving" -- acabou: levanta (Ritual_End) com o olho aceso e some
		for _, t in (old:FindFirstChildWhichIsA("Animator", true) or Instance.new("Animator")):GetPlayingAnimationTracks() do
			pcall(t.SetParameter, t, "Ritual", false)
		end
		local eye = old:FindFirstChild("Eye", true)
		if eye then eye.Material, eye.Color = Enum.Material.Neon, eye:GetAttribute("Lit") or eye.Color end
		task.delay(END_TIME, function() old:Destroy() end)
	end
	local species = island:GetAttribute("Dragon" .. side)
	local point = island:FindFirstChild("DragonPoint" .. side, true)
	local template = ReplicatedStorage:FindFirstChild("DragonModel")
	if not (species and point and template) then return end
	local dragon = template:Clone()
	dragon.Name = "Couple" .. side
	dragon:ScaleTo(SCALE)
	for _, p in dragon:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false end
	end
	dragon:PivotTo(point.WorldCFrame)
	dragon.Parent = island
	local animator = dragon:FindFirstChildWhichIsA("Animator", true)
	if not animator then
		local ctrl = dragon:FindFirstChildWhichIsA("AnimationController", true)
		animator = ctrl and Instance.new("Animator", ctrl)
	end
	if animator then
		local anim = Instance.new("Animation")
		anim.AnimationId = Anims.Graph
		local track = animator:LoadAnimation(anim)
		track:Play(0)
		track:SetParameter("Ritual", true)
		track:AdjustSpeed(0.95 + math.random() * 0.1) -- os 2 não respiram juntos
	end
	local eye = dragon:FindFirstChild("Eye", true)
	if eye then
		eye:SetAttribute("Lit", eye.Color)
		task.delay(START_EYE, function()
			if dragon.Name == "Couple" .. side then eye.Material, eye.Color = Enum.Material.SmoothPlastic, DARK_EYE end
		end)
	end
end

local function add(island: Model)
	if not island:IsDescendantOf(workspace) then return end -- o molde no ServerStorage não conta
	for _, side in { "L", "R" } do
		show(island, side)
		island:GetAttributeChangedSignal("Dragon" .. side):Connect(function() show(island, side) end)
	end
end

function M.Start()
	CollectionService:GetInstanceAddedSignal("SoulBondIsland"):Connect(add)
	for _, island in CollectionService:GetTagged("SoulBondIsland") do task.spawn(add, island) end
end

return M
