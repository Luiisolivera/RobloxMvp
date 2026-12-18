--!strict
-- Configuración maestra y única de Vael, el Soberano del Abismo.
-- Todos los valores ajustables (estadísticas, paleta RGB, fases, ataques, aura,
-- corona gravitacional y campos vacíos de AssetId) viven exclusivamente aquí.

export type AttackId = "Domain" | "HeavyPunch" | "Singularity" | "Ultimate"
export type TelegraphShape = "Circle" | "Box" | "Singularity" | "Ultimate"

export type AttackConfig = {
	Id: AttackId,
	DisplayName: string,
	UnlockPhase: number,
	Telegraph: number,
	Shape: TelegraphShape,
	Damage: number,
	Cooldown: number,
	TriggerRange: number,
	FallbackHitDelay: number,
	ActiveDuration: number,
	RecoveryDuration: number,
	Radius: number?,
	BoxSize: Vector3?,
	ForwardOffset: number?,
	SlowFactor: number?,
	SlowDuration: number?,
	KnockbackForce: number?,
	ProjectileSpeed: number?,
	MaxUsesPerPhase: number?,
	CameraShakeIntensity: number,
	CameraShakeDuration: number,
}

local VaelConfig = {}

-- Identidad general y nombre del RemoteEvent
VaelConfig.BossName = "Vael, el Soberano del Abismo"
VaelConfig.ShortName = "Vael"
VaelConfig.RemoteEventName = "VaelBossEvent"

VaelConfig.PhaseTitles = {
	[1] = "Fase 1 — Soberano Despierto",
	[2] = "Fase 2 — Gravedad del Abismo",
	[3] = "Fase 3 — Rey de la Gravedad",
} :: { [number]: string }

-- Modos de prueba rápida
VaelConfig.Debug = {
	StandaloneSpawnInWorkspace = false,
	StandaloneSpawnPosition = Vector3.new(0, 8, 132),
	AutoStartBossFightOnPlay = false,
}

-- Estadísticas base del boss
VaelConfig.Scale = 3
VaelConfig.MaxHealth = 2400
VaelConfig.AggroRadius = 100
VaelConfig.DeaggroRadius = 135
VaelConfig.WalkSpeed = require(script.Parent.Parent.MovementConfig).BossWalkSpeed
VaelConfig.Phase2Health = 0.60
VaelConfig.Phase3Health = 0.25

-- Modificadores por fase
VaelConfig.PhaseModifiers = {
	[1] = {
		WalkSpeedMultiplier = 1.00,
		CooldownMultiplier = 1.00,
		CrownSpinMultiplier = 1.00,
		AuraIntensity = 1.00,
	},
	[2] = {
		WalkSpeedMultiplier = 1.15, -- +15% velocidad de Chase
		CooldownMultiplier = 0.85, -- -15% cooldowns
		CrownSpinMultiplier = 1.75,
		AuraIntensity = 1.45,
	},
	[3] = {
		WalkSpeedMultiplier = 1.15,
		CooldownMultiplier = 0.80, -- -20% cooldowns
		CrownSpinMultiplier = 2.85,
		AuraIntensity = 2.10,
	},
}

-- Navegación híbrida (Raycast LOS + PathfindingService)
VaelConfig.Navigation = {
	PathRecalculateInterval = 0.5, -- entre 0.4 y 0.6 segundos
	PathAgentRadius = 4.5,
	PathAgentHeight = 16,
	WaypointReachedDistance = 5.5,
	GlobalAttackLockout = 0.75,
}

-- Paleta de colores oficial (RGB exacto)
VaelConfig.Palette = {
	PaleDemonSkin = Color3.fromRGB(205, 205, 215), -- Piel demoníaca pálida
	SpectralWhite = Color3.fromRGB(235, 235, 245), -- Blanco espectral
	AbyssalBlack = Color3.fromRGB(15, 13, 20), -- Negro abisal
	ViolaceousGray = Color3.fromRGB(55, 52, 70), -- Gris violáceo
	DarkViolet = Color3.fromRGB(65, 35, 95), -- Violeta oscuro
	GravityViolet = Color3.fromRGB(125, 55, 210), -- Violeta gravitacional
	GravityGlow = Color3.fromRGB(185, 110, 255), -- Brillo gravitacional
	DarkEyeRed = Color3.fromRGB(100, 10, 25), -- Rojo oscuro de ojos
}

