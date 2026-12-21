--!strict
-- Configuración central de Vetto (Minijefe de Mazmorra de Maná · Black Clover).
-- Perfil agresivo y de alto daño: persigue, embiste, encadena sus 3 ataques firma
-- (Garra de Oso, Maldición al Contacto y Magia de Bestia Mítica en Fase 2).

local VettoConfig = {
	DisplayName = "Vetto · La Desesperación (Minijefe)",
	ShortName = "Vetto · La Desesperación",
	ArchetypeId = "BC_Vetto_MiniBoss",
	Health = 3200,
	ScaleHeight = 9.0,

	-- Movilidad y agresión
	WalkSpeed = 17.5,
	EnragedWalkSpeed = 21.5,
	StalkSpeed = 12.5,
	RunThresholdDistance = 14.0,
	RecoveryTime = 1.15,
	EnragedRecoveryTime = 0.75,
	StrafeDuration = 0.85,

	-- Dash frontal para cerrar distancia rápido
	DashRangeMin = 18.0,
	DashRangeMax = 40.0,
	DashSpeed = 48.0,
	DashDuration = 0.42,
	DashCooldown = 5.2,
	BackstepCooldown = 8.0,
	BackstepSpeed = 30.0,
	BackstepDuration = 0.30,

	-- Fases y equilibrio (poise / stagger)
	Phase2HealthRatio = 0.55,
	HeavyHitInterruptDamage = 65,
	PoiseBreakDamage = 380,
	PoiseWindow = 4.0,
	StaggerDuration = 2.2,
	StaggerImmunity = 14.0,

	-- Entrada al combate al spawnear
	IntroRoarDuration = 1.25,
	Phase2RoarDuration = 1.45,
	DeathCleanupDelay = 2.6,

	-- Nivel asignado al jugador si entra directo por el portal de desafío de Vetto
	DirectChallengeHeroLevel = 8,

	-- Ataques firma (daño alto para un minijefe imponente)
	Attacks = {
		BeastMagic = {
			Cooldown = 3.0,          -- Espera de ~3 segundos (Garra de Oso)
			Windup = 31 / 30,        -- 1.0333s (cuadro 32: marcador Golpe)
			TotalDuration = 56 / 30, -- 1.8667s (57 cuadros a 30 FPS)
			Range = 12.5,            -- Corta distancia justo frente a Vetto
			MinDot = 0.25,           -- Zona frontal frente a Vetto
			MaxVerticalDiff = 7.5,
			Damage = 28,             -- Golpe fuerte pero esquivable por el telegraph claro
			HeavyHitThreshold = 65,  -- Solo golpes fuertes reales cortan la carga
			GuardBreak = false,
		},
		CurseGrip = {
			Cooldown = 6.5,
			Windup = 0.73,
			TotalDuration = 52 / 30,
			Range = 12.5,
			MinDot = 0.20,
			MaxVerticalDiff = 7.5,
			Damage = 58,             -- Aplastamiento brutal + maldición anti-curación
			CurseDuration = 6.0,
			HealMultiplier = 0.15,
			GuardBreak = true,
		},
		MythicalBeast = {
			Cooldown = 13.5,
			ThirdEyeTime = 0.30,
			BeamTime = 1.23,
			PulseTime = 1.50,
			TotalDuration = 70 / 30,
			Range = 30.0,
			BeamLength = 32.0,
			BeamHalfWidth = 6.0,
			DamagePerPulse = 48,     -- Dos pulsos (hasta 96 de daño total)
			RegenRatio = 0.12,       -- Regeneración del tercer ojo (12% HP máx)
		},
	},

	Rewards = {
		Gold = 220,
		Fragments = 40,
		Xp = 260,
	},
}

return VettoConfig
