-- Inicia todos os controllers do client (mesmo padrão do servidor).
local controllers = {}
for _, module in script.Controllers:GetChildren() do
	controllers[module.Name] = require(module)
end
for _, c in controllers do
	if c.Init then c.Init(controllers) end
end
for _, c in controllers do
	if c.Start then task.spawn(c.Start) end
end
