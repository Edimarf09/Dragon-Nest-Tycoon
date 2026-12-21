-- DT: todas as regras numéricas decididas no design (ver Cofre → Design.md).
return {
	partyMax = 4,

	-- bônus social
	friendGoldBonus = 0.05, -- por amigo do Roblox na sala
	partyGoldBonus = 0.01, -- por membro da party

	-- ouro roubado dos mobs da frente do plot
	invaderShareBase = 0.75, -- níveis parecidos: 75% invasor / 25% dono
	invaderShareMin = 0.50, -- invasor muito mais alto → 50/50
	invaderLevelGap = 50, -- diferença de nível que já chega no mínimo

	-- XP de mob de outro player
	invaderXpShare = 0.75,
	ownerXpShare = 0.25,

	-- ataque a um jogador (botão ATTACK)
	attackDuration = 60, -- s que as tropas ficam mirando o alvo
	attackCooldown = 300, -- s até poder atacar de novo
	attackSameTargetCooldown = 600, -- s até poder atacar a MESMA pessoa
	newbieProtection = 1200, -- s no servidor sem poder ser atacado (cai se o novato atacar alguém)

	offlineShare = 0.3, -- ganho offline = 30% da renda de quem está jogando

	-- bosses
	worldBossMinutes = 15, -- ouro: até N min da renda de cada um; cheio pra quem fez a parte justa do dano (1/participantes)
	worldBossInterval = 1200, -- s (20 min) desde a morte do boss anterior
	ringMobs = 12, -- bichos no anel (os 2 elementos do próximo boss)
	ringRespawn = { 20, 40 }, -- s pra um bicho do anel voltar
	worldBossStay = 600, -- s: ninguém matou em 10 min → vai embora sem drop
	miniBossRespawn = { 300, 420 }, -- s (5–7 min)
	mobIslandRespawn = { 60, 120 }, -- s: rocha dos mobs soltos volta depois que todos morrem
	mobIslandCount = 3, -- mobs por rocha
	treasureEnabled = false, -- ilha tesouro (e a de evento) entram com a temporada, depois do jogo base
	treasureInterval = 600, -- s: a cada 10 min nasce uma ilha tesouro num setor aleatório
	treasureMultiplier = 2, -- bichos da ilha tesouro dão o dobro de XP e ouro
	treasureMobCount = 4,

	-- ilha
}
