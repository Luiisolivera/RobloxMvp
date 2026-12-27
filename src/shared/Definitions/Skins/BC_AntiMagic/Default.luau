--!strict
-- Apariencia predeterminada del Anulador de Magia (BC_AntiMagic).
-- Usa exclusivamente el modelo 3D R15 (BC_AntiMagicMeshData y BC_AntiMagic_AlterFormMeshData en Unión),
-- sin skin procedural/blocky de respaldo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local Default: Types.SkinDef = {
	Id = "BC_AntiMagic_Default",
	CharacterId = "BC_AntiMagic",
	Name = "Anulador de Magia (Base)",
	Rarity = "Mythic",
	IsDefault = true,
	ModelTemplateName = "BC_AntiMagic",
}

return Default
