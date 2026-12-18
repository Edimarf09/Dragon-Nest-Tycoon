-- Loja em ouro (ovos) e upgrades. O servidor valida e cobra; o client só pede.
-- Remote Shop(action, id): "get" → { upgrades } | "egg"(tier) | "upgrade"(id)
-- Upgrades com robux = true não são vendidos aqui (loja premium).
-- Game passes e ProcessReceipt (Robux) entram na loja premium.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage.Shared.Data
local Shop = require(Shared.Shop)
local Upgrades = require(Shared.Upgrades)
local Eggs = require(Shared.Eggs)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}
local HatchService
local busy = {}

local function pay(player, cost): boolean
	if PlayerData.Get(player, "gold") < cost then return false end
	PlayerData.Increment(player, "gold", -cost)
	return true
end

local actions = {}

function actions.get(player)
	return { upgrades = PlayerData.Get(player, "upgrades") }
end

function actions.egg(player, tier)
	local price = Shop.eggs[tier]
	if not price then return false, "invalid" end
	if not pay(player, price) then return false, "not enough gold" end
	HatchService.AddEgg(player, tier, "shop")
	return true, Eggs.tiers[tier].name
end

function actions.upgrade(player, id)
	local def = Upgrades[id]
	if not def or def.robux then return false, "invalid" end
	local level = PlayerData.Get(player, "upgrades." .. id) or 0
	if level >= def.maxLevel then return false, "max level" end
	if not pay(player, Shop.upgradeCost(def, level)) then return false, "not enough gold" end
	PlayerData.Set(player, "upgrades." .. id, level + 1)
	return true, level + 1
end

function M.Init(all)
	HatchService = all.HatchService
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Shop"
	remote.Parent = remotes
	remote.OnServerInvoke = function(player, action, id)
		if not actions[action] or (id ~= nil and typeof(id) ~= "string") then return false, "bad request" end
		if busy[player] or not PlayerData.IsLoaded(player) then return false, "busy" end
		busy[player] = true
		local ok, result = actions[action](player, id)
		busy[player] = nil
		return ok, result
	end
end

function M.Start()
	Players.PlayerRemoving:Connect(function(player) busy[player] = nil end)
end

return M
