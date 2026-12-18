--!strict
-- Configuración maestra y única de Vorak, el Soberano de Ceniza.
-- Todos los valores ajustables (estadísticas, paleta, fases, ataques, tiempos de respaldo
-- y campos vacíos de AnimationId / SoundId / Texturas) viven exclusivamente aquí.

export type AttackId = "BellSlam" | "CrimsonPendulum" | "AshEruption"
export type TelegraphShape = "Box" | "Circle" | "MultiCircle"

export type AttackConfig = {
	Id: AttackId,
	DisplayName: string,
	UnlockPhase: number,
	TelegraphDuration: number,
	Shape: TelegraphShape,
	Damage: number,
	Cooldown: number,
	TriggerRange: number,
	FallbackHitDelay: number,
	ActiveDuration: number,
	RecoveryDuration: number,
	-- Parámetros geométricos según la forma del ataque
	BoxSize: Vector3?,
	ForwardOffset: number?,
	Radius: number?,
	Height: number?,
	CircleCount: number?,
	CircleRadius: number?,
	SpreadRadius: number?,
	CameraShakeIntensity: number,
	CameraShakeDuration: number,
}

local VorakConfig = {}

-- Identidad visible en la interfaz (siempre en español)
VorakConfig.Identity = {
	Name = "Vorak",
	DisplayName = "Vorak, el Soberano de Ceniza",
	PhaseTitles = {
		[1] = "FASE I — Guardián del Hierro Quemado",
		[2] = "FASE II — Péndulo de Sangre y Brasa",
		[3] = "FASE III — Soberano de la Erupción Maldita",
	} :: { [number]: string },
	RemoteEventName = "VorakBossEvent",
}

-- Modos de prueba rápida (ajustables sin tocar otros scripts)
VorakConfig.Debug = {
	-- Si es true, al dar Play en SalvandoDimensiones lleva al jugador directo a la arena (Nivel 15) contra Vorak
	AutoStartBossFightOnPlay = false,
	-- Si es true, VorakServer spawnea una instancia autónoma de Vorak en StandaloneSpawnPosition al iniciar el servidor
	StandaloneSpawnInWorkspace = false,
	StandaloneSpawnPosition = Vector3.new(0, 6, -32),
}

-- Apariencia, escala R6 y paleta cromática (combinando la tabla oficial RGB + hoja de referencia estilo Sukuna)
VorakConfig.Appearance = {
	Scale = 3.0, -- 3 veces la altura de un jugador (Model:ScaleTo(3))

	Palette = {
		-- Paleta oficial especificada
		LightAsh = Color3.fromRGB(190, 180, 175), -- Ceniza clara (pliegues y sombras del hakama)
		Charcoal = Color3.fromRGB(30, 26, 30), -- Carbón (marcas oscuras estilo Sukuna, bordes quemados, aro de corona)
		DarkIron = Color3.fromRGB(55, 45, 48), -- Hierro oscuro (campana gigante y cadena gruesa)
		Crimson = Color3.fromRGB(130, 15, 30), -- Carmesí (obi tradicional, grabados de campana y forro desgarrado)
		EmberNeon = Color3.fromRGB(255, 40, 50), -- Brasa Neon (fragmentos de corona, ojos malditos y grietas)

		-- Tonos complementarios fieles a la hoja de referencia visual
		AshSkin = Color3.fromRGB(214, 174, 160), -- Piel cenicienta pálida del coloso
		CursedHair = Color3.fromRGB(210, 108, 118), -- Cabello rosado ceniza en puntas
		HakamaCloth = Color3.fromRGB(218, 210, 205), -- Tela blanca/ceniza del hakama tradicional
		Phase3Neon = Color3.fromRGB(255, 95, 70), -- Brasa incandescente intensificada en Fase 3
	},

	-- Corona flotante de brasas sobre la cabeza (8 a 12 fragmentos Neon)
	Crown = {
		ShardCount = 10,
		RingRadius = 1.45, -- Radio en escala base 1x (se multiplica x3 con ScaleTo(3))
		HeightAboveHead = 1.35, -- Altura sobre el centro de Head en escala base 1x
		SpinSpeedRadians = 1.05, -- Velocidad angular base en Fase 1 y 2 (rad/s)
		Phase3SpinMultiplier = 2.45, -- En Fase 3 la corona gira notablemente más rápido
		BobAmplitude = 0.35, -- Oscilación vertical suave en studs (escala final)
		BobFrequency = 1.8, -- Frecuencia de oscilación vertical
	},

	-- Cadena articulada con Motor6D y campana gigante
	Weapon = {
		ChainSegments = 5,
		SegmentLength = 0.72, -- En escala base 1x (~2.16 studs por tramo al escalar x3)
		BellHeight = 2.15, -- Casi del tamaño del torso (torso base = 2.1)
		BellUpperRadius = 1.15,
		BellLowerRadius = 1.85,
	},

	-- Aura de humo carmesí/negro y ceniza ascendente calculada en el cliente
	Aura = {
		SmokeRate = 22,
		AshRate = 18,
		Phase3RateMultiplier = 1.75,
		ProceduralMoteInterval = 0.14,
	},
}

