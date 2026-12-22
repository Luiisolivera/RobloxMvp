--!strict
-- Configuración oficial del Modo Roguelike de 10 salas para SalvandoDimensiones.
-- Estructura: 4 salas de combate normal, 3 tiendas, 2 minijefes y 1 jefe final.
-- Define las 4 dificultades, estructura de salas, tiempos límite, Dominio de Sala,
-- sistema de vidas, auras de élites/jefes y economía regulada de Oro y Tiendas.

export type DifficultyId = "Normal" | "Hard" | "Chaos" | "BrokenDimension"
export type RoomType = "Combat" | "Shop" | "MiniBoss" | "FinalBoss"
export type MasteryRank = "C" | "B" | "A" | "S"
export type TimeoutPenaltyMode = "Frenzy" | "FrenzyNoHighRank" | "Drain" | "LoseLifeAndDrain"

export type EnemyComposition = {
	TotalPerPlayer: number,
	MeleeTank: number,
	MeleeDps: number,
	RangedPhysical: number,
	RangedMagic: number,
}

export type GoldDominanceBonus = {
	C: number,
	B: number,
	A: number,
	S: number,
}

export type RoomDef = {
	Index: number,
	Name: string,
	Type: RoomType,
	TimeLimitSeconds: number,
	TargetMasteryPoints: number,
	BaseGoldReward: number,
	DominanceGoldBonus: GoldDominanceBonus,
	SideMissionGoldBonus: number,
	SideMissionEligible: boolean,
	GuaranteedElites: number,
	Composition: EnemyComposition?,
	ShopTier: number?,
	BossSpawnEveryHpPercent: number?,
	BossPhaseThresholds: { number }?,
	BossBattleAuraAtPercent: number?,
}

export type DifficultyDef = {
	Id: DifficultyId,
	DisplayName: string,
	Subtitle: string,
	Order: number,
	StartingLives: number,
	MaxLives: number,
	EnemyHealthMult: number,
	EnemyDamageMult: number,
	SideMissionChanceEarly: number,
	EliteAuraCountRoom5: number,
	EliteAuraCountRoom6: number,
	Shop1NegativeEffectChance: number,
	Shop2NegativeEffectChance: number,
	Shop2LegendaryChance: number,
	TimeoutPenalty: TimeoutPenaltyMode,
	TimeoutFrenzyMult: number,
	TimeoutDrainPercentPerSec: number,
	FragmentRewardMult: number,
}

export type ShopTierDef = {
	Tier: number,
	Name: string,
	CoopTimerSeconds: number,
	CommonPrice: number,
	RarePrice: number,
	EpicPrice: number,
	LegendaryPrice: number?,
	CorruptedDiscountRatio: number,
	LifePrice: number,
	MaxLifePurchasesPerPlayer: number,
	BloodPactLifePrice: number,
	CoopRescuePrice: number,
	RerollPrice: number,
	MaxRerolls: number,
}

export type EliteAuraDef = {
	Id: string,
	DisplayName: string,
	Description: string,
	Radius: number,
	Color: Color3,
}

local RoguelikeConfig = {}

--------------------------------------------------------------------
-- Constantes globales de rendimiento, vidas y anti-farm
--------------------------------------------------------------------
RoguelikeConfig.TotalRooms = 10
RoguelikeConfig.MaxSimultaneousEnemies = 12
RoguelikeConfig.MinBossAddSpawnCooldown = 4.5
RoguelikeConfig.BossAddsGrantGoldOrPoints = false -- Regla anti-farm

RoguelikeConfig.Lives = {
	RespawnDelaySeconds = 1.5,
	RespawnInvulnerabilitySeconds = 2.5,
	RespawnHealthRatio = 0.85,
	RespawnKnockbackRadius = 14,
	CoopAutoReviveOnMiniBossClear = true,
	BloodPactCurses = {
		{ Id = "CurseMaxHP", Description = "-12% Vida Máxima por el resto de la run", MaxHpMult = -0.12 },
		{ Id = "CurseDamage", Description = "-10% Daño total por el resto de la run", DamageMult = -0.10 },
	},
}