-- Parámetros visuales de la corona gravitacional, núcleo, alas y aura
VaelConfig.Visuals = {
	Crown = {
		BaseSpinSpeed = 0.95, -- rad/s en Fase 1
		BobAmplitude = 0.28,
		BobFrequency = 1.5,
		SecondaryRingCount = 2,
		OrbitingShardCount = 8,
	},
	Core = {
		IdleBrightness = 1.2,
		IdleRange = 14,
		GravityBrightness = 3.2,
		GravityRange = 26,
		Phase3Brightness = 4.0,
		Phase3Range = 32,
	},
	Aura = {
		SmokeRate = 18,
		GravityParticleRate = 24,
		StoneInterval = 0.22,
		FootWaveInterval = 0.85,
	},
	DeathCleanupDelay = 4.5,
}

-- Recompensas entregadas una sola vez por jugador al morir
VaelConfig.Rewards = {
	Gold = 350,
	Fragments = 35,
	Xp = 500,
}

-- Exactamente 3 ataques normales + 1 ataque especial
VaelConfig.Attacks = {
	Domain = {
		Id = "Domain",
		DisplayName = "Dominio del Soberano",
		UnlockPhase = 1,
		Telegraph = 1.2,
		Shape = "Circle",
		Damage = 30,
		Cooldown = 5,
		TriggerRange = 28,
		FallbackHitDelay = 1.2,
		ActiveDuration = 0.35,
		RecoveryDuration = 0.7,
		Radius = 30,
		SlowFactor = 0.65, -- 65% de ralentización
		SlowDuration = 1.5,
		CameraShakeIntensity = 1.35,
		CameraShakeDuration = 0.45,
	} :: AttackConfig,

	HeavyPunch = {
		Id = "HeavyPunch",
		DisplayName = "Puño de Masa Absoluta",
		UnlockPhase = 1,
		Telegraph = 1.0,
		Shape = "Box",
		Damage = 45,
		Cooldown = 4,
		TriggerRange = 17,
		FallbackHitDelay = 1.0,
		ActiveDuration = 0.28,
		RecoveryDuration = 0.75,
		BoxSize = Vector3.new(12, 12, 18), -- Width 12, Height 12, Length 18
		ForwardOffset = 10,
		KnockbackForce = 95,
		CameraShakeIntensity = 2.0,
		CameraShakeDuration = 0.4,
	} :: AttackConfig,

	Singularity = {
		Id = "Singularity",
		DisplayName = "Singularidad Abisal",
		UnlockPhase = 2,
		Telegraph = 1.5,
		Shape = "Singularity",
		Damage = 50,
		Cooldown = 7,
		TriggerRange = 75,
		FallbackHitDelay = 1.5,
		ActiveDuration = 1.15,
		RecoveryDuration = 0.85,
		Radius = 14,
		ProjectileSpeed = 38,
		KnockbackForce = 55,
		CameraShakeIntensity = 1.65,
		CameraShakeDuration = 0.5,
	} :: AttackConfig,

	Ultimate = {
		Id = "Ultimate",
		DisplayName = "Juicio del Abismo",
		UnlockPhase = 3,
		Telegraph = 3.0,
		Shape = "Ultimate",
		Damage = 80,
		Cooldown = 20,
		TriggerRange = 55,
		FallbackHitDelay = 3.0,
		ActiveDuration = 0.5,
		RecoveryDuration = 2.0, -- 2 segundos inmóvil tras el impacto
		Radius = 55,
		KnockbackForce = 120,
		MaxUsesPerPhase = 1, -- Solo una vez por fase
		CameraShakeIntensity = 3.2,
		CameraShakeDuration = 0.9,
	} :: AttackConfig,
}

-- Campos vacíos de assets externos (sin IDs inventados)
VaelConfig.Assets = {
	AnimationId = "",
	AttackSoundId = "",
	UltimateSoundId = "",
	TextureId = "",
}

return VaelConfig
