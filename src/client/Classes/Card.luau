-- Card de loja (pai genérico: loja premium, loja de ouro, upgrades...). Visual no editor:
-- ReplicatedStorage.UITemplates.Card (Button: Icon, NameBg.Label, Ribbon "OWNED", Dim | Price embaixo, fora do card).
--   local card = Card.new(grid, { id, name, image, price = "R$ 99", order, onClick, color?, priceColor? })
--   card:setOwned(true, "OWNED")  -- faixa vermelha diagonal, não clica
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Card = {}
Card.__index = Card

function Card.new(parent: Instance, info)
	local frame = ReplicatedStorage.UITemplates.Card:Clone()
	local self = setmetatable({ frame = frame, owned = false }, Card)
	frame.Button.Icon.Image = info.image or ""
	frame.Button.NameBg.Label.Text = info.name
	frame.Price.Text = info.price or ""
	if info.color then frame.Button.BackgroundColor3 = info.color end -- sem imagem: card na cor
	if info.priceColor then frame.Price.TextColor3 = info.priceColor end
	frame.LayoutOrder = info.order or 0
	frame.Name = info.id or "Card"
	frame.Button.Activated:Connect(function()
		if not self.owned and info.onClick then info.onClick() end
	end)
	frame.Parent = parent
	return self
end

function Card:setOwned(owned: boolean, label: string?)
	self.owned = owned
	local b = self.frame.Button
	b.Ribbon.Visible, b.Dim.Visible = owned, owned
	b.Ribbon.Label.Text = label or "OWNED"
	b.AutoButtonColor = not owned
end

function Card:destroy()
	self.frame:Destroy()
end

return Card
