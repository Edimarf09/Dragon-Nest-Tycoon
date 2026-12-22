-- Passe da temporada + quests. Só espelha: o servidor (SeasonService/QuestService) manda o estado.
-- Visual no editor:
--   HUD.PassButton / PassPanel (Title, Info, BuyPremium, Tabs Rewards/Quests/Skins, Grid 3 colunas, List, Close)
--   PlotTemplate.Bench QuestBoard (ProximityPrompt) / HUD.QuestsPanel (Title, Info, List, Close) = quests do JOGO (separadas das do passe)
--   ReplicatedStorage.UITemplates.QuestRow (Label, Reward, Bar.Fill, Bar.Count)
-- Rewards: cada linha = [Tier n] [grátis] [premium]. Pego = faixa ✓; premium sem comprar = LOCKED.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Season = require(Shared.Data.Season)
local Premium = require(Shared.Data.Premium)
local Eggs = require(Shared.Data.Eggs)
local Config = require(Shared.Config)
local Window = require(script.Parent.Parent.Classes.Window)
local Card = require(script.Parent.Parent.Classes.Card)

local COIN = "rbxassetid://116663525005896"
local SKIN_COLOR = Color3.fromRGB(200, 80, 30)
local GOLD = Color3.fromRGB(255, 214, 80)

local player = Players.LocalPlayer
local M = {}
local controllers

function M.Init(all)
	controllers = all
end

local function duration(s)
	if s >= 86400 then return `{s // 86400}d {s % 86400 // 3600}h` end
	return `{s // 3600}h {s % 3600 // 60}m`
end

-- card de uma recompensa (imagem do item, ou cor do ovo/skin)
local function rewardCard(parent, r, id, order, price, priceColor)
	local info = { id = id, name = Season.rewardName(r), order = order, price = price, priceColor = priceColor }
	if r.goldMinutes then info.image = COIN
	elseif r.item then info.image = Premium.products[r.item].image
	elseif r.egg then info.image = Eggs.tiers[r.egg].image
	elseif r.skin then info.color = SKIN_COLOR end
	return Card.new(parent, info)
end

local function questRow(list, q, order)
	local row = ReplicatedStorage.UITemplates.QuestRow:Clone()
	row.Label.Text = (if q.done then "✓ " else "") .. q.text
	row.Reward.Text = q.reward
	row.Bar.Fill.Size = UDim2.fromScale(q.progress / q.goal, 1)
	row.Bar.Count.Text = if q.done then "DONE" else `{q.progress}/{q.goal}`
	row.BackgroundTransparency = if q.done then 0.5 else 0
	row.LayoutOrder = order
	row.Parent = list
end

local function header(list, text, order)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, -8, 0, 22)
	l.Font = Enum.Font.FredokaOne
	l.TextSize = 15
	l.TextColor3 = GOLD
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.Text = text
	l.LayoutOrder = order
	l.Parent = list
end

-- lista em seções: { {"DAILY", rows, "daily"}, ... } (cabeçalho só se a seção tiver quest)
local function sections(list, specs)
	local order = 0
	for _, spec in specs do
		local title, rows, period = spec[1], spec[2], spec[3]
		local any = false
		for _, q in rows do
			if q.period == period then
				if not any then
					order += 1
					header(list, title .. (if q.resetsIn then " · resets in " .. duration(q.resetsIn) else ""), order)
					any = true
				end
				order += 1
				questRow(list, q, order)
			end
		end
	end
end

