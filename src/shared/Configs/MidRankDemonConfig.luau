--!strict
-- Configuración compartida de los Demonios de Rango Medio.
-- Los números de combate viven aquí para que diseño, balance e IA usen la misma fuente.

local Movement = require(script.Parent.Parent.MovementConfig)
local MidRankDemonConfig = {}

export type Variant = "Melee" | "Archer"
export type Phase = number -- Las fases configuradas son 1, 2 y 3.
export type Scenario = "Early" | "Mid" | "Elite"

export type PhaseConfig = {
	Health: number,
	DamageMultiplier: number,
	WalkSpeed: number,
	AttackRange: number,
	AttackCooldown: number,
	ProjectileSpeed: number?,
	ProjectileRange: number?,
	DrawTime: number?,
	MinimumRange: number?,
	AreaRadius: number?,
	CriticalChance: number?,
	Combo: boolean?,
	Lunge: boolean?,
	GroundSlam: boolean?,
	SpreadCount: number?,
}

export type DemonConfig = {
	Name: string,
	Variant: Variant,
	Phases: { [number]: PhaseConfig },
	PrimaryColor: Color3,
	SecondaryColor: Color3,
}

MidRankDemonConfig.BaseDamage = 12
MidRankDemonConfig.AttackHitRadius = 5.5
MidRankDemonConfig.AggroRadius = 180
MidRankDemonConfig.CorpseLifetime = 3.0

MidRankDemonConfig.Variants = {
	Melee = {
		Name = "Demonio de Rango Medio — Cuerpo a Cuerpo",
		Variant = "Melee" :: Variant,
		PrimaryColor = Color3.fromRGB(86, 62, 60),
		SecondaryColor = Color3.fromRGB(125, 50, 155),
		Phases = {
			[1] = {
				Health = 150,
				DamageMultiplier = 1.0,
				WalkSpeed = Movement.NpcWalkSpeed,
				AttackRange = 6,
				AttackCooldown = 1.25,
			},
			[2] = {
				Health = 600,
				DamageMultiplier = 3.0,
				WalkSpeed = Movement.NpcFastSpeed,
				AttackRange = 7,
				AttackCooldown = 1.35,
				Combo = true,
				Lunge = true,
			},
			[3] = {
				Health = 4500,
				DamageMultiplier = 8.5,
				WalkSpeed = Movement.NpcWalkSpeed,
				AttackRange = 9,
				AttackCooldown = 2.4,
				CriticalChance = 0.25,
				GroundSlam = true,
				AreaRadius = 14,
			},
		} :: { [number]: PhaseConfig },
	} :: DemonConfig,
	Archer = {
		Name = "Demonio de Rango Medio — Arquero",
		Variant = "Archer" :: Variant,
		PrimaryColor = Color3.fromRGB(72, 58, 76),
		SecondaryColor = Color3.fromRGB(177, 51, 235),
		Phases = {
			[1] = {
				Health = 100,
				DamageMultiplier = 1.0,
				WalkSpeed = Movement.NpcWalkSpeed,
				AttackRange = 50,
				AttackCooldown = 2.1,
				ProjectileSpeed = 78,
				ProjectileRange = 55,
				DrawTime = 0.46,
			},
			[2] = {
				Health = 450,
				DamageMultiplier = 2.5,
				WalkSpeed = Movement.NpcFastSpeed,
				AttackRange = 90,
				AttackCooldown = 1.7,
				ProjectileSpeed = 110,
				ProjectileRange = 100,
				DrawTime = 0.32,
				MinimumRange = 15,
			},
			[3] = {
				Health = 3200,
				DamageMultiplier = 7.5,
				WalkSpeed = Movement.NpcWalkSpeed,
				AttackRange = 180,
				AttackCooldown = 3.0,
				ProjectileSpeed = 125,
				ProjectileRange = 190,
				DrawTime = 0.65,
				MinimumRange = 30,
				AreaRadius = 7,
				SpreadCount = 3,
			},
		} :: { [number]: PhaseConfig },
	} :: DemonConfig,
}

MidRankDemonConfig.Scenarios = {
	Early = {
		AllowedPhases = { 1 },
		MeleeChance = 0.5,
		MaxCount = 4,
		DamageCycleMultiplier = 1.0,
	},
	Mid = {
		AllowedPhases = { 1, 2 },
		MeleeChance = 0.55,
		MaxCount = 6,
		DamageCycleMultiplier = 1.15,
	},
	Elite = {
		AllowedPhases = { 3 },
		MeleeChance = 0.5,
		MaxCount = 1,
		DamageCycleMultiplier = 1.0,
	},
}

function MidRankDemonConfig.GetScenario(roundNum: number, isElite: boolean?): Scenario
	if isElite then
		return "Elite"
	end
	return if roundNum <= 1 then "Early" else "Mid"
end

return MidRankDemonConfig
