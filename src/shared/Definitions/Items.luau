--!strict
-- Catálogo de ítems comunes de temática anime comprables en la Tienda Entre Salas con Oro de la run.
-- Pueden ser adquiridos por cualquier personaje sin importar su universo.

local Types = require(script.Parent.Parent:WaitForChild("Types"))

local Items: { [string]: Types.AnimeItemDef } = {
	ODM_Gear_SNK = {
		Id = "ODM_Gear_SNK",
		Name = "Equipo de Maniobras 3D",
		AnimeInspiration = "Shingeki no Kyojin (Attack on Titan)",
		Category = "Mobility",
		Description = "Habilita un pequeño Dash direccional de gas comprimido para esquivar ataques.",
		ShopCostGold = 65,
		Cooldown = 3.2,
		StatModifiers = {
			GrantsDash = true,
			DashDistance = 22,
			WalkSpeedBonus = 2,
		},
	},

	SenzuBean_DB = {
		Id = "SenzuBean_DB",
		Name = "Semilla del Ermitaño",
		AnimeInspiration = "Dragon Ball",
		Category = "Defense",
		Description = "Restaura toda tu salud al comprarla y otorga +35 de Vida Máxima durante esta run.",
		ShopCostGold = 50,
		StatModifiers = {
			MaxHPBonus = 35,
		},
	},

	CursedFinger_JJK = {
		Id = "CursedFinger_JJK",
		Name = "Reliquia de Dedo Sellado",
		AnimeInspiration = "Jujutsu Kaisen",
		Category = "Offense",
		Description = "Aumenta el daño de todas tus habilidades en +28% durante la run.",
		ShopCostGold = 60,
		StatModifiers = {
			DamageMult = 0.28,
		},
	},

	FourLeafBookmark_BC = {
		Id = "FourLeafBookmark_BC",
		Name = "Separador de Cuatro Hojas",
		AnimeInspiration = "Black Clover",
		Category = "Utility",
		Description = "Reduce el tiempo de enfriamiento de tus habilidades en un 16%.",
		ShopCostGold = 60,
		StatModifiers = {
			CooldownReduction = 0.16,
		},
	},

	WeightedCape_DB = {
		Id = "WeightedCape_DB",
		Name = "Capa de Entrenamiento Liberada",
		AnimeInspiration = "Dragon Ball",
		Category = "Mobility",
		Description = "Te quitas el peso extra: +4 de velocidad de movimiento y -10% cooldown.",
		ShopCostGold = 55,
		StatModifiers = {
			WalkSpeedBonus = 4,
			CooldownReduction = 0.10,
		},
	},
}

return Items
