-- Qual banco usar. Studio → dev, servidor real → prod.
-- "mock" = banco falso em memória (nada salva; bom pra testar do zero).
-- RESET: trocar o sufixo da versão (v1 → v2) começa aquele banco vazio. O antigo continua guardado.
local RunService = game:GetService("RunService")

return {
	environment = if RunService:IsStudio() then "dev" else "prod", -- "prod" | "dev" | "mock"

	stores = {
		prod = "PlayerData_prod_v1",
		dev = "PlayerData_dev_v2",
		mock = "PlayerData_mock",
	},
}
