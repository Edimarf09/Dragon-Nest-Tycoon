-- Loja premium (Robux): game passes + developer products. Catálogo: Shared.Data.Premium.
-- Tudo é developer product (Unlisted: só compra pelo jogo). Permanentes (Premium.passes): posse salva em
-- permanents. ProcessReceipt + PurchaseId salvo em purchases = nunca entrega 2x a mesma compra.
-- id = 0 (ainda não criado no Roblox): SÓ no Studio a compra é simulada e o servidor entrega direto.
-- Item aleatório pago (ovo por Robux, ou ouro comprado que compra ovo): respeita o PolicyService.
-- Remote Premium(action, key): "get" → { owned, restricted } | "buy"(key) → true (simulado) ou "prompt"
local MarketplaceService = game:GetService("MarketplaceService")
local PolicyService = game:GetService("PolicyService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Premium = require(ReplicatedStorage.Shared.Data.Premium)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}
local HatchService, EconomyService, SeasonService, DataService, LuckService
local owned = {} -- [Player] = { [passKey] = true }
local restricted = {} -- [Player] = true: país que bloqueia item aleatório pago

-- marca o passe como do jogador; pacote (includes) marca também as partes
local function give(player: Player, key: string)
	owned[player] = owned[player] or {}
	owned[player][key] = true
	for _, part in Premium.passes[key].includes or {} do owned[player][part] = true end
	for _, old in Premium.passes[key].replaces or {} do owned[player][old] = true end -- degrau menor: bloqueado
end

-- maior bônus entre os passes (degraus que não somam, ex. offlineCap)
function M.Max(player: Player, id: string): number
	local n = 0
	for key in owned[player] or {} do
		local g = Premium.passes[key].grants
		n = math.max(n, g and g[id] or 0)
	end
	return n
end

-- bônus que os passes dão (hatchSlots, incubatorQueue, keepEggProgress, altarCap)
function M.Bonus(player: Player, id: string): number
	local n = 0
	for key in owned[player] or {} do
		n += Premium.passes[key].grants and Premium.passes[key].grants[id] or 0
	end
	return n
end

function M.Has(player: Player, key: string): boolean
	return (owned[player] or {})[key] == true
end

local function blocked(player, def): boolean
	return restricted[player] and (def.randomItem or def.paidCurrency) or false
end

-- entrega um produto (recibo real ou compra simulada no Studio)
local function grant(player: Player, key: string): boolean
	if Premium.passes[key] then -- permanente vendido como developer product: salva e marca
		PlayerData.Set(player, "permanents." .. key, true)
		give(player, key)
		return true
	end
	local def = Premium.products[key]
	if def.seasonPass then
		return SeasonService.GrantPremium(player, key) -- temporada acabou/errada = não entrega
	elseif def.serverLuck then
		LuckService.AddServerLuck()
	elseif def.goldMinutes then
		EconomyService.AddGold(player, EconomyService.PackGold(player, def.goldMinutes), "IAP")
	elseif def.egg then
		HatchService.AddEgg(player, def.egg, "robux")
	elseif def.items then -- pacote de itens: cada um vai pro inventário
		for _, k in def.items do PlayerData.Increment(player, "items." .. k, 1) end
	elseif def.item or def.boost then
		PlayerData.Increment(player, "items." .. key, 1) -- vai pro inventário
	end
	return true
end

local function find(id: number)
	for _, list in { Premium.products, Premium.passes } do
		for key, def in list do
			if def.id == id and id ~= 0 then return key end
		end
	end
	return nil
end

local actions = {}

function actions.get(player)
	return { owned = owned[player] or {}, restricted = restricted[player] == true }
end

function actions.buy(player, key)
	local pass, product = Premium.passes[key], Premium.products[key]
	local def = pass or product
	if not def then return false, "invalid" end
	if blocked(player, def) then return false, "not available in your region" end
	if pass and M.Has(player, key) then return false, "already owned" end
	if def.seasonPass and (SeasonService.IsPremium(player) or not SeasonService.Active()) then
		return false, if SeasonService.Active() then "already owned" else "season over"
	end
	if def.seasonPass and key ~= require(ReplicatedStorage.Shared.Data.Season).productKey then return false, "season over" end
	for _, part in pass and pass.includes or {} do -- pacote: tem alguma parte → compra só o que falta
		if M.Has(player, part) then return false, "already owned" end
	end
	if def.id ~= 0 then return "prompt" end -- client abre a janela do Roblox
	if not RunService:IsStudio() then return false, "not available yet" end
	-- Studio + id 0: simula a compra
	return grant(player, key)
end

local function loadPasses(player: Player)
	owned[player] = {}
	for key in Premium.passes do
		if PlayerData.Get(player, "permanents." .. key) then give(player, key) end
	end
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	-- sem resposta = trata como restrito (no Studio, sem resposta = livre pra testar; use o Player Emulator)
	restricted[player] = if ok then policy.ArePaidRandomItemsRestricted else not RunService:IsStudio()
end

function M.Init(all)
	HatchService = all.HatchService
	EconomyService = all.EconomyService
	LuckService = all.LuckService
	SeasonService = all.SeasonService
	DataService = all.DataService
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Premium"
	remote.Parent = remotes
	remote.OnServerInvoke = function(player, action, key)
		if not actions[action] or (key ~= nil and typeof(key) ~= "string") then return false, "bad request" end
		if not PlayerData.IsLoaded(player) or not owned[player] then return false, "busy" end
		return actions[action](player, key)
	end

	-- produto comprado: entrega uma vez só (PurchaseId salvo no perfil)
	MarketplaceService.ProcessReceipt = function(info)
		local player = Players:GetPlayerByUserId(info.PlayerId)
		local key = find(info.ProductId)
		if not player or not key or not PlayerData.IsLoaded(player) then
			return Enum.ProductPurchaseDecision.NotProcessedYet -- tenta de novo quando ele voltar
		end
		if PlayerData.Get(player, "purchases." .. info.PurchaseId) then
			return Enum.ProductPurchaseDecision.PurchaseGranted
		end
		if not grant(player, key) then return Enum.ProductPurchaseDecision.NotProcessedYet end
		PlayerData.Set(player, "purchases." .. info.PurchaseId, true)
		PlayerData.Increment(player, "stats.robuxSpent", info.CurrencySpent or 0)
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
end

function M.Start()
	DataService.OnLoaded(loadPasses) -- depois do save: os permanentes de developer product ficam nele
	Players.PlayerRemoving:Connect(function(player)
		owned[player], restricted[player] = nil, nil
	end)
end

return M
