--!strict
-- Configuración de Zabuza (HeavySpinSlash, 30 FPS, 52 muestras de F0 a F51, 1.7 s).
-- Mantener sincronizados los tiempos con los markers del clip publicado en Roblox Studio.

local gameConfig = require(script.Parent.Parent.Config).Game

-- Mismo plano XZ que CombatUtil. La sala puede indicar la altura exacta del suelo.
export type ArenaBounds = {
	Shape: "Circle" | "Rect",
	Center: Vector3,
	FloorY: number?,
	Radius: number?,
	HalfSizeX: number?,
	HalfSizeZ: number?,
}

export type DragonPayload = {
	AttackId: number,
	Origin: Vector3,
	Direction: Vector3,
	EndPosition: Vector3,
	FloorY: number,
	StartTime: number,
	LaunchTime: number,
	Speed: number,
}

return {
	ArenaBounds = {
		Shape = "Circle",
		Center = gameConfig.ArenaCenter,
		FloorY = gameConfig.ArenaCenter.Y - 6,
		Radius = gameConfig.ArenaRadius,
	} :: ArenaBounds,
	ZoneCenterHeight = 3, -- GetZoneBounds coloca el centro tres studs sobre el suelo.
	Id = "NAR_Zabuza_MiniBoss",
	Model = "Zabuza",
	DisplayName = "Zabuza Momochi · Demonio de la Niebla",
	Room = 4,
	GoldReward = 140,
	FragmentReward = 20,
	DirectChallengeHeroLevel = 6,
	Health = 1350,
	Damage = 26,
	WalkSpeed = 20.5,
	AttackRange = 13.5,
	AttackCooldown = 2.1,

	-- Los dos clips de locomoción y los cuatro ataques viven empaquetados en
	-- `ReplicatedStorage.GalleryModels.ZabuzaR15` (no requiere subida a la nube).
	AnimationId = "",
	AnimationDuration = 51 / 30,

	-- Compatibilidad con castConfig en EnemyService (primer impacto del combo).
	StrikeTime = 21 / 30,

	-- Tiempos exactos de los markers (30 FPS, frame 0 en t = 0).
	PrepTime = 12 / 30,      -- PrepPeak (F12): carga espada atrás a dos manos
	SlashHitTime = 21 / 30,  -- HitSlash1 (F21): tajo horizontal frontal
	SpinPeakTime = 31 / 30,  -- SpinPeak (F31): ápice del giro 360° con hoja arriba
	SlamHitTime = 36 / 30,   -- HitSlam2 (F36): corte vertical con espada clavada en el suelo

	-- Parámetros de hitbox (servidor autoritativo).
	SlashRadius = 13.0,
	SlashArcDeg = 165,
	SlashDamageMultiplier = 0.85,
	SlashKnockback = 18,

	SlamRadius = 10.5,
	SlamForwardOffset = 8.0,
	SlamDamageMultiplier = 1.35,
	SlamKnockback = 34,

	-- Segundo ataque: Asesinato Silencioso (`SilentKill`, 30 FPS / 44 frames / 1.45 s).
	SilentStalkTime = 15 / 30,       -- Acecho (F0..F15): agachado, espada baja
	SilentReappearTime = 18 / 30,    -- Desaparición (F15..F18) -> reaparece detrás con espada en alto
	SilentSlashTime = 29 / 30,       -- Pausa de reacción (0.3 s) -> corte diagonal rápido (F29)
	SilentDuration = 43 / 30,        -- Recuperación hasta F43 (espada al hombro)
	SilentTeleportDistance = 4.5,
	SilentInterceptLeadSeconds = 0.32, -- Predicción frontal para cortar a quien corre
	SilentInterceptFrontOffset = 2.6, -- Distancia delante del punto predicho
	SilentSlashRadius = 11.5,
	SilentSlashArcDeg = 160,
	SilentDamageMultiplier = 1.25,
	SilentKnockback = 24,

	-- Tercer ataque: Prisión de Agua (`WaterPrison` / Suirō no Jutsu, 36 frames + hold dinámico).
	WaterPrisonApproachTime = 9 / 30,   -- Aproximación (0.30 s) con espada en la espalda
	WaterPrisonGrabTime = 15 / 30,      -- Agarre (0.50 s): comprobación de alcance
	WaterPrisonDuration = 2.4,          -- Prisión (2.4 s dentro del rango de 2 a 3 s)
	WaterPrisonReleaseTime = 9 / 30,    -- Liberación (0.30 s)
	WaterPrisonImmunitySeconds = 4.5,   -- Inmunidad tras ser liberado (evita chain-grab)
	WaterPrisonGrabRange = 13.5,
	WaterPrisonGrabArcDeg = 150,
	WaterPrisonSphereOffset = 4.8,
	WaterPrisonSphereRadius = 3.8,
	WaterPrisonTickCount = 3,
	WaterPrisonTickDamageMultiplier = 0.38,

	-- Cuarto ataque: Dragón de Agua (`WaterDragon` / Suiryūdan no Jutsu, 43 frames / 1.40 s).
	WaterDragonSeal1Time = 6 / 30,          -- F06 (0.20 s): primer sello
	WaterDragonSeal2Time = 12 / 30,         -- F12 (0.40 s): segundo sello
	WaterDragonChargeTime = 18 / 30,        -- F18 (0.60 s): brazo derecho atrás (vórtice de agua)
	WaterDragonLaunchTime = 27 / 30,        -- F27 (0.90 s): disparo del dragón
	WaterDragonDuration = 42 / 30,          -- F42 (1.40 s): retorno a postura normal
	WaterDragonRange = 72.0,                -- Alcance largo en línea recta (studs)
	WaterDragonSpeed = 68.0,                -- Velocidad de avance del dragón (studs/s)
	WaterDragonScale = 2.25,                -- Escala uniforme global del modelo 3D (sin deformar uniones)
	WaterDragonStretch = 1.0,               -- 1.0 = proporción esculpida uniforme 1:1:1
	WaterDragonHitRadius = 7.2,             -- Radio perforante lateral acorde a la escala 2.25x
	WaterDragonDamageMultiplier = 1.45,     -- Daño directo al atravesar jugadores
	WaterDragonEndBlastRadius = 9.5,        -- Radio de la explosión de ola final
	WaterDragonEndBlastMultiplier = 0.90,   -- Daño de ola final para objetivos no golpeados
	WaterDragonKnockback = 36,              -- Empuje direccional
	WaterDragonRangedTriggerMin = 16.0,     -- Distancia mínima para casteo a distancia en IA
	WaterDragonRangedTriggerMax = 64.0,     -- Distancia máxima para casteo a distancia en IA (acorde al alcance de 72 studs)
	WaterDragonRangedCooldown = 8.0,        -- Enfriamiento mínimo del casteo a distancia (anti-spam)

	-- Consciencia de pelea y cierre de distancia (usa SilentKill/WaterPrison aunque el jugador se aleje).
	ChaseSprintMinDistance = 14.0,
	ChaseSprintMult = 1.30,
	SilentRangedTriggerMin = 12.5,
	SilentRangedTriggerMax = 52.0,
	SilentRangedCooldown = 4.6,
	WaterPrisonLungeMin = 11.5,
	WaterPrisonLungeMax = 23.0,
	WaterPrisonLungeSpeedMult = 2.35,
	WaterPrisonLungeCooldown = 5.4,

	-- Fase 2: Niebla Oculta (Kirigakure no Jutsu) al bajar del 50% de vida.
	Phase2HealthThreshold = 0.50,
	Phase2WalkSpeedMult = 1.22,
	Phase2CooldownMult = 0.80,

	-- Audios de agua subidos en Asset Manager por Aguerope06 (userId: 5689388175).
	-- Nota: conceder permiso al universo 10789141073 (owner 11272439446) en Creator Hub
	-- para que los 3 Sound carguen sin "Requester does not have permission for Asset."
	WaterDragonSounds = {
		Seal = "rbxassetid://9120978251",
		Charge = "rbxassetid://113151412899093",
		Surge = "rbxassetid://90849144745637",
		Impact = "rbxassetid://89211550867423",
		Cancel = "rbxassetid://9119481909",
		-- Rugido al emerger el dragón (Creator Store, 2.12 s, PreloadAsync Success).
		-- Alternativas validadas: 104011232223797 (Dragon roar 1, 2.04 s) | 97158150268464 (Heavenly Dragon roar 2, 6.15 s).
		Roar = "rbxassetid://109312518223078",
	},

	-- Audios secos de Roblox Creator Store (ProSoundEffects + SFX anime verificados).
	-- No requieren permisos adicionales en Team Create ni generan eco artificial.
	Sounds = {
		HeavySpinSlash = {
			Prep = "rbxassetid://9119752176",          -- ProSoundEffects: Sword Whip / Metal Slide Ching
			Slash = "rbxassetid://91292976787376",     -- Anime Sword Slash Impact
			Spin = "rbxassetid://103483955183649",     -- sfx_whoosh_lo_long02 (giro 360° grave)
			SpinHeavy = "rbxassetid://99790434580216", -- Monsoon_magnetic swing 2 (peso metálico/aire)
			Slam = "rbxassetid://101023415320836",     -- JSD Downslam Hit (impacto pesado al suelo)
			SlamMetal = "rbxassetid://9116754863",     -- ProSoundEffects: Metal Plate Concrete Hit
			SlamSub = "rbxassetid://9113551773",       -- ProSoundEffects: Boom Thump Rattling Impacts (sub-bass)
		},
		SilentKill = {
			Stalk = "rbxassetid://9118884310",        -- ProSoundEffects: Searing Bursts Hissing Pass Bys
			Vanish = "rbxassetid://118895819033451",  -- MediumWoosh3
			Reappear = "rbxassetid://84811684053512", -- RingingDraw
			Slash = "rbxassetid://77478121810680",    -- Sword Slay_2
		},
		WaterPrison = {
			Lunge = "rbxassetid://7260423115",   -- Magic Spells CastShort Water Aggressive
			Grab = "rbxassetid://9120585252",    -- ProSoundEffects: Water Splash Big Dive In
			Loop = "rbxassetid://9113604777",    -- ProSoundEffects: Bubble Swells Underwater Pulsing
			Tick = "rbxassetid://9125558051",    -- ProSoundEffects: Fish Movement Burst Bubbles Small
			Release = "rbxassetid://9125703162", -- ProSoundEffects: Water Splash Impact Hit
			Break = "rbxassetid://9119913393",   -- ProSoundEffects: Taillight Break / Glass Smash
		},
		Kirigakure = {
			Trigger = "rbxassetid://73117554236140",   -- Winter Blizzard Wind Gust
			SubDrop = "rbxassetid://9113551773",       -- ProSoundEffects: Boom Thump Rattling Impacts
			AmbienceLoop = "rbxassetid://9125443744",  -- ProSoundEffects: Clouds Swirl Steamy Rumble (36 s)
		},
		Death = {
			Mist = "rbxassetid://9113842633",      -- ProSoundEffects: Cloth Whooshes Pass Bys 3
			SwordDrop = "rbxassetid://9116761333", -- ProSoundEffects: Metal Plate Movement Concrete Hit
		},
		Intro = {
			Sting = "rbxassetid://9125900844", -- ProSoundEffects: Sharpening Blades Metal Shing
		},
		Movement = {
			StepWalk = "rbxassetid://82615619091463", -- Stone Footstep 6 (SFX)
			StepRun = "rbxassetid://135139856111678", -- Land Dirt 2
		},
		Combat = {
			BossHit = "rbxassetid://84911417612526",   -- sfx_hit_block_medium02
			BossGrunt = "rbxassetid://9120417632",     -- ProSoundEffects: Fight Vocals Grunt 25
			Stun = "rbxassetid://9125671758",          -- ProSoundEffects: Sledge Hammer Hit I-Beam Ring
			PlayerHit = "rbxassetid://133951524018082", -- hit_medium_1
		},
	},

	-- Banda sonora oficial de combate (APMOfficial, Roblox Creator Store, licenciada gratis).
	-- Alternativas validadas: 1846799749 (Domination A, 118 s) | 9046503137 (Imminent Closure, 110 s) | 9046412301 (Gekido taiko, 30 s).
	Music = {
		Phase1 = "rbxassetid://9045929119", -- APMOfficial: Ancient Grounds underscore (128.42 s)
		Phase2 = "rbxassetid://9043171221", -- APMOfficial: Battle Divine (114.96 s)
		VictorySting = "rbxassetid://94590027038118", -- APMOfficial: Victorious Journey Sting (7.26 s)
		Phase1Volume = 0.25,
		Phase2Volume = 0.30,
		VictoryVolume = 0.34,
		AmbienceVolume = 0.22,
		IntroVolume = 0.46,
		DuckVolumeMultiplier = 0.74, -- Caída suave (~ -2.6 dB) en slams, rugidos y cambio de fase
		DuckAttackSeconds = 0.10,
		DuckReleaseSeconds = 0.45,
		FadeInSeconds = 1.2,
		CrossfadeSeconds = 1.4,
		FadeOutSeconds = 1.8,
		MaxAudibleDistance = 165,
	},

	-- Texturas custom de agua líquida subidas desde `art/Bosses/Zabuza/VFX/Textures/`
	-- en Asset Manager (`PreloadAsync => Success` en placeId 71010396569731).
	-- IDs previos (Assistant Open Cloud, 2026-12-23):
	--   Stream = 92228514077657, Splash = 104332109998704,
	--   Mist = 128043051489635, WaveRing = 77686137450318.
	WaterDragonTextures = {
		Stream = "rbxassetid://136412761231630",
		Splash = "rbxassetid://118904873323493",
		Mist = "rbxassetid://106958106488133",
		WaveRing = "rbxassetid://127084944223822",
	},

	-- Segmentos 3D articulados del Dragón de Agua (cabeza en -Z -> cola en +Z).
	WaterDragonSegments = {
		{ Name = "head", SpineDist = 0.000, XOffset = 0.0, YOffset = 0.682, Size = Vector3.new(3.377, 5.925, 7.383), MeshId = "rbxassetid://133528093861502", TextureId = "rbxassetid://104426962504783" },
		{ Name = "neck", SpineDist = 2.148, XOffset = 0.0, YOffset = 0.630, Size = Vector3.new(2.351, 3.095, 5.540), MeshId = "rbxassetid://85880508937626", TextureId = "rbxassetid://76183673098490" },
		{ Name = "body_front", SpineDist = 3.541, XOffset = 0.0, YOffset = -0.678, Size = Vector3.new(4.095, 4.219, 5.150), MeshId = "rbxassetid://106668799622743", TextureId = "rbxassetid://82341676838403" },
		{ Name = "body_mid", SpineDist = 5.639, XOffset = 0.0, YOffset = -0.774, Size = Vector3.new(4.253, 4.452, 4.645), MeshId = "rbxassetid://117435692984157", TextureId = "rbxassetid://84180175270279" },
		{ Name = "body_back", SpineDist = 9.673, XOffset = 0.0, YOffset = 0.263, Size = Vector3.new(2.387, 4.181, 8.335), MeshId = "rbxassetid://101956939330944", TextureId = "rbxassetid://100748976653483" },
		{ Name = "tail", SpineDist = 16.517, XOffset = 0.0, YOffset = -0.075, Size = Vector3.new(2.969, 3.442, 7.583), MeshId = "rbxassetid://95539340693501", TextureId = "rbxassetid://126617851931203" },
	},

	MaxVerticalDiff = 6.0,
}
