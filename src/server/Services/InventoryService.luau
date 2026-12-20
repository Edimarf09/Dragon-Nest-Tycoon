-- Inventário (dragões; depois ovos e itens). O save guarda só ids: dragons[uid] = { species, obtainedAt }.
-- O client vê um ESPELHO: pede "get" uma vez e recebe "InventoryChanged" quando muda. Nunca escreve.
-- Ovos: eggs[uid] (HatchService). Itens de Robux: items[chave] = qtd. O espelho manda { dragons, eggs, items }.
-- Remote Inventory(action, ...): "get" | "starter"(species) — 1º dragão, escolhido ao entrar
--   | "use"(itemKey, element?) — ativa um boost (EconomyService.UseBoost) ou abre um ovo de elemento.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerData = require(script.Parent.Parent.Data.PlayerData)
local Species = require(game:GetService("ReplicatedStorage").Shared.Data.Species)
local Premium = require(game:GetService("ReplicatedStorage").Shared.Data.Premium)

local STARTERS = { "fire", "water", "air", "earth" }

local M = {}
local BuildService, EconomyService, HatchService, Analytics

-- extra = { quality = "great", shiny = true } (do ovo); sem extra = normal
function M.AddDragon(player: Player, species: string, extra): string
	local uid = HttpService:GenerateGUID(false)
	PlayerData.Set(player, "dragons." .. uid, {
		species = species, obtainedAt = os.time(),
		quality = extra and extra.quality or "normal", shiny = extra and extra.shiny or nil,
	})
	PlayerData.Set(player, "album." .. species, true)
	Analytics.Mark(player, "rarity_" .. Species[species].rarity)
	return uid
end

function M.NeedsStarter(player: Player): boolean
	return next(PlayerData.Get(player, "dragons")) == nil and next(PlayerData.Get(player, "eggs")) == nil
end

-- item "ovo de elemento": vira um ovo da espécie básica desse elemento (raridade da espécie)
function M.UseEggPick(player: Player, key: string, element: any): (boolean, string?)
	local def = Premium.products[key]
	local sp = typeof(element) == "string" and Species[element]
	if not (sp and #sp.elements == 1 and sp.elements[1] == element) then return false, "invalid element" end
	if (PlayerData.Get(player, "items." .. key) or 0) < 1 then return false, "no item" end
	PlayerData.Increment(player, "items." .. key, -1)
	local extra = if def.eggPick == "boosted" then { species = element, boosted = true } else { species = element, quality = def.eggPick }
	HatchService.AddEgg(player, sp.rarity, "robux", extra)
	return true
end

-- o que o client espelha
local function snapshot(player)
	return { dragons = PlayerData.Get(player, "dragons"), eggs = PlayerData.Get(player, "eggs"), items = PlayerData.Get(player, "items") }
end

function M.Init(all)
	BuildService = all.BuildService
	EconomyService = all.EconomyService
	HatchService = all.HatchService
	Analytics = all.Analytics
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local changed = Instance.new("RemoteEvent")
	changed.Name = "InventoryChanged"
	changed.Parent = remotes
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Inventory"
	remote.Parent = remotes

	remote.OnServerInvoke = function(player, action, species, element)
		if not PlayerData.IsLoaded(player) then return nil end
		if action == "get" then
			return snapshot(player)
		elseif action == "starter" then
			if not table.find(STARTERS, species) or not M.NeedsStarter(player) then return false end
			BuildService.GiveStarterNest(player, species, M.AddDragon(player, species))
			return true
		elseif action == "use" and typeof(species) == "string" then
			local def = Premium.products[species]
			if def and def.eggPick then return M.UseEggPick(player, species, element) end
			return EconomyService.UseBoost(player, species)
		end
		return nil
	end

	-- várias mudanças seguidas (chocar = tira ovo + põe dragão) viram 1 envio só
	local pending = {}
	PlayerData.Changed(function(player, path)
		local root = path:match("^(%a+)%.")
		if pending[player] or not (root == "dragons" or root == "eggs" or root == "items") then return end
		pending[player] = true
		task.defer(function()
			pending[player] = nil
			if player.Parent and PlayerData.IsLoaded(player) then
				changed:FireClient(player, snapshot(player))
			end
		end)
	end)
end

function M.Start() end

return M
