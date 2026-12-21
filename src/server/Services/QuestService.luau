-- Quests: dois sistemas separados no mesmo motor. Dados: Shared.Data.Quests + Season.special.
--   pass → XP do Passe (SeasonService.AddXp); só conta com temporada ativa
--   game → ouro/ovo/item (SeasonService.GrantReward)
-- Outros services chamam M.Track(player, stat, n). Completou = entrega sozinho (sem botão de resgatar).
-- Período virou (diário/semanal/mensal) = sorteia quests novas. Progresso é mexido na tabela viva do save
-- (kills chegam várias por segundo) e o client recebe QuestsChanged no máximo 1×/s.
-- Remote Quests("get") → estado.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Quests = require(ReplicatedStorage.Shared.Data.Quests)
local Season = require(ReplicatedStorage.Shared.Data.Season)
local PlayerData = require(script.Parent.Parent.Data.PlayerData)

local M = {}
local SeasonService
local changed, notify
local dirty = {} -- [Player] = true

local defs = {} -- [questId] = def (procura rápida)
for _, system in { Quests.pass, Quests.game } do
	for _, period in system do
		for _, def in period.pool do defs[def.id] = def end
	end
end
for _, def in Season.special do defs[def.id] = def end

-- sorteia `pick` quests do pool (sem repetir)
local function roll(period)
	local pool = table.clone(period.pool)
	local list = {}
	for _ = 1, math.min(period.pick, #pool) do
		local def = table.remove(pool, math.random(#pool))
		table.insert(list, { id = def.id, progress = 0 })
	end
	return list
end

-- garante as quests do período atual (sorteia de novo se virou o dia/semana/mês)
local function refresh(player)
	local now = os.time()
	for name, system in Quests do
		if type(system) ~= "table" or not system.daily then continue end
		local saved = PlayerData.Get(player, "quests." .. name)
		for period, conf in system do
			local key = Quests.periodKey(period, now)
			if not saved[period] or saved[period].key ~= key then
				saved[period] = { key = key, list = roll(conf) }
				dirty[player] = true
			end
			local list = saved[period].list
			for i = #list, 1, -1 do -- quest que saiu do jogo: some do save (senão trava o bônus do período)
				if not defs[list[i].id] then table.remove(list, i) dirty[player] = true end
			end
		end
	end
end

local function text(def)
	return string.format(def.text, def.goal)
end

local function complete(player, system, def)
	notify = notify or ReplicatedStorage.Remotes:WaitForChild("Notify")
	if system == "pass" then
		SeasonService.AddXp(player, def.xp)
		notify:FireClient(player, `Quest done: {text(def)} (+{def.xp} Pass XP)`)
	else
		notify:FireClient(player, `Quest done: {text(def)} (+{SeasonService.GrantReward(player, def.reward)})`)
	end
end

-- soma progresso nas quests com esse stat. Entrega quem completou.
function M.Track(player: Player, stat: string, n: number)
	if n <= 0 or not PlayerData.IsLoaded(player) then return end
	refresh(player)
	local seasonOn = SeasonService.Active()
	local function bump(system, q)
		local def = defs[q.id]
		if q.claimed or not def or def.stat ~= stat then return end
		q.progress = math.min(def.goal, q.progress + n)
		dirty[player] = true
		if q.progress >= def.goal then
			q.claimed = true
			complete(player, system, def)
		end
	end
	for name, periods in PlayerData.Get(player, "quests") do
		if name == "pass" and not seasonOn then continue end
		for period, saved in periods do
			for _, q in saved.list do bump(name, q) end
			-- bônus do período (ex.: ovo Epic ao fechar as 3 semanais)
			local bonus = Quests[name][period] and Quests[name][period].bonus
			if bonus and not saved.bonus and #saved.list > 0 then
				local all = true
				for _, q in saved.list do all = all and q.claimed == true end
				if all then
					saved.bonus = true
					notify:FireClient(player, `All {period} quests done! (+{SeasonService.GrantReward(player, bonus)})`)
				end
			end
		end
	end
	if seasonOn then -- especiais da temporada (SeasonService já zerou se a temporada mudou)
		local special = PlayerData.Get(player, "season").special
		if PlayerData.Get(player, "season.id") == Season.id then
			for _, def in Season.special do
				special[def.id] = special[def.id] or { id = def.id, progress = 0 }
				bump("pass", special[def.id])
			end
		end
	end
end

local function snapshot(player)
	refresh(player)
	local out = { now = os.time(), seasonActive = SeasonService.Active(), pass = {}, game = {}, special = {} }
	local function row(q, period)
		local def = defs[q.id]
		return def and {
			id = q.id, text = text(def), progress = q.progress, goal = def.goal, done = q.claimed == true, period = period,
			reward = if def.xp then `{def.xp} Pass XP` else Season.rewardName(def.reward),
			resetsIn = period and Quests.resetsIn(period, out.now),
		}
	end
	for name in { pass = true, game = true } do
		for _, period in { "daily", "weekly", "monthly", "season" } do
			local saved = PlayerData.Get(player, `quests.{name}.{period}`)
			for _, q in saved and saved.list or {} do table.insert(out[name], row(q, period)) end
			local bonus = saved and Quests[name][period].bonus
			if bonus then -- linha do bônus: progresso = quantas do período já fechou
				local n = 0
				for _, q in saved.list do n += if q.claimed then 1 else 0 end
				table.insert(out[name], { id = period .. "_bonus", text = "Bonus: finish all", progress = n, goal = #saved.list,
					done = saved.bonus == true, period = period, reward = Season.rewardName(bonus), resetsIn = Quests.resetsIn(period, out.now) })
			end
		end
	end
	local special = PlayerData.Get(player, "season.id") == Season.id and PlayerData.Get(player, "season").special or {}
	for _, def in Season.special do
		table.insert(out.special, row(special[def.id] or { id = def.id, progress = 0 }))
	end
	return out
end

function M.Init(all)
	SeasonService = all.SeasonService
	local remotes = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	remotes.Name = "Remotes"
	remotes.Parent = ReplicatedStorage
	changed = Instance.new("RemoteEvent")
	changed.Name = "QuestsChanged"
	changed.Parent = remotes
	local remote = Instance.new("RemoteFunction")
	remote.Name = "Quests"
	remote.Parent = remotes
	remote.OnServerInvoke = function(player, action)
		if action ~= "get" or not PlayerData.IsLoaded(player) then return false, "busy" end
		return snapshot(player)
	end
end

function M.Start()
	notify = ReplicatedStorage.Remotes:WaitForChild("Notify")
	local minute = 0
	while true do
		task.wait(1)
		minute += 1
		for _, player in Players:GetPlayers() do
			if minute >= 60 then M.Track(player, "playMinutes", 1) end
			if dirty[player] and PlayerData.IsLoaded(player) then
				dirty[player] = nil
				changed:FireClient(player, snapshot(player))
			end
		end
		if minute >= 60 then minute = 0 end
	end
end

Players.PlayerRemoving:Connect(function(player) dirty[player] = nil end)

return M
