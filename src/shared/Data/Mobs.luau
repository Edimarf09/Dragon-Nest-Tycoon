-- DT: NPCs do mapa. Números PROVISÓRIOS (Cofre: Balanceamento → "Escada de força").
-- force = quantas tropas comuns (vida 100, 12 de dano/s) o bicho vale: vida 100×F, golpe 10×F a cada 1,5 s
-- → F tropas comuns ganham, F−1 perdem. Ouro/XP sobem junto com o perigo (risco × recompensa).
local function mob(force: number, xp: number, gold: number)
	return { maxHp = 100 * force, damage = 10 * force, xp = xp, gold = gold, force = force }
end

-- Escada de renda (decisão do usuário): sacada < ilhas < mini boss < anel < (tesouro < evento) < Great Boss.
return {
	-- frente do plot: o tier sobe com o upgrade "Plot mob tier" (mais ouro, mais difícil)
	plotMob = { mob(3, 1, 25), mob(4, 2, 45), mob(5, 3, 75), mob(6.5, 5, 130), mob(8, 8, 200) },
	-- ilhas das rochas: tier pela distância do centro (1 = borda, 3 = perto do centro). Bando (BattleService.provoke)
	looseMob = { mob(6, 10, 240), mob(10, 16, 480), mob(15, 24, 900) },
	strongMob = mob(40, 100, 6000), -- anel perto do centro (somem quando o boss nasce): epic/legendary
	miniBoss = mob(30, 80, 12000), -- grupo ou 5 tropas legendary (altar solta 5 por jogador). Drop de ovo: Shared.Data.Eggs
	worldBoss = { maxHp = 40000, damage = 150, xp = 600, gold = 100000 }, -- servidor todo (dividido pelo dano)
}
