--!strict
-- Catálogo de ítems comunes de temática anime comprables al Mercader Dimensional con Oro de la run.
-- Pueden ser adquiridos por cualquier personaje sin importar su universo.
-- Propietario: Rol 2 (Combate, Héroes e Ítems Anime).

local Types = require(script.Parent.Parent:WaitForChild("Types"))

local Items: { [string]: Types.AnimeItemDef } = {
	--------------------------------------------------------------------
	-- Ítems base existentes (A–E)
	--------------------------------------------------------------------
	ODM_Gear_SNK = {
		Id = "ODM_Gear_SNK",
		Name = "Equipo de Maniobras 3D",
		AnimeInspiration = "Shingeki no Kyojin (Attack on Titan)",
		Category = "Mobility",
		Rarity = "Rare",
		Description = "Habilita un pequeño Dash direccional de gas comprimido para esquivar ataques y otorga +2 de velocidad.",
		ShopCostGold = 115,
		Cooldown = 3.2,
		UniquePerRun = true,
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
		Rarity = "Common",
		Description = "Restaura toda tu salud al comprarla y otorga +35 de Vida Máxima durante esta run.",
		ShopCostGold = 85,
		IsConsumable = true,
		StatModifiers = {
			InstantHealPercent = 1.0,
			MaxHPBonus = 35,
		},
	},

	CursedFinger_JJK = {
		Id = "CursedFinger_JJK",
		Name = "Reliquia de Dedo Sellado",
		AnimeInspiration = "Jujutsu Kaisen",
		Category = "Offense",
		Rarity = "Rare",
		Description = "Aumenta el daño de todas tus habilidades en +24% durante la run.",
		ShopCostGold = 125,
		StatModifiers = {
			DamageMult = 0.24,
		},
	},

	FourLeafBookmark_BC = {
		Id = "FourLeafBookmark_BC",
		Name = "Separador de Cuatro Hojas",
		AnimeInspiration = "Black Clover",
		Category = "Utility",
		Rarity = "Rare",
		Description = "Reduce el tiempo de enfriamiento de tus habilidades en un 16%.",
		ShopCostGold = 115,
		StatModifiers = {
			CooldownReduction = 0.16,
		},
	},

	WeightedCape_DB = {
		Id = "WeightedCape_DB",
		Name = "Capa de Entrenamiento Liberada",
		AnimeInspiration = "Dragon Ball",
		Category = "Mobility",
		Rarity = "Common",
		Description = "Te quitas el peso extra: +4 de velocidad de movimiento y -10% de cooldown.",
		ShopCostGold = 80,
		StatModifiers = {
			WalkSpeedBonus = 4,
			CooldownReduction = 0.10,
		},
	},

	--------------------------------------------------------------------
	-- Ofensiva (1–6)
	--------------------------------------------------------------------
	BlackFlashGauntlet_JJK = {
		Id = "BlackFlashGauntlet_JJK",
		Name = "Guantelete del Destello",
		AnimeInspiration = "Jujutsu Kaisen",
		Category = "Offense",
		Rarity = "Rare",
		Description = "Otorga +20% de probabilidad de golpe crítico (+65% de daño extra al activarse).",
		ShopCostGold = 120,
		StatModifiers = {
			CritChance = 0.20,
			CritDamageBonus = 0.65,
		},
	},

	ExplosiveKunai_NAR = {
		Id = "ExplosiveKunai_NAR",
		Name = "Kunai de Sello Explosivo",
		AnimeInspiration = "Naruto",
		Category = "Offense",
		Rarity = "Rare",
		Description = "20% de probabilidad en tus golpes de detonar una explosión en área que inflige daño extra a enemigos cercanos.",
		ShopCostGold = 115,
		StatModifiers = {
			ExplosiveProcChance = 0.20,
			ExplosiveRadius = 10,
			ExplosiveDamageRatio = 0.45,
		},
	},

	SpiritualBlade_BL = {
		Id = "SpiritualBlade_BL",
		Name = "Espada de Madera Espiritual",
		AnimeInspiration = "Bleach",
		Category = "Offense",
		Rarity = "Common",
		Description = "+20% de Ataque Físico y +18% de velocidad de ataque básico.",
		ShopCostGold = 90,
		StatModifiers = {
			PhysicalDamageMult = 0.20,
			AttackSpeedBonus = 0.18,
		},
	},

	ArcaneGrimoire_BC = {
		Id = "ArcaneGrimoire_BC",
		Name = "Grimorio Arcano Antiguo",
		AnimeInspiration = "Black Clover",
		Category = "Offense",
		Rarity = "Common",
		Description = "+22% de Ataque Especial (habilidades de energía/magia) y +25 de Maná Máximo.",
		ShopCostGold = 90,
		StatModifiers = {
			SpecialDamageMult = 0.22,
			MaxManaBonus = 25,
		},
	},

	CursedFang_JJK = {
		Id = "CursedFang_JJK",
		Name = "Colmillo de Bestia Maldita",
		AnimeInspiration = "Jujutsu Kaisen",
		Category = "Offense",
		Rarity = "Epic",
		Description = "Robo de vida: recuperas un 8% del daño infligido a enemigos como salud.",
		ShopCostGold = 165,
		StatModifiers = {
			LifestealPercent = 0.08,
		},
	},

	SoldierPill_NAR = {
		Id = "SoldierPill_NAR",
		Name = "Píldora de Soldado Shinobi",
		AnimeInspiration = "Naruto",
		Category = "Offense",
		Rarity = "Common",
		Description = "Consumible: durante la siguiente sala obtienes +35% de daño y +20% de velocidad de ataque.",
		ShopCostGold = 75,
		IsConsumable = true,
		StatModifiers = {
			NextRoomDamageBonus = 0.35,
			NextRoomAttackSpeedBonus = 0.20,
		},
	},

	--------------------------------------------------------------------
	-- Defensa y Supervivencia (7–11)
	--------------------------------------------------------------------
	SaiyanArmor_DB = {
		Id = "SaiyanArmor_DB",
		Name = "Armadura de Combate Saiyajin",
		AnimeInspiration = "Dragon Ball",
		Category = "Defense",
		Rarity = "Common",
		Description = "+18 de Defensa Física y +40 de Vida Máxima.",
		ShopCostGold = 95,
		StatModifiers = {
			PhysicalDefenseBonus = 18,
			MaxHPBonus = 40,
		},
	},

	BarrierTalisman_JJK = {
		Id = "BarrierTalisman_JJK",
		Name = "Talismán de Barrera Maldita",
		AnimeInspiration = "Jujutsu Kaisen",
		Category = "Defense",
		Rarity = "Rare",
		Description = "+18 de Defensa Especial y comienzas cada sala con un escudo del 20% de tu Vida Máxima.",
		ShopCostGold = 115,
		StatModifiers = {
			SpecialDefenseBonus = 18,
			RoomShieldPercent = 0.20,
		},
	},

	SubstitutionScroll_NAR = {
		Id = "SubstitutionScroll_NAR",
		Name = "Pergamino de Sustitución",
		AnimeInspiration = "Naruto",
		Category = "Defense",
		Rarity = "Rare",
		Description = "+12% de probabilidad de esquivar por completo un ataque enemigo.",
		ShopCostGold = 120,
		StatModifiers = {
			DodgeChanceBonus = 0.12,
		},
	},

	NamekAmulet_DB = {
		Id = "NamekAmulet_DB",
		Name = "Amuleto de Regeneración Namekiana",
		AnimeInspiration = "Dragon Ball",
		Category = "Defense",
		Rarity = "Common",
		Description = "Regeneras +4 HP/s de forma pasiva durante toda la run.",
		ShopCostGold = 90,
		StatModifiers = {
			HealthRegenFlat = 4,
		},
	},

	PhoenixFeather_DIM = {
		Id = "PhoenixFeather_DIM",
		Name = "Pluma de Fénix Dimensional",
		AnimeInspiration = "Multiverso",
		Category = "Defense",
		Rarity = "Epic",
		Description = "Compra única: otorga +1 Vida Extra para revivir automáticamente y +25 de Vida Máxima.",
		ShopCostGold = 260,
		UniquePerRun = true,
		StatModifiers = {
			ExtraLives = 1,
			MaxHPBonus = 25,
		},
	},

	--------------------------------------------------------------------
	-- Movilidad y Control (12–14)
	--------------------------------------------------------------------
	YellowFlashSandals_NAR = {
		Id = "YellowFlashSandals_NAR",
		Name = "Sandalias del Relámpago Amarillo",
		AnimeInspiration = "Naruto",
		Category = "Mobility",
		Rarity = "Rare",
		Description = "+5 de velocidad de movimiento y +25% de alcance si tienes Dash.",
		ShopCostGold = 105,
		StatModifiers = {
			WalkSpeedBonus = 5,
			DashDistanceBonusMult = 0.25,
		},
	},

	SpiritIceCrystal_BC = {
		Id = "SpiritIceCrystal_BC",
		Name = "Cristal de Hielo Espiritual",
		AnimeInspiration = "Black Clover / Bleach",
		Category = "Mobility",
		Rarity = "Rare",
		Description = "Tus ataques ralentizan a enemigos (-20% velocidad de movimiento y ataque durante 2 s).",
		ShopCostGold = 115,
		StatModifiers = {
			OnHitSlowPercent = 0.20,
			OnHitSlowDuration = 2.0,
		},
	},

	GravityWeight_DB = {
		Id = "GravityWeight_DB",
		Name = "Pesa de Gravedad x10",
		AnimeInspiration = "Dragon Ball",
		Category = "Offense",
		Rarity = "Epic",
		Description = "Alto riesgo: -2 de velocidad de movimiento, pero +35% de daño total y +50 de Vida Máxima.",
		ShopCostGold = 155,
		StatModifiers = {
			WalkSpeedBonus = -2,
			DamageMult = 0.35,
			MaxHPBonus = 50,
		},
	},

	--------------------------------------------------------------------
	-- Utilidad, Maná y Economía (15–18)
	--------------------------------------------------------------------
	PureManaFlask_BC = {
		Id = "PureManaFlask_BC",
		Name = "Frasco de Maná Puro",
		AnimeInspiration = "Black Clover",
		Category = "Utility",
		Rarity = "Common",
		Description = "+40% regeneración de maná y +30 Maná Máximo (si no usas maná: -12% cooldown).",
		ShopCostGold = 80,
		StatModifiers = {
			ManaRegenBonus = 0.40,
			MaxManaBonus = 30,
			NoManaCooldownFallback = 0.12,
		},
	},

	DragonRadar_DB = {
		Id = "DragonRadar_DB",
		Name = "Radar del Dragón",
		AnimeInspiration = "Dragon Ball",
		Category = "Utility",
		Rarity = "Rare",
		Description = "Los enemigos y recompensas otorgan +25% más de Oro durante el resto de la run.",
		ShopCostGold = 110,
		StatModifiers = {
			GoldRewardMult = 0.25,
		},
	},

	TrainingHeadband_NAR = {
		Id = "TrainingHeadband_NAR",
		Name = "Banda de Entrenamiento Avanzado",
		AnimeInspiration = "Naruto",
		Category = "Utility",
		Rarity = "Common",
		Description = "Obtienes +30% de experiencia (XP) adicional al derrotar enemigos y superar salas.",
		ShopCostGold = 75,
		StatModifiers = {
			XpRewardMult = 0.30,
		},
	},

	IchirakuRamen_NAR = {
		Id = "IchirakuRamen_NAR",
		Name = "Ramen de Ichiraku",
		AnimeInspiration = "Naruto",
		Category = "Utility",
		Rarity = "Common",
		Description = "Consumible: restaura al instante 65% de tu salud y 100% de tu maná.",
		ShopCostGold = 55,
		IsConsumable = true,
		StatModifiers = {
			InstantHealPercent = 0.65,
			InstantManaPercent = 1.0,
		},
	},
}

return Items
