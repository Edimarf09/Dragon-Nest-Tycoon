-- Número curto pra tela: 950, 1.2K, 34.5M, 5.6B, 7.8T. Arredonda pra baixo (nunca mostra mais do que tem).
local SUFFIX = { "K", "M", "B", "T", "Qa" }

return function(n: number): string
	local i = 0
	while n >= 1000 and i < #SUFFIX do
		n /= 1000
		i += 1
	end
	if i == 0 then return tostring(math.floor(n)) end
	return (string.format("%.1f", math.floor(n * 10 + 1e-6) / 10):gsub("%.0$", "")) .. SUFFIX[i]
end
