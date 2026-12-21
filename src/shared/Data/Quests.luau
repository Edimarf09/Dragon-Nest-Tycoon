-- DT: quests. Dois sistemas SEPARADOS que usam o mesmo motor (QuestService):
--   pass = quests do Passe → dão XP do passe (diárias, semanais, mensais + especiais da Season em Shared.Data.Season)
--   game = quests do jogo → dão ouro/ovo (diárias, semanais, da temporada), pra quem não liga pro passe também ter objetivo
-- bonus = recompensa extra ao completar TODAS as quests do período (1× por período)
-- stat = o que conta: kills | bossKills | hatches | goldEarned | builds | playMinutes
-- Cada período sorteia `pick` modelos do pool (sem repetir). Números PROVISÓRIOS (balanceamento).
local Quests = {}

Quests.pass = {
	daily = { pick = 3, pool = {
		{ id = "pd_kills", text = "Defeat %d monsters", stat = "kills", goal = 150, xp = 100 },
		{ id = "pd_gold", text = "Earn %d gold", stat = "goldEarned", goal = 5000, xp = 100 },
		{ id = "pd_hatch", text = "Hatch %d eggs", stat = "hatches", goal = 2, xp = 100 },
		{ id = "pd_play", text = "Play %d minutes", stat = "playMinutes", goal = 20, xp = 100 },
		{ id = "pd_build", text = "Build %d buildings", stat = "builds", goal = 1, xp = 100 },
	} },
	weekly = { pick = 3, pool = {
		{ id = "pw_kills", text = "Defeat %d monsters", stat = "kills", goal = 1500, xp = 400 },
		{ id = "pw_boss", text = "Fight %d World Bosses", stat = "bossKills", goal = 3, xp = 400 },
		{ id = "pw_hatch", text = "Hatch %d eggs", stat = "hatches", goal = 12, xp = 400 },
		{ id = "pw_gold", text = "Earn %d gold", stat = "goldEarned", goal = 60000, xp = 400 },
		{ id = "pw_play", text = "Play %d minutes", stat = "playMinutes", goal = 180, xp = 400 },
	} },
	monthly = { pick = 2, pool = {
		{ id = "pm_kills", text = "Defeat %d monsters", stat = "kills", goal = 8000, xp = 1500 },
		{ id = "pm_boss", text = "Fight %d World Bosses", stat = "bossKills", goal = 15, xp = 1500 },
		{ id = "pm_hatch", text = "Hatch %d eggs", stat = "hatches", goal = 50, xp = 1500 },
		{ id = "pm_gold", text = "Earn %d gold", stat = "goldEarned", goal = 400000, xp = 1500 },
	} },
}

-- reward = recompensa igual à do Passe (Season.rewardName): { goldMinutes } | { egg } | { item }
Quests.game = {
	daily = { pick = 3, pool = {
		{ id = "gd_kills", text = "Defeat %d monsters", stat = "kills", goal = 100, reward = { goldMinutes = 5 } },
		{ id = "gd_gold", text = "Earn %d gold", stat = "goldEarned", goal = 3000, reward = { goldMinutes = 5 } },
		{ id = "gd_hatch", text = "Hatch %d egg", stat = "hatches", goal = 1, reward = { egg = "common" } },
		{ id = "gd_play", text = "Play %d minutes", stat = "playMinutes", goal = 15, reward = { goldMinutes = 5 } },
		{ id = "gd_boss", text = "Fight %d World Boss", stat = "bossKills", goal = 1, reward = { egg = "uncommon" } },
		{ id = "gd_build", text = "Build %d building", stat = "builds", goal = 1, reward = { goldMinutes = 5 } },
		{ id = "gd_boss2", text = "Fight %d World Bosses", stat = "bossKills", goal = 2, reward = { egg = "rare" } },
	} },
	weekly = { pick = 3, bonus = { item = "luckyBreed" }, pool = { -- bônus = Lucky Bond (Epic ficou raro de novo)
		{ id = "gw_kills", text = "Defeat %d monsters", stat = "kills", goal = 1200, reward = { goldMinutes = 30 } },
		{ id = "gw_boss", text = "Fight %d World Bosses", stat = "bossKills", goal = 3, reward = { egg = "rare" } },
		{ id = "gw_hatch", text = "Hatch %d eggs", stat = "hatches", goal = 10, reward = { egg = "uncommon" } },
		{ id = "gw_gold", text = "Earn %d gold", stat = "goldEarned", goal = 50000, reward = { goldMinutes = 30 } },
		{ id = "gw_play", text = "Play %d minutes", stat = "playMinutes", goal = 150, reward = { egg = "rare" } },
	} },
	-- "temporada" do jogo: 1× por Season.id (vale com ou sem passe)
	season = { pick = 2, pool = {
		{ id = "gs_boss", text = "Fight %d World Bosses", stat = "bossKills", goal = 25, reward = { egg = "legendary" } },
		{ id = "gs_kills", text = "Defeat %d monsters", stat = "kills", goal = 15000, reward = { egg = "epic" } },
	} },
}

-- chave do período atual (muda = sorteia de novo). UTC: diário 00:00, semanal segunda 00:00, mensal dia 1.
function Quests.periodKey(period: string, now: number): string
	if period == "daily" then return os.date("!%Y-%m-%d", now) end
	if period == "weekly" then return "w" .. (now - 345600) // 604800 end -- 345600 = 1970-01-05 (segunda)
	if period == "season" then return "s" .. require(script.Parent.Season).id end
	return os.date("!%Y-%m", now)
end

-- segundos até o próximo período
function Quests.resetsIn(period: string, now: number): number
	if period == "daily" then return 86400 - now % 86400 end
	if period == "weekly" then return 604800 - (now - 345600) % 604800 end
	if period == "season" then return math.max(0, require(script.Parent.Season).endsAt - now) end
	local t = os.date("!*t", now)
	local nextMonth = DateTime.fromUniversalTime(t.year + (if t.month == 12 then 1 else 0), t.month % 12 + 1, 1)
	return nextMonth.UnixTimestamp - now
end

return Quests