local function clear(frame)
	for _, c in frame:GetChildren() do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge)
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	local seasonRemote, questsRemote = remotes:WaitForChild("Season"), remotes:WaitForChild("Quests")
	local pass, questsPanel = hud.PassPanel, hud.QuestsPanel
	local passWindow, questsWindow = Window.new(pass), Window.new(questsPanel)
	local tab = "Rewards"
	local season, quests -- último estado do servidor

	local function drawPass()
		if not (season and quests) or not pass.Visible then return end
		local s = season.season
		local tier = Season.tierOf(s.xp)
		local left = Season.endsAt - season.now
		pass.Title.Text = string.upper(Season.name)
		pass.Info.Text = (if quests.seasonActive then `Ends in {duration(math.max(0, left))}` else "Season over")
			.. `\nTier {tier}/{#Season.tiers} · {if tier >= #Season.tiers then "MAX" else `{s.xp % Season.tierXp}/{Season.tierXp} XP`}`
			.. (if season.premium then " · PREMIUM ✓" else "")
		pass.BuyPremium.Visible = Config.premiumShop and not season.premium and quests.seasonActive
		pass.BuyPremium.Text = "GET PREMIUM  " .. controllers.PremiumController.PriceText(Season.productKey)
		for _, b in pass.Tabs:GetChildren() do
			if b:IsA("GuiButton") then b.BackgroundTransparency = if b.Name == tab then 0 else 0.6 end
		end
		pass.Grid.Visible, pass.List.Visible = tab ~= "Quests", tab == "Quests"
		clear(pass.Grid)
		clear(pass.List)
		if tab == "Rewards" then
			for t, row in Season.tiers do
				local reached = t <= tier
				local label = Card.new(pass.Grid, { id = "t" .. t, name = "Tier " .. t, order = t * 3,
					color = if reached then Color3.fromRGB(60, 150, 70) else Color3.fromRGB(60, 60, 70) })
				label.frame.Button.AutoButtonColor = false
				if row.free then
					rewardCard(pass.Grid, row.free, "f" .. t, t * 3 + 1, "FREE", Color3.new(1, 1, 1)):setOwned(t <= s.tier, "CLAIMED")
				else
					Card.new(pass.Grid, { id = "f" .. t, name = "—", order = t * 3 + 1, color = Color3.fromRGB(40, 40, 48) })
				end
				local p = rewardCard(pass.Grid, row.premium, "p" .. t, t * 3 + 2, "PREMIUM", GOLD)
				if t <= s.premiumTier then p:setOwned(true, "CLAIMED") elseif not season.premium then p:setOwned(true, "LOCKED") end
			end
		elseif tab == "Quests" then
			if not quests.seasonActive then header(pass.List, "Season over", 0) return end
			sections(pass.List, { { "DAILY", quests.pass, "daily" }, { "WEEKLY", quests.pass, "weekly" },
				{ "MONTHLY", quests.pass, "monthly" }, { "SEASON", quests.special, nil } })
		else -- Skins: as exclusivas da temporada (só dá pra ganhar no passe)
			local ids = {}
			for id in Season.skins do table.insert(ids, id) end
			table.sort(ids)
			for i, id in ids do
				local skin = Season.skins[id]
				local has = season.cosmetics.owned[id]
				local on = season.cosmetics.equipped[skin.kind] == id
				local card = Card.new(pass.Grid, { id = id, name = `{skin.name} ({skin.kind})`, order = i, color = skin.color or SKIN_COLOR,
					price = if not has then "" elseif on then "EQUIPPED" else "EQUIP",
					priceColor = if on then GOLD else Color3.new(1, 1, 1),
					onClick = function()
						seasonRemote:InvokeServer(if on then "unequip" else "equip", if on then skin.kind else id)
					end })
				if not has then card:setOwned(true, "LOCKED") end
			end
		end
	end

	local function drawQuests()
		if not quests or not questsPanel.Visible then return end
		clear(questsPanel.List)
		questsPanel.Info.Text = "Quests give gold and eggs. Gold · 5 min = what you earn in 5 minutes"
		sections(questsPanel.List, { { "DAILY", quests.game, "daily" }, { "WEEKLY", quests.game, "weekly" },
			{ "SEASON", quests.game, "season" } })
	end

	local function fetch()
		local s, q = seasonRemote:InvokeServer("get"), questsRemote:InvokeServer("get")
		if typeof(s) == "table" then season = s end
		if typeof(q) == "table" then quests = q end
		drawPass()
		drawQuests()
	end
	remotes:WaitForChild("SeasonChanged").OnClientEvent:Connect(function(s) season = s drawPass() end)
	remotes:WaitForChild("QuestsChanged").OnClientEvent:Connect(function(q) quests = q drawPass() drawQuests() end)

	for _, b in pass.Tabs:GetChildren() do
		if b:IsA("GuiButton") then
			b.Activated:Connect(function() tab = b.Name drawPass() end)
		end
	end
	pass.BuyPremium.Activated:Connect(function()
		local ok, err = controllers.PremiumController.Buy(Season.productKey)
		if not ok then pass.Info.Text = err or "Error" end
	end)
	-- bancada à esquerda do plot (ProximityPrompt "PassBench"); afastou = fecha
	ProximityPromptService.PromptTriggered:Connect(function(prompt) if prompt.Name == "PassBench" then passWindow:open() fetch() end end)
	ProximityPromptService.PromptHidden:Connect(function(prompt) if prompt.Name == "PassBench" then passWindow:close() end end)
	-- balcão QUESTS da bancada do plot (ProximityPrompt "QuestBoard"); afastou = fecha
	ProximityPromptService.PromptTriggered:Connect(function(prompt) if prompt.Name == "QuestBoard" then questsWindow:open() fetch() end end)
	ProximityPromptService.PromptHidden:Connect(function(prompt) if prompt.Name == "QuestBoard" then questsWindow:close() end end)
	pass.Close.Activated:Connect(function() passWindow:close() end)
	questsPanel.Close.Activated:Connect(function() questsWindow:close() end)
end

return M
