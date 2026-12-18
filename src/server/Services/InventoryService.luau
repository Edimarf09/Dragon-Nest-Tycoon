-- Inventário (dragões; depois ovos e itens). O save guarda só ids: dragons[uid] = { species, obtainedAt }.
-- O client vê um ESPELHO: pede "get" uma vez e recebe "InventoryChanged" quando muda. Nunca escreve.
-- Ovos: eggs[uid] (HatchService). O espelho manda { dragons, eggs }.
-- Remote Inventory(action, ...): "get" | "starter"(species) — 1º dragão, escolhido ao entrar.
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local STARTERS = { "fire", "water", "air", "earth" }

local M = {}
local BuildService

-- extra = { quality = "great", shiny = true } (do ovo); sem extra = normal
function M.AddDragon(player: Player, species: string, extra): string
	local uid = HttpService:GenerateGUID(false)
	PlayerData.Set(player, "dragons." .. uid, {
		species = species, obtainedAt = os.time(),
		quality = extra and extra.quality or "normal", shiny = extra and extra.shiny or nil,
	})
	PlayerData.Set(player, "album." .. species, true)
	return uid
end

function M.NeedsStarter(player: Player): boolean
	return next(PlayerData.Get(player, "dragons")) == nil and next(PlayerData.Get(player, "eggs")) == nil
end

function M.Init(all)
	BuildService = all.BuildService
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	local changed = Instance.new("RemoteEvent")
	changed.Name = "InventoryChanged"
	changed.Parent = remotes
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Inventory"
	remote.Parent = remotes

	remote.OnServerInvoke = function(player, action, species)
		if not PlayerData.IsLoaded(player) then return nil end
		if action == "get" then
			return { dragons = PlayerData.Get(player, "dragons"), eggs = PlayerData.Get(player, "eggs") }
		elseif action == "starter" then
			if not table.find(STARTERS, species) or not M.NeedsStarter(player) then return false end
			BuildService.GiveStarterNest(player, species, M.AddDragon(player, species))
			return true
		end
		return nil
	end

	-- várias mudanças seguidas (chocar = tira ovo + põe dragão) viram 1 envio só
	local pending = {}
	PlayerData.Changed(function(player, path)
		if pending[player] or not (path:sub(1, 8) == "dragons." or path:sub(1, 5) == "eggs.") then return end
		pending[player] = true
		task.defer(function()
			pending[player] = nil
			if player.Parent and PlayerData.IsLoaded(player) then
				changed:FireClient(player, { dragons = PlayerData.Get(player, "dragons"), eggs = PlayerData.Get(player, "eggs") })
			end
		end)
	end)
end

function M.Start() end

return M
