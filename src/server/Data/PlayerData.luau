-- CRUD dos dados do player, independente do banco. Escreve na MEMÓRIA (instantâneo);
-- o ProfileStore persiste sozinho (autosave + ao sair). Caminhos com ponto: "stats.kills".
--   PlayerData.Get(player, "gold")
--   PlayerData.Set(player, "gold", 100)
--   PlayerData.Increment(player, "stats.kills", 1)
--   PlayerData.Update(player, "dragons", function(d) d[uid] = {...} return d end)
--   PlayerData.Remove(player, "breeding")
--   PlayerData.Changed(function(player, path, value) ... end)
local PlayerData = {}

local datas = {} -- [Player] = tabela de dados (Profile.Data)
local listeners = {}

-- chamados só pelo DataService
function PlayerData._bind(player: Player, data)
	datas[player] = data
end
function PlayerData._unbind(player: Player)
	datas[player] = nil
end

function PlayerData.IsLoaded(player: Player): boolean
	return datas[player] ~= nil
end

-- devolve (tabela pai, última chave) do caminho
local function resolve(player: Player, path: string)
	local node = datas[player]
	assert(node, `PlayerData: dados de {player.Name} não carregados`)
	local keys = string.split(path, ".")
	for i = 1, #keys - 1 do
		node = node[keys[i]]
		assert(type(node) == "table", `PlayerData: caminho inválido "{path}"`)
	end
	return node, keys[#keys]
end

local function fire(player, path, value)
	if typeof(player) ~= "Instance" then return end -- jogador falso do Test: não tem client pra avisar
	for _, fn in listeners do
		task.spawn(fn, player, path, value)
	end
end

function PlayerData.Get(player: Player, path: string?)
	if path == nil then return datas[player] end
	local parent, key = resolve(player, path)
	return parent[key]
end

function PlayerData.Set(player: Player, path: string, value)
	local parent, key = resolve(player, path)
	parent[key] = value
	fire(player, path, value)
end

function PlayerData.Increment(player: Player, path: string, delta: number): number
	local parent, key = resolve(player, path)
	parent[key] = (parent[key] or 0) + delta
	fire(player, path, parent[key])
	return parent[key]
end

function PlayerData.Update(player: Player, path: string, fn: (any) -> any)
	local parent, key = resolve(player, path)
	parent[key] = fn(parent[key])
	fire(player, path, parent[key])
end

function PlayerData.Remove(player: Player, path: string)
	PlayerData.Set(player, path, nil)
end

function PlayerData.Changed(fn: (Player, string, any) -> ())
	table.insert(listeners, fn)
end

return PlayerData
