-- Conecta ao banco selecionado no DataConfig. Único lugar que sabe qual banco está em uso.
local ProfileStore = require(script.Parent.Parent.Packages.ProfileStore)
local SaveTemplate = require(script.Parent.Parent.SaveTemplate)
local DataConfig = require(script.Parent.DataConfig)

local env = DataConfig.environment
local store = ProfileStore.New(DataConfig.stores[env], SaveTemplate)

print(`[DataSource] banco: {env} ({DataConfig.stores[env]})`)

return if env == "mock" then store.Mock else store
