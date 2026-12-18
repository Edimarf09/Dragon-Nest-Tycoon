-- DT: tipos e tabela de vantagem. Base: tabela de tipos estilo Pokémon (sem o tipo dragão).
-- ids internos: air = voador, earth = terrestre, light = fada, dark = sombrio.
-- 2x forte, 0.5x fraco; "imune" (0x) virou 0.25x: em jogo automático a luta precisa terminar.
local S, W, I = 2, 0.5, 0.25

local Elements = {}

Elements.list = {
	"normal", "fighting", "air", "poison", "earth", "rock", "bug", "ghost", "steel",
	"fire", "water", "grass", "electric", "psychic", "ice", "dark", "light",
}

-- chart[atacante][defensor] = multiplicador (ausente = 1)
Elements.chart = {
	normal = { rock = W, ghost = I, steel = W },
	fighting = { normal = S, air = W, poison = W, rock = S, bug = W, ghost = I, steel = S, psychic = W, ice = S, dark = S, light = W },
	air = { fighting = S, rock = W, bug = S, steel = W, grass = S, electric = W },
	poison = { poison = W, earth = W, rock = W, ghost = W, steel = I, grass = S, light = S },
	earth = { air = I, poison = S, rock = S, bug = W, steel = S, fire = S, grass = W, electric = S },
	rock = { fighting = W, air = S, earth = W, bug = S, steel = W, fire = S, ice = S },
	bug = { fighting = W, air = W, poison = W, ghost = W, steel = W, fire = W, grass = S, psychic = S, dark = S, light = W },
	ghost = { normal = I, ghost = S, psychic = S, dark = W },
	steel = { rock = S, steel = W, fire = W, water = W, electric = W, ice = S, light = S },
	fire = { rock = W, bug = S, steel = S, fire = W, water = W, grass = S, ice = S },
	water = { earth = S, rock = S, fire = S, water = W, grass = W },
	grass = { air = W, poison = W, earth = S, rock = S, bug = W, steel = W, fire = W, water = S, grass = W },
	electric = { air = S, earth = I, water = S, grass = W, electric = W },
	psychic = { fighting = S, poison = S, steel = W, psychic = W, dark = I },
	ice = { air = S, earth = S, steel = W, fire = W, water = W, grass = S, ice = W },
	dark = { fighting = W, ghost = S, psychic = S, dark = W, light = W },
	light = { fighting = S, poison = W, steel = W, fire = W, dark = S },
}

Elements.colors = {
	normal = Color3.fromRGB(200, 200, 190),
	fighting = Color3.fromRGB(190, 60, 50),
	air = Color3.fromRGB(220, 245, 255),
	poison = Color3.fromRGB(160, 70, 190),
	earth = Color3.fromRGB(150, 110, 60),
	rock = Color3.fromRGB(120, 110, 100),
	bug = Color3.fromRGB(150, 190, 40),
	ghost = Color3.fromRGB(100, 80, 150),
	steel = Color3.fromRGB(170, 180, 195),
	fire = Color3.fromRGB(255, 100, 40),
	water = Color3.fromRGB(60, 140, 240),
	grass = Color3.fromRGB(70, 180, 70),
	electric = Color3.fromRGB(250, 215, 40),
	psychic = Color3.fromRGB(240, 90, 150),
	ice = Color3.fromRGB(140, 220, 230),
	dark = Color3.fromRGB(70, 50, 90),
	light = Color3.fromRGB(255, 190, 230),
}

function Elements.color(element: string?): Color3
	return Elements.colors[element] or Color3.new(1, 1, 1)
end

-- Ícones: 1 imagem com todos (assets/icons/elements_atlas.png), 6 por linha, 170 px cada, na ordem de
-- Elements.list. Quadrado; pra círculo põe UICorner no ImageLabel.
local ATLAS, TILE, PER_ROW = "rbxassetid://114752939238289", 170, 6

function Elements.icon(label: ImageLabel | ImageButton, element: string?)
	local i = element and table.find(Elements.list, element)
	label.Image = if i then ATLAS else ""
	label.BackgroundColor3 = Elements.color(element)
	if i then
		label.ImageRectOffset = Vector2.new((i - 1) % PER_ROW, (i - 1) // PER_ROW) * TILE
		label.ImageRectSize = Vector2.new(TILE, TILE)
	end
end

-- Híbrido defende com os dois elementos: os multiplicadores se multiplicam.
function Elements.multiplier(attack: string, defenders: { string }): number
	local m = 1
	local row = Elements.chart[attack] or {}
	for _, d in defenders do
		m *= row[d] or 1
	end
	return m
end

return Elements
