-- DT: espécies de dragão. Nomes e números são PROVISÓRIOS (balancear depois).
-- elements: 1 = básico, 2 = híbrido (conta pros dois na sinergia e na defesa)
-- id do básico = id do elemento (fire, ghost...). rarity define de qual ovo sai (Shared.Data.Eggs);
-- híbridos (2 elementos) só saem de cruzamento, menos Legendary/Mythic (Eggs.tiers[...].anyElements).
-- (dragões não geram ouro: ouro só vem de matar bichos)
-- troop: atributos do dragão de batalha que o ninho gera com essa espécie
return {
	fire = { name = "Fire Dragon", elements = { "fire" }, rarity = "common",
		troop = { maxHp = 100, damage = 12, xp = 2, goldOnDeath = 5 } },
	water = { name = "Water Dragon", elements = { "water" }, rarity = "common",
		troop = { maxHp = 110, damage = 10, xp = 2, goldOnDeath = 5 } },
	air = { name = "Air Dragon", elements = { "air" }, rarity = "common",
		troop = { maxHp = 90, damage = 13, xp = 2, goldOnDeath = 5 } },
	earth = { name = "Earth Dragon", elements = { "earth" }, rarity = "common",
		troop = { maxHp = 130, damage = 9, xp = 2, goldOnDeath = 5 } },
	normal = { name = "Normal Dragon", elements = { "normal" }, rarity = "common",
		troop = { maxHp = 110, damage = 11, xp = 2, goldOnDeath = 5 } },
	bug = { name = "Bug Dragon", elements = { "bug" }, rarity = "common",
		troop = { maxHp = 95, damage = 12, xp = 2, goldOnDeath = 5 } },
	grass = { name = "Grass Dragon", elements = { "grass" }, rarity = "common",
		troop = { maxHp = 120, damage = 10, xp = 2, goldOnDeath = 5 } },

	-- incomuns (ovo de mini boss / anel)
	electric = { name = "Electric Dragon", elements = { "electric" }, rarity = "uncommon",
		troop = { maxHp = 120, damage = 18, xp = 4, goldOnDeath = 6 } },
	ice = { name = "Ice Dragon", elements = { "ice" }, rarity = "uncommon",
		troop = { maxHp = 130, damage = 17, xp = 4, goldOnDeath = 6 } },
	rock = { name = "Rock Dragon", elements = { "rock" }, rarity = "uncommon",
		troop = { maxHp = 180, damage = 13, xp = 4, goldOnDeath = 6 } },
	poison = { name = "Poison Dragon", elements = { "poison" }, rarity = "uncommon",
		troop = { maxHp = 140, damage = 15, xp = 4, goldOnDeath = 6 } },
	fighting = { name = "Fighting Dragon", elements = { "fighting" }, rarity = "uncommon",
		troop = { maxHp = 150, damage = 16, xp = 4, goldOnDeath = 6 } },

	-- híbridos
	steam = { name = "Steam Dragon", elements = { "fire", "water" }, rarity = "uncommon",
		troop = { maxHp = 140, damage = 16, xp = 4, goldOnDeath = 6 } },
	lava = { name = "Lava Dragon", elements = { "fire", "earth" }, rarity = "uncommon",
		troop = { maxHp = 160, damage = 15, xp = 4, goldOnDeath = 6 } },
	ember = { name = "Ember Dragon", elements = { "fire", "air" }, rarity = "uncommon",
		troop = { maxHp = 120, damage = 19, xp = 4, goldOnDeath = 6 } },
	storm = { name = "Storm Dragon", elements = { "water", "air" }, rarity = "uncommon",
		troop = { maxHp = 130, damage = 17, xp = 4, goldOnDeath = 6 } },
	mud = { name = "Mud Dragon", elements = { "water", "earth" }, rarity = "uncommon",
		troop = { maxHp = 170, damage = 13, xp = 4, goldOnDeath = 6 } },
	dust = { name = "Dust Dragon", elements = { "air", "earth" }, rarity = "uncommon",
		troop = { maxHp = 145, damage = 15, xp = 4, goldOnDeath = 6 } },

	-- raras (cruzamento com sorte, drop de boss)
	steel = { name = "Steel Dragon", elements = { "steel" }, rarity = "rare",
		troop = { maxHp = 260, damage = 20, xp = 8, goldOnDeath = 8 } },
	psychic = { name = "Psychic Dragon", elements = { "psychic" }, rarity = "rare",
		troop = { maxHp = 190, damage = 29, xp = 8, goldOnDeath = 8 } },
	ghost = { name = "Ghost Dragon", elements = { "ghost" }, rarity = "rare",
		troop = { maxHp = 200, damage = 27, xp = 8, goldOnDeath = 8 } },

	-- épicas (os "raros do cruzamento": Breeding.rarePool)
	light = { name = "Light Dragon", elements = { "light" }, rarity = "epic",
		troop = { maxHp = 240, damage = 28, xp = 10, goldOnDeath = 10 } },
	dark = { name = "Dark Dragon", elements = { "dark" }, rarity = "epic",
		troop = { maxHp = 220, damage = 31, xp = 10, goldOnDeath = 10 } },

	-- lendárias: 2 elementos, sempre com 1 Epic (escadinha: Epic + X → Legendary)
	crystal = { name = "Crystal Dragon", elements = { "light", "rock" }, rarity = "legendary",
		troop = { maxHp = 340, damage = 34, xp = 14, goldOnDeath = 12 } },
	tempest = { name = "Tempest Dragon", elements = { "light", "electric" }, rarity = "legendary",
		troop = { maxHp = 280, damage = 42, xp = 14, goldOnDeath = 12 } },
	magma = { name = "Magma Dragon", elements = { "dark", "fire" }, rarity = "legendary",
		troop = { maxHp = 320, damage = 38, xp = 14, goldOnDeath = 12 } },

	-- mítica: light + dark (escadinha: Legendary de light × Legendary de dark)
	eclipse = { name = "Eclipse Dragon", elements = { "light", "dark" }, rarity = "mythic",
		troop = { maxHp = 450, damage = 52, xp = 20, goldOnDeath = 15 } },
}