--------------------------------------------------------------------
-- Las 4 Dificultades oficiales
--------------------------------------------------------------------
RoguelikeConfig.Difficulties = {
	Normal = {
		Id = "Normal",
		DisplayName = "Normal",
		Subtitle = "Grieta Estable",
		Order = 1,
		StartingLives = 3,
		MaxLives = 4,
		EnemyHealthMult = 1.0,
		EnemyDamageMult = 1.0,
		SideMissionChanceEarly = 0.15,
		EliteAuraCountRoom5 = 0,
		EliteAuraCountRoom6 = 1,
		Shop1NegativeEffectChance = 0.0,
		Shop2NegativeEffectChance = 0.15,
		Shop2LegendaryChance = 0.20,
		TimeoutPenalty = "Frenzy",
		TimeoutFrenzyMult = 1.15,
		TimeoutDrainPercentPerSec = 0.0,
		FragmentRewardMult = 1.0,
	},

	Hard = {
		Id = "Hard",
		DisplayName = "Difícil",
		Subtitle = "Fractura Activa",
		Order = 2,
		StartingLives = 2,
		MaxLives = 3,
		EnemyHealthMult = 1.30,
		EnemyDamageMult = 1.20,
		SideMissionChanceEarly = 0.30,
		EliteAuraCountRoom5 = 1,
		EliteAuraCountRoom6 = 1,
		Shop1NegativeEffectChance = 0.25,
		Shop2NegativeEffectChance = 0.45,
		Shop2LegendaryChance = 0.40,
		TimeoutPenalty = "FrenzyNoHighRank",
		TimeoutFrenzyMult = 1.25,
		TimeoutDrainPercentPerSec = 0.0,
		FragmentRewardMult = 1.4,
	},

	Chaos = {
		Id = "Chaos",
		DisplayName = "Caos",
		Subtitle = "Colapso Multiversal",
		Order = 3,
		StartingLives = 2,
		MaxLives = 3,
		EnemyHealthMult = 1.65,
		EnemyDamageMult = 1.45,
		SideMissionChanceEarly = 0.50,
		EliteAuraCountRoom5 = 1,
		EliteAuraCountRoom6 = 2,
		Shop1NegativeEffectChance = 0.45,
		Shop2NegativeEffectChance = 0.70,
		Shop2LegendaryChance = 0.65,
		TimeoutPenalty = "Drain",
		TimeoutFrenzyMult = 1.30,
		TimeoutDrainPercentPerSec = 0.03,
		FragmentRewardMult = 1.9,
	},

	BrokenDimension = {
		Id = "BrokenDimension",
		DisplayName = "Dimensión Rota",
		Subtitle = "Pesadilla",
		Order = 4,
		StartingLives = 1,
		MaxLives = 2,
		EnemyHealthMult = 2.10,
		EnemyDamageMult = 1.75,
		SideMissionChanceEarly = 0.75,
		EliteAuraCountRoom5 = 2,
		EliteAuraCountRoom6 = 2,
		Shop1NegativeEffectChance = 0.65,
		Shop2NegativeEffectChance = 0.90,
		Shop2LegendaryChance = 1.0,
		TimeoutPenalty = "LoseLifeAndDrain",
		TimeoutFrenzyMult = 1.35,
		TimeoutDrainPercentPerSec = 0.05,
		FragmentRewardMult = 2.6,
	},
} :: { [DifficultyId]: DifficultyDef }

