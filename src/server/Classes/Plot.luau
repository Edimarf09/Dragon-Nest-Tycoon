-- Um plot. O 3D é feito no EDITOR, no Workspace.PlotTemplate (o plot pai, copiado pra cada
-- marcador Workspace.Plots.PlotN). Esta classe só aplica a lógica.
-- Estrutura esperada do template (pode decorar à vontade, só manter esses nomes):
--   PlotTemplate (Model, PrimaryPart = Base)
--     Base        (BasePart)       invisível: referência do plot (o chão que aparece é Visual.Terrain_Grass)
--     Checkpoint  (SpawnLocation)  onde o dono nasce/renasce
--     Balcony     (BasePart)       invisível: cilindro com o topo no piso da sacada (onFloor dos slimes)
--     MobSpawn    (BasePart)       área invisível na sacada onde os bichos do plot nascem (parte 4)
--     Base.Sign   (BillboardGui) > Label (TextLabel)  nome do dono (some quando livre)
local Plot = {}
Plot.__index = Plot

local function need(parent: Instance, name: string, class: string)
	local child = parent:FindFirstChild(name)
	assert(child and child:IsA(class), `{parent:GetFullName()} precisa de um {class} chamado "{name}"`)
	return child
end

function Plot.new(model: Model, index: number)
	local self = setmetatable({}, Plot)
	self.index = index
	self.model = model
	self.base = need(model, "Base", "BasePart")
	self.balcony = need(model, "Balcony", "BasePart") -- sacada: onde os bichos do plot nascem (MobSpawn)
	self.checkpoint = need(model, "Checkpoint", "SpawnLocation")
	self.label = need(need(self.base, "Sign", "BillboardGui"), "Label", "TextLabel")
	self.owner = nil :: Player?
	self.mobs = {} -- mobs da frente do plot: só existem com dono
	self:release()
	return self
end

function Plot:isFree(): boolean
	return self.owner == nil
end

-- Use via PlotService.Claim/Release (eles mantêm a relação 1 ↔ 1 nos dois lados).
function Plot:claim(player: Player)
	self.owner = player
	self.label.Text = player.DisplayName
	self.label.Parent.Enabled = true
	player.RespawnLocation = self.checkpoint -- só o dono renasce aqui
	-- atributos replicam pro client: qualquer um sabe de quem é cada plot e qual é o seu
	player:SetAttribute("PlotIndex", self.index)
	self.model:SetAttribute("OwnerUserId", player.UserId)
end

function Plot:release()
	local owner = self.owner
	if owner then
		owner:SetAttribute("PlotIndex", nil)
		if owner.RespawnLocation == self.checkpoint then
			owner.RespawnLocation = nil
		end
	end
	self.model:SetAttribute("OwnerUserId", nil)
	self.owner = nil
	self.label.Text = ""
	self.label.Parent.Enabled = false -- plot livre: sem letreiro
	table.clear(self.mobs) -- TODO parte 4: remover os mobs do mundo
end

return Plot
