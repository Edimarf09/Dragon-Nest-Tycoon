-- Passe da temporada (Battle Pass) + skins exclusivas. Dados: Shared.Data.Season.
-- XP do passe só vem das quests do passe (QuestService chama M.AddXp). Recompensa entra sozinha ao subir
-- de nível; premium (developer product da temporada, PremiumService chama M.GrantPremium) entrega na hora
-- as premium dos níveis já passados. Temporada nova (Season.id mudou) → progresso zera.
-- Skins: island (chão do plot), station (Body dos ninhos/incubadoras), dragon (efeito nas tropas: BattleService
-- lê M.Equipped e o TroopRenderer desenha).
-- Remote Season(action, ...): "get" → estado | "equip"(skinId) | "unequip"(kind). Evento SeasonChanged(estado).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Season = require(ReplicatedStorage.Shared.Data.Season)
local Format = require(ReplicatedStorage.Shared.Format)
local Premium = require(ReplicatedStorage.Shared.Data.Premium)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}
local EconomyService, HatchService, PlotService
local notify, changed

local function toast(player, text)
	notify = notify or ReplicatedStorage.Remotes:FindFirstChild("Notify")
	if notify and player.Parent then notify:FireClient(player, text) end
end

-- temporada nova: zera o progresso do passe (o premium antigo fica salvo, mas não vale nesta)
local function ensure(player)
	local s = PlayerData.Get(player, "season")
	if s.id ~= Season.id then
		PlayerData.Set(player, "season", { id = Season.id, xp = 0, tier = 0, premiumTier = 0, special = {} })
	end
	return PlayerData.Get(player, "season")
end

function M.IsPremium(player: Player): boolean
	return PlayerData.Get(player, "seasonPremium." .. Season.productKey) == true
end

function M.Active(): boolean
	return Season.active(os.time())
end

-- entrega uma recompensa (passe e quests do jogo usam a mesma). Retorna o texto do que entregou (ouro = valor final)
function M.GrantReward(player: Player, r): string
	if r.goldMinutes then
		local gold = math.floor(EconomyService.RewardRate(player) * r.goldMinutes)
		EconomyService.AddGold(player, gold, "Season")
		return Format(gold) .. " gold"
	elseif r.egg then
		HatchService.AddEgg(player, r.egg, "season")
	elseif r.item then
		PlayerData.Increment(player, "items." .. r.item, r.count or 1)
	elseif r.skin then
		PlayerData.Set(player, "cosmetics.owned." .. r.skin, true)
	end
	return Season.rewardName(r)
end

-- entrega o que falta até o nível atual (grátis sempre; premium se comprou)
local function catchUp(player)
	local s = ensure(player)
	local tier = Season.tierOf(s.xp)
	local got = {}
	for t = s.tier + 1, tier do
		local r = Season.tiers[t].free
		if r then table.insert(got, M.GrantReward(player, r)) end
	end
	s.tier = tier
	if M.IsPremium(player) then
		for t = s.premiumTier + 1, tier do
			local r = Season.tiers[t].premium
			table.insert(got, M.GrantReward(player, r))
		end
		s.premiumTier = tier
	end
	PlayerData.Set(player, "season", s)
	if #got > 0 then toast(player, "Pass reward: " .. table.concat(got, ", ")) end
end

function M.AddXp(player: Player, amount: number)
	if not M.Active() or not PlayerData.IsLoaded(player) then return end
	local s = ensure(player)
	local before = Season.tierOf(s.xp)
	s.xp += amount
	PlayerData.Set(player, "season", s)
	if Season.tierOf(s.xp) > before then toast(player, "Pass tier " .. Season.tierOf(s.xp) .. "!") end
	catchUp(player)
end

-- comprou o premium da temporada (PremiumService): marca pelo produto e entrega os níveis já passados
function M.GrantPremium(player: Player, productKey: string): boolean
	if productKey ~= Season.productKey or not M.Active() then return false end
	PlayerData.Set(player, "seasonPremium." .. productKey, true)
	catchUp(player)
	return true
end

-- ===== skins =====
function M.Equipped(player: Player, kind: string): string?
	return PlayerData.IsLoaded(player) and PlayerData.Get(player, "cosmetics.equipped." .. kind) or nil
end

