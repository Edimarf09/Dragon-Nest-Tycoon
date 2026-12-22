-- Rankings (D1 no Balanceamento): 3 painéis no pódio da ilha central, cada um com Mais rico e Mais XP.
--   Global = OrderedDataStore que nunca zera · Season = um por temporada (temporada nova = BD novo vazio)
--   Server = só quem está neste servidor (sem BD).
--   Mais rico = stats.goldEarned (todo ouro que já entrou). Temporada = total agora − total no começo dela (rankStart).
-- Visual no editor: Hub.Podium.<Global|Season|Server>.Board (SurfaceGui) > Gold, Xp (TextLabel com a lista)
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local UserService = game:GetService("UserService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Season = require(ReplicatedStorage.Shared.Data.Season)
local Format = require(ReplicatedStorage.Shared.Format)
local DataConfig = require(script.Parent.Parent.Data.DataConfig)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local TOP = 10
local SERVER_EVERY, WRITE_EVERY, READ_EVERY = 10, 300, 120 -- segundos

local M = {}
local env = DataConfig.environment
local stores -- nil no mock (banco falso): só o painel do servidor
if env ~= "mock" then
	local suffix = if env == "prod" then "" else "_" .. env -- Studio não suja o ranking de verdade
	local function store(name) return DataStoreService:GetOrderedDataStore(name .. suffix) end
	stores = {
		Global = { Gold = store("RankGold"), Xp = store("RankXp") },
		Season = { Gold = store("RankGold_S" .. Season.id), Xp = store("RankXp_S" .. Season.id) },
	}
end
local last = {} -- [Player] = pontos da última leitura (pra gravar ao sair: o perfil já pode ter sido solto)
local names = {} -- [userId] = DisplayName

local function scores(player: Player)
	if not PlayerData.IsLoaded(player) then return last[player] end
	local gold, xp = math.floor(PlayerData.Get(player, "stats.goldEarned")), math.floor(PlayerData.Get(player, "xp"))
	local start = PlayerData.Get(player, "rankStart")
	if start.id ~= Season.id then -- 1ª vez nesta temporada: o que já tinha não conta
		start = { id = Season.id, gold = gold, xp = xp }
		PlayerData.Set(player, "rankStart", start)
	end
	last[player] = { Global = { Gold = gold, Xp = xp }, Season = { Gold = gold - start.gold, Xp = xp - start.xp } }
	return last[player]
end

local function write(player: Player)
	local s = stores and scores(player)
	if not s then return end
	for board, cats in stores do
		for cat, store in cats do
			pcall(store.SetAsync, store, tostring(player.UserId), s[board][cat])
		end
	end
end

local function fetchNames(ids)
	local missing = {}
	for _, id in ids do
		if not names[id] then table.insert(missing, id) end
	end
	if #missing == 0 then return end
	local ok, infos = pcall(UserService.GetUserInfosByUserIdsAsync, UserService, missing)
	if ok then
		for _, info in infos do names[info.Id] = info.DisplayName end
	end
end

-- entries = { { id = userId, value = n }, ... } já em ordem
local function render(board: string, cat: string, entries)
	local podium = workspace:FindFirstChild("Hub") and workspace.Hub:FindFirstChild("Podium")
	local label = podium and podium:FindFirstChild(board) and podium[board]:FindFirstChild("Board", true)
	label = label and label:FindFirstChild(cat)
	if not label then return end
	local ids = {}
	for _, e in entries do table.insert(ids, e.id) end
	fetchNames(ids)
	local lines = {}
	for i, e in entries do
		table.insert(lines, `{i}. {names[e.id] or "?"}   {Format(e.value)}`)
	end
	label.Text = if #lines > 0 then table.concat(lines, "\n") else "—"
end

local function readTop()
	for board, cats in stores do
		for cat, store in cats do
			local ok, pages = pcall(store.GetSortedAsync, store, false, TOP)
			if ok then
				local entries = {}
				for _, row in pages:GetCurrentPage() do
					table.insert(entries, { id = tonumber(row.key), value = row.value })
				end
				render(board, cat, entries)
			end
		end
	end
end

local function renderServer()
	for _, cat in { "Gold", "Xp" } do
		local entries = {}
		for _, player in Players:GetPlayers() do
			local s = scores(player)
			if s then table.insert(entries, { id = player.UserId, value = s.Global[cat] }) end
		end
		table.sort(entries, function(a, b) return a.value > b.value end)
		render("Server", cat, { table.unpack(entries, 1, TOP) })
	end
end

function M.Init(all)
	all.DataService.OnLoaded(write) -- entrou: já aparece no global/temporada na próxima leitura
end

function M.Start()
	Players.PlayerRemoving:Connect(function(player)
		write(player)
		last[player] = nil
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do task.spawn(write, player) end
		task.wait(3)
	end)
	local t = 0
	while true do
		renderServer()
		if stores and t % WRITE_EVERY == 0 then
			for _, player in Players:GetPlayers() do task.spawn(write, player) end
		end
		if stores and t % READ_EVERY == 0 then task.delay(5, readTop) end -- 5 s depois: já com a gravação
		task.wait(SERVER_EVERY)
		t += SERVER_EVERY
	end
end

return M
