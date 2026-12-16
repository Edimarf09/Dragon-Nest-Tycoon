-- Controller do save: abre/fecha a sessão de cada player, formata/migra os dados
-- e entrega pro PlayerData (CRUD). Ninguém mais fala com o banco.
local Players = game:GetService("Players")
local store = require(script.Parent.Parent.Data.DataSource)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}

local profiles = {} -- [Player] = Profile
local loadedCallbacks = {}

-- Migrações: quando o formato do SaveTemplate mudar, sobe o version e adiciona um passo aqui.
local migrations = {
	-- v1 → v2: placas viraram por tipo (Altar1.., Breeding1..) e cada tipo libera as suas
	[1] = function(data)
		local old = data.buildings or {}
		data.buildings = {}
		for key, b in old do
			data.buildings["Altar" .. key] = b
		end
		data.version = 2
	end,
}

local function format(data)
	while migrations[data.version] do
		migrations[data.version](data)
	end
end

function M.OnLoaded(fn: (Player) -> ())
	table.insert(loadedCallbacks, fn)
	for player in profiles do
		task.spawn(fn, player)
	end
end

local function makeLeaderstats(player: Player)
	local folder = Instance.new("Folder")
	folder.Name = "leaderstats"
	local gold = Instance.new("IntValue")
	gold.Name = "Gold"
	gold.Value = PlayerData.Get(player, "gold")
	gold.Parent = folder
	folder.Parent = player
	-- espelho só-leitura pro client (HUD): o servidor escreve, o client só lê
	player:SetAttribute("Gold", PlayerData.Get(player, "gold"))
	player:SetAttribute("Xp", PlayerData.Get(player, "xp"))
end

local function onPlayerAdded(player: Player)
	local profile = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		player:Kick("Não foi possível carregar seus dados. Entre de novo.")
		return
	end

	profile:AddUserId(player.UserId) -- GDPR
	profile:Reconcile() -- campos novos do SaveTemplate entram em saves antigos
	format(profile.Data)

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		PlayerData._unbind(player)
		player:Kick("Sua sessão foi aberta em outro servidor.")
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end

	profiles[player] = profile
	PlayerData._bind(player, profile.Data)
	makeLeaderstats(player)
	print(`[DataService] {player.Name} carregado: {PlayerData.Get(player, "gold")} de ouro`)
	for _, fn in loadedCallbacks do
		task.spawn(fn, player)
	end
end

function M.Init(_all)
	-- placar sempre em dia com o ouro
	PlayerData.Changed(function(player, path, value)
		if path == "gold" then
			local stat = player:FindFirstChild("leaderstats") and player.leaderstats:FindFirstChild("Gold")
			if stat then stat.Value = value end
			player:SetAttribute("Gold", value)
		elseif path == "xp" then
			player:SetAttribute("Xp", value)
		end
	end)
end

function M.Start()
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayerAdded, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local profile = profiles[player]
		if profile then
			PlayerData.Set(player, "lastOnline", os.time())
			profile:EndSession() -- salva e libera o lock
		end
	end)
end

return M