-- Campos de assets vacíos (NO se inventan IDs; el jefe funciona 100% con poses Motor6D y task.delay de respaldo)
VorakConfig.Assets = {
	Animations = {
		Idle = "",
		Walk = "",
		BellSlam = "",
		CrimsonPendulum = "",
		AshEruption = "",
		PhaseRoar = "",
		Death = "",
	},
	Sounds = {
		Telegraph = "",
		BellSlam = "",
		CrimsonPendulum = "",
		AshEruption = "",
		PhaseRoar = "",
		Death = "",
	},
	Textures = {
		SmokeParticle = "",
		AshParticle = "",
		CrackDecal = "",
	},
}

-- Estadísticas generales de combate, navegación y ciclo de vida
VorakConfig.Stats = {
	MaxHealth = 1800,
	WalkSpeed = require(script.Parent.Parent.MovementConfig).BossWalkSpeed,
	AggroRadius = 85,
	DisengageRadius = 115,
	LeashMaxDistanceFromSpawn = 125,

	-- Pathfinding cuando no hay línea de visión directa (recalculando cada 0.4 a 0.6 s)
	PathRecalcMin = 0.4,
	PathRecalcMax = 0.6,
	PathAgentRadius = 4.5,
	PathAgentHeight = 15.0,
	WaypointReachDistance = 5.0,

	-- Pausa breve mínima entre ataques cuando todos están listos
	GlobalAttackCadence = 0.35,
	StateTickInterval = 0.05,

	-- Tiempos de transición de fase y muerte
	PhaseTransitionDuration = 2.5, -- Invulnerable entre 2 y 3 s
	DespawnDelay = 3.5,

	-- Recompensas otorgadas una sola vez por jugador al morir
	Rewards = {
		Gold = 250,
		Fragments = 80,
		Xp = 320,
	},
}

-- Umbrales y modificadores por fase
VorakConfig.Phases = {
	Phase2HealthRatio = 0.60, -- 60% HP
	Phase3HealthRatio = 0.25, -- 25% HP
	Phase3CooldownMultiplier = 0.80, -- En Fase 3 los cooldowns bajan un 20%
	Phase1CrackTransparency = 0.35,
	Phase3CrackTransparency = 0.0,
	Phase1LightBrightness = 1.8,
	Phase3LightBrightness = 4.2,
}

-- Definición declarativa de ataques por fase (cada fase conserva los ataques anteriores)
VorakConfig.Attacks = {
	-- Fase 1 (100% a 60%): Campanazo — golpe vertical frontal
	BellSlam = {
		Id = "BellSlam",
		DisplayName = "Campanazo",
		UnlockPhase = 1,
		TelegraphDuration = 1.0,
		Shape = "Box",
		Damage = 30,
		Cooldown = 3.4,
		TriggerRange = 25.0,
		FallbackHitDelay = 0.20,
		ActiveDuration = 0.42,
		RecoveryDuration = 0.95,
		BoxSize = Vector3.new(13.5, 11.0, 26.0),
		ForwardOffset = 14.0,
		CameraShakeIntensity = 1.15,
		CameraShakeDuration = 0.28,
	} :: AttackConfig,

	-- Fase 2 (60% a 25%): Péndulo carmesí — giro 360° de la cadena alrededor del jefe
	CrimsonPendulum = {
		Id = "CrimsonPendulum",
		DisplayName = "Péndulo Carmesí",
		UnlockPhase = 2,
		TelegraphDuration = 1.2,
		Shape = "Circle",
		Damage = 35,
		Cooldown = 5.2,
		TriggerRange = 21.5,
		FallbackHitDelay = 0.24,
		ActiveDuration = 0.50,
		RecoveryDuration = 1.10,
		Radius = 22.5,
		Height = 11.0,
		CameraShakeIntensity = 1.45,
		CameraShakeDuration = 0.35,
	} :: AttackConfig,

	-- Fase 3 (25% a 0%): Erupción de ceniza — clava la campana invocando círculos eruptivos
	AshEruption = {
		Id = "AshEruption",
		DisplayName = "Erupción de Ceniza",
		UnlockPhase = 3,
		TelegraphDuration = 1.5,
		Shape = "MultiCircle",
		Damage = 45,
		Cooldown = 6.8,
		TriggerRange = 52.0,
		FallbackHitDelay = 0.26,
		ActiveDuration = 0.55,
		RecoveryDuration = 1.35,
		CircleCount = 5,
		CircleRadius = 9.5,
		Height = 14.0,
		SpreadRadius = 26.0,
		CameraShakeIntensity = 1.85,
		CameraShakeDuration = 0.45,
	} :: AttackConfig,
}

-- Orden de prioridad al elegir ataque disponible (prioriza ataques de fases superiores cuando están en rango y fuera de cooldown)
VorakConfig.AttackPriority = {
	"AshEruption",
	"CrimsonPendulum",
	"BellSlam",
} :: { AttackId }

return VorakConfig
