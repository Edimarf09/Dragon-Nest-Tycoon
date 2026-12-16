-- Configurações do jogador: o client lê (GetSettings) e pede pra salvar (SaveSettings).
-- O servidor valida tudo: volumes viram número entre 0 e 1, graphics só "auto"/"low"/"medium"/"high".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local VOLUMES = { master = true, music = true, sfx = true }
local GRAPHICS = { auto = true, low = true, medium = true, high = true }
local MIN_INTERVAL = 0.5 -- s entre saves do mesmo player (anti-spam)

local M = {}
local lastSave = {} -- [Player] = os.clock()

local function sanitize(input)
	if typeof(input) ~= "table" then return nil end
	local clean = {}
	for key in VOLUMES do
		local v = input[key]
		if typeof(v) == "number" and v == v then -- v == v descarta NaN
			clean[key] = math.clamp(v, 0, 1)
		end
	end
	if GRAPHICS[input.graphics] then
		clean.graphics = input.graphics
	end
	return clean
end

function M.Init(_all)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage

	local get = Instance.new("RemoteFunction")
	get.Name = "GetSettings"
	get.OnServerInvoke = function(player)
		while not PlayerData.IsLoaded(player) and player.Parent do
			task.wait(0.1)
		end
		return player.Parent and table.clone(PlayerData.Get(player, "settings")) or nil
	end
	get.Parent = remotes

	local save = Instance.new("RemoteEvent")
	save.Name = "SaveSettings"
	save.OnServerEvent:Connect(function(player, input)
		if not PlayerData.IsLoaded(player) then return end
		local now = os.clock()
		if lastSave[player] and now - lastSave[player] < MIN_INTERVAL then return end
		lastSave[player] = now
		local clean = sanitize(input)
		if not clean then return end
		PlayerData.Update(player, "settings", function(current)
			for k, v in clean do
				current[k] = v
			end
			return current
		end)
	end)
	save.Parent = remotes
end

function M.Start()
	game:GetService("Players").PlayerRemoving:Connect(function(player)
		lastSave[player] = nil
	end)
end

return M
