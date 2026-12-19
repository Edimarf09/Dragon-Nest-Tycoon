-- Loja premium (Robux): game passes + developer products. Catálogo: Shared.Data.Premium.
-- Passes: dono consultado no MarketplaceService (não vai pro save). Produtos: ProcessReceipt e o
-- PurchaseId salvo em purchases (nunca entrega 2x a mesma compra).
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
local HatchService, EconomyService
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
	local def = Premium.products[key]
	if def.gold then
		EconomyService.AddGold(player, def.gold)
	elseif def.egg then
		HatchService.AddEgg(player, def.egg, "robux")
	elseif def.item or def.boost then
		PlayerData.Increment(player, "items." .. key, 1) -- vai pro inventário
	end
	return true
end

local function find(id: number)
	for key, def in Premium.products do
		if def.id == id and id ~= 0 then return key end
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
	for _, part in pass and pass.includes or {} do -- pacote: tem alguma parte → compra só o que falta
		if M.Has(player, part) then return false, "already owned" end
	end
	if def.id ~= 0 then return "prompt" end -- client abre a janela do Roblox
	if not RunService:IsStudio() then return false, "not available yet" end
	-- Studio + id 0: simula a compra
	if pass then
		give(player, key)
		return true
	end
	return grant(player, key)
end

local function loadPasses(player: Player)
	owned[player] = {}
	for key, def in Premium.passes do
		if def.id ~= 0 then
			local ok, has = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, def.id)
			if ok and has then give(player, key) end
		end
	end
	local ok, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
	-- sem resposta = trata como restrito (no Studio, sem resposta = livre pra testar; use o Player Emulator)
	restricted[player] = if ok then policy.ArePaidRandomItemsRestricted else not RunService:IsStudio()
end

function M.Init(all)
	HatchService = all.HatchService
	EconomyService = all.EconomyService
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
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, bought)
		if not bought then return end
		for key, def in Premium.passes do
			if def.id == passId then give(player, key) end
		end
	end)
end

function M.Start()
	Players.PlayerAdded:Connect(loadPasses)
	for _, p in Players:GetPlayers() do task.spawn(loadPasses, p) end
	Players.PlayerRemoving:Connect(function(player)
		owned[player], restricted[player] = nil, nil
	end)
end

return M
