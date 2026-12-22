--!strict
-- Recipiente Maldito. La posesión cambia los efectos de cada tecla sin comprar rangos nuevos.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

-- El básico deja margen frente a los demonios de la primera sala. Q llega dos unidades más lejos.
local PUNCH_RANGE = 12

local function fist(ratio: number, cost: number): Types.AbilityRankDef
	return { AttackRatio = ratio, EchoDelay = 0.25, Range = PUNCH_RANGE + 2, Cooldown = 7, ManaCost = cost }
end

local function guard(bonus: number): Types.AbilityRankDef
	return { DefenseBoost = bonus, Duration = 10, Cooldown = 15, ManaCost = 25 }
end

local function slash(): Types.AbilityRankDef
	return { AttackRatio = 2, Range = 50, Radius = 3.5, ProjectileSpeed = 130, Cooldown = 6, ManaCost = 15 }
end

local function shrine(cost: number): Types.AbilityRankDef
	return { Duration = 7, Cooldown = 15, ManaCost = cost }
end

local function possession(cooldown: number): Types.AbilityRankDef
	return { MaxHealthScale = 0.5, DefenseBoost = 1, Duration = 15, Cooldown = cooldown, ManaCost = 40 }
end

local vessel: Types.CharacterDef = {
	Id = "JJK_Vessel",
	Name = "Recipiente Maldito",
	Universe = "JJK",
	Rarity = "Rare",
	SelectorOrder = 4,
	KitModule = "JJK_Vessel",
	BaseHealth = 135,
	HealthPerLevel = 16,
	BaseWalkSpeed = 21,
	AttackPerLevel = 4,
	PowerPerLevel = 0.06,
	BaseMana = 100,
	ManaPerLevel = 5,
	BaseManaRegen = 3,
	ManaRegenPerLevel = 0.15,
	Innate = {
		Id = "CursedWomb",
		Name = "Útero maldito",
		Description = "Cada Destello Negro suma 5 % de ataque y defensa hasta el final de la partida. Máximo de 10 cargas (+50 %).",
		BonusPerStack = 0.05,
		MaxStacks = 10,
		PossessedKit = {
			BasicAttack = {
				Id = "VesselEdge", Name = "Filo espectral",
				Damage = 28, Cooldown = 0.55, Range = 35, HitRadius = 2.2,
				ProjectileSpeed = 115, Color = Color3.fromRGB(255, 83, 103),
			},
			Passive = {
				Id = "VesselEdgeMastery", Slot = "Passive", Name = "Filo interno",
				Description = "Potencia los cortes básicos durante Posesión. Estos cortes no activan Destello Negro.",
				MaxRank = 4, RequiredLevels = { 1, 3, 5, 7 },
				Ranks = { { AttackRatio = 1.2 }, { AttackRatio = 1.3 }, { AttackRatio = 1.4 }, { AttackRatio = 1.5 } },
			},
			Skill1 = {
				Id = "VesselSlash", Slot = "Skill1", Name = "Corte",
				Description = "El corte avanza en línea recta y golpea una vez a cada enemigo que atraviesa.",
				MaxRank = 4, RequiredLevels = { 1, 3, 5, 7 },
				Ranks = { slash(), slash(), slash(), slash() },
			},
			Skill2 = {
				Id = "VesselShrine", Slot = "Skill2", Name = "Relicario",
				Description = "Tus básicos y Corte alcanzan a todos los enemigos de la sala. Requiere atacar y termina al salir de Posesión.",
				MaxRank = 4, RequiredLevels = { 1, 3, 5, 7 },
				Ranks = { shrine(30), shrine(28), shrine(26), shrine(24) },
			},
		},
	},
	BasicAttack = {
		Id = "VesselJab", Name = "Golpe físico",
		Damage = 28, Cooldown = 0.55, Range = PUNCH_RANGE, HitRadius = 2.5,
		ProjectileSpeed = 0, Color = Color3.fromRGB(94, 214, 255),
	},
	Passive = {
		Id = "BlackFlashChance", Slot = "Passive", Name = "Destello Negro",
		Description = "Un básico acertado puede darte una carga de Útero maldito y potenciar ataque, defensa y regeneración de maná. Otro destello renueva el efecto.",
		MaxRank = 4, RequiredLevels = { 1, 3, 5, 7 },
		Ranks = {
			{ ProcChance = 0.025, PowerBoost = 0.15, DefenseBoost = 0.15, ManaRegenBoost = 0.25, Duration = 3.5 },
			{ ProcChance = 0.035, PowerBoost = 0.20, DefenseBoost = 0.20, ManaRegenBoost = 0.35, Duration = 3.5 },
			{ ProcChance = 0.045, PowerBoost = 0.25, DefenseBoost = 0.25, ManaRegenBoost = 0.45, Duration = 3.5 },
			{ ProcChance = 0.055, PowerBoost = 0.30, DefenseBoost = 0.30, ManaRegenBoost = 0.60, Duration = 3.5 },
		},
	},
	Skill1 = {
		Id = "DivergentFist", Slot = "Skill1", Name = "Puño divergente",
		Description = "Golpea al rival más cercano frente a ti. El mismo objetivo recibe un segundo impacto tras 0,25 s.",
		MaxRank = 4, RequiredLevels = { 1, 3, 5, 7 },
		Ranks = { fist(1.2, 15), fist(1.2 + 0.8 / 3, 18), fist(2 - 0.8 / 3, 21), fist(2, 24) },
	},
	Skill2 = {
		Id = "VesselGuard", Slot = "Skill2", Name = "Refuerzo defensivo",
		Description = "Aumenta tu defensa sin detener tu movimiento. Posesión sustituye este refuerzo.",
		MaxRank = 4, RequiredLevels = { 1, 3, 5, 7 },
		Ranks = { guard(0.3), guard(0.3 + 0.4 / 3), guard(0.7 - 0.4 / 3), guard(0.7) },
	},
	Ultimate = {
		Id = "VesselPossession", Slot = "Ultimate", Name = "Posesión",
		Description = "Cambias a cortes a distancia, Corte y Relicario. Tu vida máxima se reduce a la mitad y conservas tu porcentaje de vida y tus cargas.",
		MaxRank = 3, RequiredLevels = { 4, 8, 12 },
		Ranks = { possession(54), possession(49), possession(44) },
	},
}

return vessel
