-- Placa na ilha rosa: só construções de breeding (incubadora, ninho de cruzamento).
-- Parte 7: aqui entra o comportamento próprio (cruzar dois dragões, chocar ovo).
local Slot = require(script.Parent.Slot)

local BreedingSlot = Slot.extend("breeding")

return BreedingSlot
