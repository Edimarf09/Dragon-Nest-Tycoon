-- Loja premium (Robux): passes e produtos (Shared.Data.Premium). Por enquanto só no Studio (Config.premiumShop).
-- Visual no editor: HUD.PremiumButton / PremiumPanel (Title, List.ItemTemplate, Odds, Close).
-- O servidor (PremiumService) decide: compra simulada no Studio (id 0) ou "prompt" = abre a janela do Roblox.
-- O "chocar agora" fica no menu da incubadora (BuildController chama M.Buy).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Premium = require(Shared.Data.Premium)
local Config = require(Shared.Config)
local Window = require(script.Parent.Parent.Classes.Window)

local player = Players.LocalPlayer
local M = {}
local controllers
local remote, panel, refresh

-- compra: true = entregue (simulado), "prompt" = Roblox abre a janela, false+erro = recusado
function M.Buy(key: string, arg: string?): (boolean, string?)
	local result, err = remote:InvokeServer("buy", key, arg)
	if result == "prompt" then
		local pass = Premium.passes[key]
		if pass then
			MarketplaceService:PromptGamePassPurchase(player, pass.id)
		else
			MarketplaceService:PromptProductPurchase(player, Premium.products[key].id)
		end
		return true
	end
	if refresh and panel.Visible then refresh() end
	return result == true, err
end

function M.Init(all)
	controllers = all
end

function M.Start()
	local hud = player:WaitForChild("PlayerGui"):WaitForChild("HUD", math.huge)
	if not Config.premiumShop then return end -- o botão nem aparece (HudController)
	remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Premium")
	panel = hud.PremiumPanel
	local window = Window.new(panel)
	local template = panel.List.ItemTemplate

	refresh = function()
		for _, c in panel.List:GetChildren() do
			if c.Name == "Row" then c:Destroy() end
		end
		local state = remote:InvokeServer("get")
		if typeof(state) ~= "table" then return end
		local function row(key, def, right)
			local item = template:Clone()
			item.Name = "Row"
			item.LayoutOrder = def.order
			item.Color.BackgroundColor3 = Color3.fromRGB(80, 200, 255)
			item.ItemName.Text = def.name
			item.Where.Text = right
			item.Visible = true
			item.Activated:Connect(function()
				local ok, err = M.Buy(key)
				if not ok then panel.Title.Text = err or "Error" task.delay(1.5, function() panel.Title.Text = "PREMIUM" end) end
			end)
			item.Parent = panel.List
		end
		for key, def in Premium.passes do
			row(key, def, if state.owned[key] then "Owned" else "R$ " .. def.robux)
		end
		for key, def in Premium.products do
			if def.order and not (state.restricted and (def.randomItem or def.paidCurrency)) then
				row(key, def, "R$ " .. def.robux)
			end
		end
		-- chances do ovo pago (só se ele aparece)
		panel.Odds.Text = if state.restricted then "" else controllers.ShopController.OddsText("rare") .. "\n" .. controllers.ShopController.TraitsText()
	end
	hud.PremiumButton.Activated:Connect(function()
		if window:toggle() then refresh() end
	end)
	panel.Close.Activated:Connect(function() window:close() end)
	-- compra de verdade terminou: atualiza (passes "Owned")
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function()
		if panel.Visible then task.wait(0.5) refresh() end
	end)
end

return M
