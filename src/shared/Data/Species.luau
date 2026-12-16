-- DT: espécies de dragão. Nomes e números são PROVISÓRIOS (balancear depois).
-- elements: 1 = básico, 2 = híbrido (conta pros dois na sinergia e na defesa)
-- (dragões não geram ouro: ouro só vem de matar bichos)
-- troop: atributos do dragão de batalha que o ninho gera com essa espécie
return {
	fire = { name = "Fire Dragon", elements = { "fire" }, rarity = "common",
		troop = { maxHp = 100, damage = 12, xp = 2, goldOnDeath = 1 } },
	water = { name = "Water Dragon", elements = { "water" }, rarity = "common",
		troop = { maxHp = 110, damage = 10, xp = 2, goldOnDeath = 1 } },
	air = { name = "Air Dragon", elements = { "air" }, rarity = "common",
		troop = { maxHp = 90, damage = 13, xp = 2, goldOnDeath = 1 } },
	earth = { name = "Earth Dragon", elements = { "earth" }, rarity = "common",
		troop = { maxHp = 130, damage = 9, xp = 2, goldOnDeath = 1 } },

	-- híbridos
	steam = { name = "Steam Dragon", elements = { "fire", "water" }, rarity = "uncommon",
		troop = { maxHp = 140, damage = 16, xp = 4, goldOnDeath = 2 } },
	lava = { name = "Lava Dragon", elements = { "fire", "earth" }, rarity = "uncommon",
		troop = { maxHp = 160, damage = 15, xp = 4, goldOnDeath = 2 } },
	ember = { name = "Ember Dragon", elements = { "fire", "air" }, rarity = "uncommon",
		troop = { maxHp = 120, damage = 19, xp = 4, goldOnDeath = 2 } },
	storm = { name = "Storm Dragon", elements = { "water", "air" }, rarity = "uncommon",
		troop = { maxHp = 130, damage = 17, xp = 4, goldOnDeath = 2 } },
	mud = { name = "Mud Dragon", elements = { "water", "earth" }, rarity = "uncommon",
		troop = { maxHp = 170, damage = 13, xp = 4, goldOnDeath = 2 } },
	dust = { name = "Dust Dragon", elements = { "air", "earth" }, rarity = "uncommon",
		troop = { maxHp = 145, damage = 15, xp = 4, goldOnDeath = 2 } },

	-- raras (cruzamento com sorte, drop de boss)
	light = { name = "Light Dragon", elements = { "light" }, rarity = "rare",
		troop = { maxHp = 220, damage = 25, xp = 8, goldOnDeath = 5 } },
	dark = { name = "Dark Dragon", elements = { "dark" }, rarity = "rare",
		troop = { maxHp = 200, damage = 28, xp = 8, goldOnDeath = 5 } },
}
