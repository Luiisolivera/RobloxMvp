--!strict
-- Apariencia predeterminada del Elegido del Viento (BC_WindSpirit).
-- Usa el modelo 3D R15 (BC_WindSpiritMeshData y Bc_WindSpirit_AlternateFormMeshData en Inmersión Espiritual).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Default: Types.SkinDef = {
	Id = "BC_WindSpirit_Default",
	CharacterId = "BC_WindSpirit",
	Name = "Elegido del Viento (Base)",
	Rarity = "Mythic",
	IsDefault = true,
	ModelTemplateName = "BC_WindSpirit",
}

return Default
