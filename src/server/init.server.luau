-- Inicia todos os serviços do servidor: primeiro Init() de todos, depois Start() de todos.
local services = {}
for _, module in script.Services:GetChildren() do
	services[module.Name] = require(module)
end
for _, s in services do
	if s.Init then s.Init(services) end
end
for _, s in services do
	if s.Start then task.spawn(s.Start) end
end
