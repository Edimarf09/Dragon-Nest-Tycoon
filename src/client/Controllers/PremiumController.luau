-- Loja premium (Robux): passes e produtos (Shared.Data.Premium). Liga/desliga em Config.premiumShop.
-- Visual no editor: HUD.PremiumButton / PremiumPanel (Title, Tabs Passes/Boosts/Items, Grid de cards, Odds, Close)
-- e ConfirmGui.ConfirmPanel (Title, Image, Desc, Odds, Buy, Cancel), numa ScreenGui por cima. Card: Classes/Card.
-- O servidor (PremiumService) decide: compra simulada no Studio (id 0) ou "prompt" = abre a janela do Roblox.
-- O "chocar agora" fica no menu da incubadora (BuildController chama M.Buy).
local MarketplaceService = game:GetService("MarketplaceService")
local Format = require(game:GetService("ReplicatedStorage").Shared.Format)
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Premium = require(Shared.Data.Premium)
local Config = require(Shared.Config)
local Window = require(script.Parent.Parent.Classes.Window)
local Card = require(script.Parent.Parent.Classes.Card)

local player = Players.LocalPlayer
local M = {}
local ROBUX = utf8.char(0xE002) -- ícone do Robux nas fontes do Roblox ("R$" no Brasil = reais)

-- preço que o Roblox cobra DESTE jogador (preço regional: muda por país e periodicamente).
-- Lido no client (GetProductInfoAsync, PriceInRobux), como a doc de Regional Pricing manda. Guardado na sessão.
-- id 0 (ainda não criado) ou falha = preço padrão da tabela.
local prices = {} -- [chave] = Robux
local priceChanged = Instance.new("BindableEvent")
M.PriceChanged = priceChanged.Event
local function def(key) return Premium.passes[key] or Premium.products[key] end
function M.Price(key: string): number
	return prices[key] or def(key).robux
end
function M.PriceText(key: string): string
	return ROBUX .. " " .. M.Price(key)
end
local function loadPrices()
	for _, list in { Premium.passes, Premium.products } do
		for key, d in list do
			if d.id ~= 0 then
				task.spawn(function()
					local ok, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, d.id, Enum.InfoType.Product)
					if ok and info and info.PriceInRobux then
						prices[key] = info.PriceInRobux
						priceChanged:Fire(key)
					end
				end)
			end
		end
	end
end
local controllers
local remote, panel, refresh

-- compra: true = entregue (simulado), "prompt" = Roblox abre a janela, false+erro = recusado
function M.Buy(key: string, arg: string?): (boolean, string?)
	local result, err = remote:InvokeServer("buy", key, arg)
	if result == "prompt" then
		MarketplaceService:PromptProductPurchase(player, (Premium.passes[key] or Premium.products[key]).id)
		return true
	end
	if refresh and panel.Visible then refresh() end
	return result == true, err
end

-- baixa os ícones da loja em segundo plano ao entrar (abrir a loja não espera o download de cada card).
-- PreloadAsync com o id solto ("rbxassetid://") falha pra imagem: precisa de um ImageLabel com ela.
local function preloadIcons()
	local list = {}
	for _, t in { Premium.passes, Premium.products, require(Shared.Data.Eggs).tiers } do
		for _, d in t do
			if d.image then
				local l = Instance.new("ImageLabel")
				l.Image = d.image
				table.insert(list, l)
			end
		end
	end
	game:GetService("ContentProvider"):PreloadAsync(list)
end

function M.Init(all)
	controllers = all
	task.spawn(loadPrices)
	task.spawn(preloadIcons)