-- pinta uma peça com a skin (ou volta pro original salvo nos atributos)
local function paint(part: BasePart, skin)
	if part:GetAttribute("OrigColor") == nil then
		part:SetAttribute("OrigColor", part.Color)
		part:SetAttribute("OrigMaterial", part.Material.Name)
	end
	part.Color = if skin then skin.color else part:GetAttribute("OrigColor")
	part.Material = Enum.Material[if skin then skin.material else part:GetAttribute("OrigMaterial")]
end

-- skin de ilha pinta a grama (a Base é invisível); a cor multiplica a cor por vértice da malha (normal 222,222,222)
local function grass(plot): BasePart
	local visual = plot.model:FindFirstChild("Visual")
	return visual and visual:FindFirstChild("Terrain_Grass") or plot.base
end

local function stationParts(plot)
	local list = {}
	local folder = plot.model:FindFirstChild("Buildings")
	for _, d in folder and folder:GetDescendants() or {} do
		if d:IsA("BasePart") and d.Name == "Body" then table.insert(list, d) end
	end
	return list
end

local watching = {} -- [plot] = conexão (construção nova pega a skin)
local function apply(player: Player)
	local plot = PlotService.GetPlot(player)
	if not plot then return end
	local island = Season.skins[M.Equipped(player, "island") or ""]
	paint(grass(plot), island)
	local station = Season.skins[M.Equipped(player, "station") or ""]
	for _, part in stationParts(plot) do paint(part, station) end
	if not watching[plot] then
		watching[plot] = plot.model.DescendantAdded:Connect(function(d)
			local owner = plot.owner
			if owner and d:IsA("BasePart") and d.Name == "Body" and d:IsDescendantOf(plot.model:FindFirstChild("Buildings") or plot.model) then
				local skin = Season.skins[M.Equipped(owner, "station") or ""]
				if skin then paint(d, skin) end
			end
		end)
	end
end

local function snapshot(player)
	local s = ensure(player)
	return { season = s, premium = M.IsPremium(player), cosmetics = PlayerData.Get(player, "cosmetics"), now = os.time() }
end

local actions = {}
function actions.get(player)
	return snapshot(player)
end
function actions.equip(player, skinId)
	local skin = Season.skins[skinId]
	if not skin or not PlayerData.Get(player, "cosmetics.owned." .. skinId) then return false, "not owned" end
	PlayerData.Set(player, "cosmetics.equipped." .. skin.kind, skinId)
	apply(player)
	return true
end
function actions.unequip(player, kind)
	if kind ~= "dragon" and kind ~= "island" and kind ~= "station" then return false, "invalid" end
	PlayerData.Set(player, "cosmetics.equipped." .. kind, nil)
	apply(player)
	return true
end

function M.Init(all)
	EconomyService = all.EconomyService
	HatchService = all.HatchService
	PlotService = all.PlotService
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	changed = Instance.new("RemoteEvent")
	changed.Name = "SeasonChanged"
	changed.Parent = remotes
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Season"
	remote.Parent = remotes
	remote.OnServerInvoke = function(player, action, arg)
		if not actions[action] or (arg ~= nil and typeof(arg) ~= "string") then return false, "bad request" end
		if not PlayerData.IsLoaded(player) then return false, "busy" end
		return actions[action](player, arg)
	end
	-- espelho: mudou passe/premium/skins → manda o estado (1 envio por frame)
	local pending = {}
	PlayerData.Changed(function(player, path)
		local root = path:match("^(%a+)")
		if pending[player] or not (root == "season" or root == "seasonPremium" or root == "cosmetics") then return end
		pending[player] = true
		task.defer(function()
			pending[player] = nil
			if player.Parent and PlayerData.IsLoaded(player) then changed:FireClient(player, snapshot(player)) end
		end)
	end)
	assert(Premium.products[Season.productKey], "Season.productKey sem produto em Shared.Data.Premium")
end

function M.Start()
	PlotService.OnClaimed(function(player)
		task.defer(apply, player) -- depois do BuildService montar as construções
	end)
	PlotService.OnReleased(function(_player, plot)
		paint(grass(plot), nil) -- plot volta ao normal pro próximo dono
		if watching[plot] then watching[plot]:Disconnect() watching[plot] = nil end
	end)
end

return M
