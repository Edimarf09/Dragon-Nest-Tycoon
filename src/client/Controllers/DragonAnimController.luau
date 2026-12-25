-- Animações do dragão (feitas no Blender). Ids: Shared.Data.DragonAnimations.
-- Graph: liga o Animation Graph do dragão (state machine + blend spaces, montado por tools/build_dragon_graph.luau)
-- e devolve o track; o jogo só passa parâmetros com track:SetParameter (Speed, Turn, Airborne, Hit...).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anims = require(ReplicatedStorage.Shared.Data.DragonAnimations)

local M = {}

local function animator(model)
	local a = model:FindFirstChildWhichIsA("Animator", true)
	if a then return a end
	local ctrl = model:FindFirstChildWhichIsA("AnimationController", true)
	if ctrl then -- modelo só com AnimationController: cria o Animator
		a = Instance.new("Animator")
		a.Parent = ctrl
	end
	return a
end

local function load(model, id)
	local a = animator(model)
	if not a or id == "" then return nil end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	return a:LoadAnimation(anim)
end

function M.Graph(model)
	local track = load(model, Anims.Graph)
	if track then track:Play(0) end
	return track
end

return M