end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge)
	if not Config.premiumShop then return end -- o botão nem aparece (HudController)
	remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Premium")
	task.spawn(function() -- país que proíbe sorte paga: outras telas escondem a compra (o servidor recusa de qualquer jeito)
		local s = remote:InvokeServer("get")
		M.restricted = typeof(s) ~= "table" or s.restricted
	end)
	panel = hud.PremiumPanel
	local window = Window.new(panel)
	local confirm = player.PlayerGui:WaitForChild("ConfirmGui").ConfirmPanel -- tela própria, por cima de tudo
	confirm.Active = true -- segura o clique (não vaza pra lista atrás, ex.: menu do cruzamento)
	local confirmWindow = Window.new(confirm)
	local tab, state, cards = "Passes", nil, {}

	-- janela de confirmação: descrição completa (+ chances se for aleatório) → só então compra
	local pending
	local function ask(key, def)
		pending = key
		confirm.Title.Text = def.name
		confirm.Image.Visible = true
		confirm.Image.Image = def.image or ""
		confirm.Desc.Text = (def.desc or "") .. (if def.goldMinutes
			then "\nYou get: " .. Format((player:GetAttribute("GoldPackRate") or 0) * def.goldMinutes) .. " gold" else "")
		confirm.Odds.Text = if def.egg then controllers.ShopController.OddsText(def.egg) .. "\n" .. controllers.ShopController.TraitsText()
			elseif def.eggPick == "boosted" then "Species: the element you choose (100%)\n" .. controllers.ShopController.TraitsText(true)
			else ""
		confirm.Odds.Visible = confirm.Odds.Text ~= ""
		confirm.Buy.Text = "BUY  " .. M.PriceText(key)
		confirmWindow:open()
	end
	-- pergunta genérica (ex.: tirar dragão do ninho pra cruzar): mesma janela, sem imagem nem preço
	function M.Ask(title: string, text: string, yes: string, onYes: () -> ())
		pending = onYes
		confirm.Title.Text = title
		confirm.Image.Visible = false
		confirm.Desc.Text = text
		confirm.Odds.Visible = false
		confirm.Buy.Text = yes
		confirmWindow:open()
	end
	confirm.Buy.Activated:Connect(function()
		confirmWindow:close()
		if type(pending) == "function" then pending() return end
		local ok, err = M.Buy(pending)
		if not ok then panel.Title.Text = err or "Error" task.delay(1.5, function() panel.Title.Text = "PREMIUM" end) end
	end)
	confirm.Cancel.Activated:Connect(function() confirmWindow:close() end)

	-- passe já tem, ou pacote com alguma parte que já tem → faixa OWNED
	local function owned(key)
		local def = Premium.passes[key]
		if not def then return false end
		if state.owned[key] then return true end
		for _, part in def.includes or {} do
			if state.owned[part] then return true end
		end
		return false
	end

	refresh = function()
		state = remote:InvokeServer("get")
		if typeof(state) ~= "table" then return end
		for _, c in cards do c:destroy() end
		cards = {}
		for _, b in panel.Tabs:GetChildren() do
			if b:IsA("GuiButton") then b.BackgroundTransparency = if b.Name == tab then 0 else 0.6 end
		end
		local function add(key, def)
			if Premium.tab(key) ~= tab or not def.order then return end
			if state.restricted and (def.randomItem or def.paidCurrency) then return end -- país que proíbe
			if def.id == 0 and not game:GetService("RunService"):IsStudio() then return end -- ainda sem produto no Roblox
			local card = Card.new(panel.Grid, { id = key, name = def.name, image = def.image, price = M.PriceText(key), order = def.order * 10,
				onClick = function() ask(key, def) end })
			card:setOwned(owned(key))
			table.insert(cards, card)
		end
		for key, def in Premium.passes do add(key, def) end
		for key, def in Premium.products do add(key, def) end
		panel.Odds.Text = if tab == "Items" and not state.restricted then "Odds are shown before every egg purchase." else ""
	end
	for _, b in panel.Tabs:GetChildren() do
		if b:IsA("GuiButton") then b.Activated:Connect(function() tab = b.Name refresh() end) end
	end
	-- bancada à esquerda do plot (ProximityPrompt "RobuxShop"); afastou = fecha
	ProximityPromptService.PromptTriggered:Connect(function(prompt) if prompt.Name == "RobuxShop" then window:open() refresh() end end)
	ProximityPromptService.PromptHidden:Connect(function(prompt) if prompt.Name == "RobuxShop" then window:close() end end)
	panel.Close.Activated:Connect(function() window:close() end)
	-- preço regional chegou do Roblox: redesenha (vários chegam juntos → 1 redesenho)
	local pending = false
	M.PriceChanged:Connect(function()
		if pending or not panel.Visible then return end
		pending = true
		task.defer(function() pending = false refresh() end)
	end)
	-- compra de verdade terminou: atualiza (permanentes "Owned"; o recibo chega no servidor logo depois)
	MarketplaceService.PromptProductPurchaseFinished:Connect(function(_, _, bought)
		if bought and panel.Visible then task.wait(1) refresh() end
	end)
end

return M