--------------------------------------------------------------------
-- Estructura oficial de las 10 Salas (4 combate, 3 tiendas, 2 minijefes, 1 jefe final)
--------------------------------------------------------------------
RoguelikeConfig.Rooms = {
	[1] = {
		Index = 1,
		Name = "Sala 1: Vanguardia Dimensional",
		Type = "Combat",
		TimeLimitSeconds = 120,
		TargetMasteryPoints = 1000,
		BaseGoldReward = 70,
		DominanceGoldBonus = { C = 0, B = 15, A = 30, S = 50 },
		SideMissionGoldBonus = 30,
		SideMissionEligible = true,
		GuaranteedElites = 0,
		Composition = {
			TotalPerPlayer = 8,
			MeleeTank = 3,
			MeleeDps = 3,
			RangedPhysical = 1,
			RangedMagic = 1,
		},
	},
	[2] = {
		Index = 2,
		Name = "Sala 2: Escuadrones de Fractura",
		Type = "Combat",
		TimeLimitSeconds = 120,
		TargetMasteryPoints = 1000,
		BaseGoldReward = 90,
		DominanceGoldBonus = { C = 0, B = 20, A = 40, S = 60 },
		SideMissionGoldBonus = 35,
		SideMissionEligible = true,
		GuaranteedElites = 0,
		Composition = {
			TotalPerPlayer = 12,
			MeleeTank = 5,
			MeleeDps = 3,
			RangedPhysical = 2,
			RangedMagic = 2,
		},
	},
	[3] = {
		Index = 3,
		Name = "Sala 3: Mercader Dimensional I",
		Type = "Shop",
		TimeLimitSeconds = 60,
		TargetMasteryPoints = 0,
		BaseGoldReward = 0,
		DominanceGoldBonus = { C = 0, B = 0, A = 0, S = 0 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 0,
		ShopTier = 1,
	},
	[4] = {
		Index = 4,
		Name = "Sala 4: Primer Minijefe",
		Type = "MiniBoss",
		TimeLimitSeconds = 300,
		TargetMasteryPoints = 2000,
		BaseGoldReward = 120,
		DominanceGoldBonus = { C = 0, B = 25, A = 50, S = 80 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 0,
		BossSpawnEveryHpPercent = 0.15,
		BossPhaseThresholds = { 1.0 },
	},
	[5] = {
		Index = 5,
		Name = "Sala 5: Bastión del Élite",
		Type = "Combat",
		TimeLimitSeconds = 120,
		TargetMasteryPoints = 1000,
		BaseGoldReward = 100,
		DominanceGoldBonus = { C = 0, B = 20, A = 40, S = 65 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 1,
		Composition = {
			TotalPerPlayer = 14,
			MeleeTank = 6,
			MeleeDps = 4,
			RangedPhysical = 2,
			RangedMagic = 2,
		},
	},
	[6] = {
		Index = 6,
		Name = "Sala 6: Mercader Dimensional II",
		Type = "Shop",
		TimeLimitSeconds = 65,
		TargetMasteryPoints = 0,
		BaseGoldReward = 0,
		DominanceGoldBonus = { C = 0, B = 0, A = 0, S = 0 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 0,
		ShopTier = 2,
	},
	[7] = {
		Index = 7,
		Name = "Sala 7: Asedio de los Élites",
		Type = "Combat",
		TimeLimitSeconds = 120,
		TargetMasteryPoints = 1000,
		BaseGoldReward = 120,
		DominanceGoldBonus = { C = 0, B = 25, A = 50, S = 80 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 2,
		Composition = {
			TotalPerPlayer = 18,
			MeleeTank = 6,
			MeleeDps = 5,
			RangedPhysical = 4,
			RangedMagic = 3,
		},
	},
	[8] = {
		Index = 8,
		Name = "Sala 8: Segundo Minijefe",
		Type = "MiniBoss",
		TimeLimitSeconds = 300,
		TargetMasteryPoints = 2000,
		BaseGoldReward = 150,
		DominanceGoldBonus = { C = 0, B = 30, A = 60, S = 95 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 0,
		BossSpawnEveryHpPercent = 0.15,
		BossPhaseThresholds = { 1.0, 0.50 },
		BossBattleAuraAtPercent = 0.50,
	},
	[9] = {
		Index = 9,
		Name = "Sala 9: Mercader Dimensional III",
		Type = "Shop",
		TimeLimitSeconds = 75,
		TargetMasteryPoints = 0,
		BaseGoldReward = 0,
		DominanceGoldBonus = { C = 0, B = 0, A = 0, S = 0 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 0,
		ShopTier = 3,
	},
	[10] = {
		Index = 10,
		Name = "Sala 10: Jefe Final del Arco",
		Type = "FinalBoss",
		TimeLimitSeconds = 300,
		TargetMasteryPoints = 2000,
		BaseGoldReward = 0,
		DominanceGoldBonus = { C = 0, B = 0, A = 0, S = 0 },
		SideMissionGoldBonus = 0,
		SideMissionEligible = false,
		GuaranteedElites = 0,
		BossPhaseThresholds = { 1.0, 0.50, 0.25 },
		BossBattleAuraAtPercent = 0.25,
	},
} :: { [number]: RoomDef }

--------------------------------------------------------------------
-- Sistema de Puntos y Umbrales de Dominio de Sala
--------------------------------------------------------------------
RoguelikeConfig.Mastery = {
	Thresholds = {
		S = 1.00,
		A = 0.80,
		B = 0.50,
		C = 0.00,
	},
	CombatScoring = {
		ClearRoomPoints = 500,
		PointsPerRemainingSecond = 5,
		NoDeathBonus = 200,
		LifeLostPenalty = 150,
		SideMissionBonus = 150,
	},
	BossScoring = {
		ClearRoomPoints = 1000,
		PointsPerRemainingSecond = 4,
		NoDeathBonus = 400,
		LifeLostPenalty = 250,
		FastPhaseBreakBonus = 200,
	},
	FragmentBonusByRank = {
		C = 0,
		B = 5,
		A = 12,
		S = 22,
	},
}

--------------------------------------------------------------------
-- Precios regulados para Tienda 1 (Sala 3), Tienda 2 (Sala 6) y Tienda 3 (Sala 9)
--------------------------------------------------------------------
RoguelikeConfig.Shops = {
	[1] = {
		Tier = 1,
		Name = "Mercader Dimensional I",
		CoopTimerSeconds = 60,
		CommonPrice = 75,
		RarePrice = 110,
		EpicPrice = 160,
		LegendaryPrice = nil,
		CorruptedDiscountRatio = 0.25,
		LifePrice = 220,
		MaxLifePurchasesPerPlayer = 1,
		BloodPactLifePrice = 135,
		CoopRescuePrice = 210,
		RerollPrice = 45,
		MaxRerolls = 2,
	},
	[2] = {
		Tier = 2,
		Name = "Mercader Dimensional II",
		CoopTimerSeconds = 65,
		CommonPrice = 85,
		RarePrice = 120,
		EpicPrice = 175,
		LegendaryPrice = 260,
		CorruptedDiscountRatio = 0.30,
		LifePrice = 280,
		MaxLifePurchasesPerPlayer = 1,
		BloodPactLifePrice = 170,
		CoopRescuePrice = 260,
		RerollPrice = 60,
		MaxRerolls = 2,
	},
	[3] = {
		Tier = 3,
		Name = "Mercader Dimensional III",
		CoopTimerSeconds = 75,
		CommonPrice = 95,
		RarePrice = 130,
		EpicPrice = 190,
		LegendaryPrice = 280,
		CorruptedDiscountRatio = 0.30,
		LifePrice = 340,
		MaxLifePurchasesPerPlayer = 1,
		BloodPactLifePrice = 205,
		CoopRescuePrice = 300,
		RerollPrice = 75,
		MaxRerolls = 2,
	},
} :: { [number]: ShopTierDef }

--------------------------------------------------------------------
-- Auras de Élites (visibles en el suelo en cámara isométrica 2.5D)
--------------------------------------------------------------------
RoguelikeConfig.EliteAuras = {
	Frenzy = {
		Id = "Frenzy",
		DisplayName = "Aura de Frenesí",
		Description = "Los aliados cercanos ganan +20% velocidad de ataque y movimiento.",
		Radius = 18,
		Color = Color3.fromRGB(255, 70, 70),
	},
	Barrier = {
		Id = "Barrier",
		DisplayName = "Aura de Barrera",
		Description = "Los aliados cercanos reciben 20% menos de daño.",
		Radius = 18,
		Color = Color3.fromRGB(70, 175, 255),
	},
	CursedMist = {
		Id = "CursedMist",
		DisplayName = "Aura Maldita",
		Description = "Ralentiza un 20% e inflige daño periódico a jugadores dentro del círculo.",
		Radius = 16,
		Color = Color3.fromRGB(165, 65, 255),
	},
	Vampiric = {
		Id = "Vampiric",
		DisplayName = "Aura Vampírica",
		Description = "El enemigo de élite recupera vida al golpear a los héroes.",
		Radius = 14,
		Color = Color3.fromRGB(220, 35, 95),
	},
} :: { [string]: EliteAuraDef }

--------------------------------------------------------------------
-- Funciones auxiliares puras (Servidor y Cliente)
--------------------------------------------------------------------

function RoguelikeConfig.GetDifficulty(difficultyId: DifficultyId): DifficultyDef
	return RoguelikeConfig.Difficulties[difficultyId] or RoguelikeConfig.Difficulties.Normal
end

function RoguelikeConfig.GetRoom(roomIndex: number): RoomDef?
	return RoguelikeConfig.Rooms[roomIndex]
end

function RoguelikeConfig.GetShop(tier: number): ShopTierDef?
	return RoguelikeConfig.Shops[tier]
end

-- Calcula el rango de Dominio de Sala (C, B, A o S) según los puntos obtenidos.
function RoguelikeConfig.CalculateMasteryRank(
	points: number,
	targetPoints: number,
	capAtB: boolean?
): MasteryRank
	if targetPoints <= 0 then
		return "C"
	end
	local ratio = math.max(0, points) / targetPoints
	if not capAtB then
		if ratio >= RoguelikeConfig.Mastery.Thresholds.S then
			return "S"
		elseif ratio >= RoguelikeConfig.Mastery.Thresholds.A then
			return "A"
		end
	end
	if ratio >= RoguelikeConfig.Mastery.Thresholds.B then
		return "B"
	end
	return "C"
end

-- Devuelve el Oro total regulado para un jugador al completar una sala.
function RoguelikeConfig.CalculateRoomGoldReward(
	roomIndex: number,
	rank: MasteryRank,
	missionCompleted: boolean
): number
	local room = RoguelikeConfig.Rooms[roomIndex]
	if not room then
		return 0
	end
	local dominanceBonus = room.DominanceGoldBonus[rank] or 0
	local missionBonus = if missionCompleted and room.SideMissionEligible then room.SideMissionGoldBonus else 0
	return room.BaseGoldReward + dominanceBonus + missionBonus
end

-- Escala la composición de enemigos de una sala de combate según el número de jugadores.
function RoguelikeConfig.GetScaledEnemyCounts(roomIndex: number, playerCount: number): EnemyComposition?
	local room = RoguelikeConfig.Rooms[roomIndex]
	if not room or not room.Composition then
		return nil
	end
	local players = math.max(1, math.floor(playerCount))
	local base = room.Composition
	return {
		TotalPerPlayer = base.TotalPerPlayer * players,
		MeleeTank = base.MeleeTank * players,
		MeleeDps = base.MeleeDps * players,
		RangedPhysical = base.RangedPhysical * players,
		RangedMagic = base.RangedMagic * players,
	}
end

return RoguelikeConfig
