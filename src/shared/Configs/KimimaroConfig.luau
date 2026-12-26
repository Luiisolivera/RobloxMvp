--!strict
-- Los cuatro ataques usan el reloj del clip a 30 FPS desde F0.
local gameConfig = require(script.Parent.Parent.Config).Game

local arena = require(script.Parent.Parent.ArenaMath)
export type ArenaBounds = arena.Bounds

-- Identificador por lanzador, reloj común y geometría fijada en el servidor.
export type CastPayload = {
	AttackId: number,
	StartTime: number,
	Speed: number,
	Phase2: boolean,
	Bounds: ArenaBounds,
	Index: number?,
	At: number?,
	Radius: number?,
	Distances: {number}?,
}

return {
	ArenaBounds = {
		Shape = "Circle",
		Center = gameConfig.ArenaCenter,
		FloorY = gameConfig.ArenaCenter.Y - 6,
		Radius = gameConfig.ArenaRadius,
	} :: ArenaBounds,
	ZoneCenterHeight = 3,
	Id = "Naruto_Kimimaro_MiniBoss",
	Model = "Kimimaro",
	DisplayName = "Kimimaro · Clan Kaguya",
	Room = 2,
	GoldReward = 125,
	FragmentReward = 18,
	DirectChallengeHeroLevel = 5,
	Health = 1180,
	Damage = 24,
	WalkSpeed = 26.5,
	ChaseSprintMinDistance = 7.5,
	ChaseSprintMult = 1.38,
	AttackRange = 8.8,
	AttackCooldown = 0.18,

	-- Variable única para ajustar la velocidad completa del ataque (animación, hitboxes, VFX, SFX y pausa vulnerable).
	WillowDanceSpeed = 1.15,

	-- Los clips Walk_Agile, Run_Ninja, WillowDance, CamelliaDance, TenFingerBullets y BrackenDance viven empaquetados en
	-- `ReplicatedStorage.GalleryModels.KimimaroR15`.
	AnimationId = "",
	AnimationDuration = 81 / 30, -- 2.70 s a velocidad 1.0

	-- Alcance, recarga y seguimiento agresivo durante el combo.
	WillowDanceRange = 8.5,
	WillowDanceCooldown = 1.2,
	WillowReleaseTime = 66 / 30,  -- F66: suelta al jefe apenas concluye el giro 360° (sin pausa muerta)
	ComboStepDistance = 6.5,      -- Avance marcial real entre golpes para alcanzar objetivos en carrera
	ComboMaxTrackDistance = 24.0, -- Si el jugador huye muy lejos, corta el combo limpiamente
	MaxVerticalDiff = 6.0,
	StrikeTime = 15 / 30,

	-- Tiempos exactos de los markers (30 FPS, frame 0 en t = 0, escalados por WillowDanceSpeed).
	BoneEmergeTime = 2 / 30,       -- F02 (0.07 s): brotan los huesos largos de ambos brazos
	PrepEndTime = 10 / 30,         -- F10 (0.33 s): fin de aviso / guardia baja
	Hit1Time = 15 / 30,            -- F15 (0.50 s): estocada derecha (Hit1Thrust)
	Hit2Time = 28 / 30,            -- F28 (0.93 s): corte cruzado izquierdo (Hit2CrossSlash)
	Hit3Time = 43 / 30,            -- F43 (1.43 s): golpe girando (Hit3SpinStrike)
	Hit4Time = 56 / 30,            -- F56 (1.87 s): giro completo 360° (Hit4FullSpin)
	VulnerableStartTime = 64 / 30, -- F64 (2.13 s): inicio de la pausa vulnerable (hasta F81 = 2.70 s)

	-- Geometría y daño de los 4 golpes (servidor autoritativo, 1 impacto por golpe y jugador).
	Hit1Radius = 8.0,
	Hit1ArcDeg = 95,
	Hit1DamageMultiplier = 0.85,
	Hit1Knockback = 12,

	Hit2Radius = 8.2,
	Hit2ArcDeg = 175,
	Hit2DamageMultiplier = 1.00,
	Hit2Knockback = 16,

	Hit3Radius = 8.4,
	Hit3ArcDeg = 250,
	Hit3DamageMultiplier = 1.05,
	Hit3Knockback = 18,

	Hit4Radius = 8.5,
	Hit4ArcDeg = 360,
	Hit4DamageMultiplier = 1.35,
	Hit4Knockback = 28,

	-- Dimensiones visuales de los huesos largos que emergen desde el puño de cada brazo de bloque.
	BoneBladeLength = 3.2,
	BoneBladeSecondaryLength = 2.5,

	-- Segundo ataque: "Danza de la Camelia" (Tsubaki no Mai).
	-- Mantener sincronizados los tiempos con `art/Bosses/Kimimaro/Motion/MotionManifest.json` (30 FPS, F0..F96 = 3.20 s).
	CamelliaDanceSpeed = 1.25,
	CamelliaDuration = 96 / 30, -- 3.20 s a velocidad 1.0
	CamelliaCooldown = 1.4,
	CamelliaReleaseTime = 84 / 30, -- F84: suelta al jefe al retraer la espada (sin pausa muerta)
	CamelliaRangedTriggerMin = 9.5,
	CamelliaRangedTriggerMax = 22.0,
	CamelliaRangedCooldown = 4.2, -- Anti-spam como cierre de distancia (estilo Zabuza)
	CamelliaLungeDistance = 13.5,
	CamelliaStepDistance = 8.0,
	CamelliaMaxTrackDistance = 30.0,

	-- Tiempos exactos de los markers de Danza de la Camelia (30 FPS, escalados por CamelliaDanceSpeed).
	CamelliaSwordPullTime = 12 / 30,       -- F12 (0.40 s): agarre y extracción desde el hombro izquierdo
	CamelliaSwordDrawnTime = 36 / 30,      -- F36 (1.20 s): espada desenvainada y lista para embestir
	CamelliaThrustTime = 48 / 30,          -- F48 (1.60 s): estocada perforante (ThrustHit)
	CamelliaCrescentWindupTime = 64 / 30,  -- F64 (2.13 s): preparación baja cruzada (CrescentWindup)
	CamelliaCrescentTime = 72 / 30,        -- F72 (2.40 s): gran corte media luna (CrescentHit)
	CamelliaVulnerableStartTime = 84 / 30, -- F84 (2.80 s): inicio de la pausa vulnerable (hasta F96 = 3.20 s)

	-- Hitboxes y daño de Danza de la Camelia (servidor autoritativo, 1 impacto por golpe y jugador).
	CamelliaThrustRadius = 10.5,
	CamelliaThrustArcDeg = 72,
	CamelliaThrustDamageMultiplier = 1.10,
	CamelliaThrustKnockback = 16,

	CamelliaCrescentRadius = 9.2,
	CamelliaCrescentArcDeg = 235,
	CamelliaCrescentDamageMultiplier = 1.35,
	CamelliaCrescentKnockback = 26,

	-- Longitud visual de la espada de hueso en la mano derecha.
	CamelliaSwordLength = 4.8,

	-- Tercer ataque: "Diez Dedos Perforantes" (Teshi Sendan).
	-- Mantener sincronizados los tiempos con `art/Bosses/Kimimaro/Motion/MotionManifest.json` (30 FPS, F0..F108 = 3.60 s).
	TenFingerSpeed = 1.22,
	TenFingerDuration = 108 / 30, -- 3.60 s a velocidad 1.0
	TenFingerCooldown = 2.8,
	TenFingerReleaseTime = 82 / 30, -- F82: suelta al jefe tras el retroceso de la ráfaga 3
	-- A distancia se limita con TenFingerRangedCooldown (estilo Zabuza) para obligarlo a acercarse.
	TenFingerRangedTriggerMin = 11.0,
	TenFingerRangedTriggerMax = 54.0,
	TenFingerRangedCooldown = 7.5,
	TenFingerRange = 60.0,
	TenFingerMuzzleOffset = 1.4,
	TenFingerBulletSpeed = 82.0,
	TenFingerBulletHitRadius = 2.1,
	TenFingerMaxTrackDistance = 62.0,

	-- Tiempos exactos de los markers de Diez Dedos Perforantes (30 FPS, escalados por TenFingerSpeed).
	TenFingerChargeStartTime = 14 / 30,     -- F14 (0.47 s): aura violeta + brillo en puntas de dedos
	TenFingerVolley1LockTime = 20 / 30,     -- F20 (0.67 s): fija puntería y muestra telégrafo ráfaga 1
	TenFingerVolley1Time = 32 / 30,         -- F32 (1.07 s): ráfaga 1 (5 balas de hueso)
	TenFingerVolley2LockTime = 40 / 30,     -- F40 (1.33 s): fija puntería y muestra telégrafo ráfaga 2
	TenFingerVolley2Time = 48 / 30,         -- F48 (1.60 s): ráfaga 2 (5 balas de hueso)
	TenFingerVolley3LockTime = 56 / 30,     -- F56 (1.87 s): fija puntería y muestra telégrafo ráfaga 3
	TenFingerVolley3Time = 68 / 30,         -- F68 (2.27 s): ráfaga 3 remate (5 balas de hueso)
	TenFingerVulnerableStartTime = 86 / 30, -- F86 (2.87 s): baja los brazos y pausa vulnerable

	-- Ángulos en grados de cada ráfaga (compartidos entre servidor y VFX para alineación 1:1).
	TenFingerVolley1Angles = { -14, -7, 0, 7, 14 },
	TenFingerVolley2Angles = { -11, -5.5, 0, 5.5, 11 },
	TenFingerVolley3Angles = { -17, -8.5, 0, 8.5, 17 },

	-- Daño y empuje por ráfaga (máximo 1 impacto por jugador y por ráfaga).
	TenFingerVolley1DamageMultiplier = 0.65,
	TenFingerVolley2DamageMultiplier = 0.65,
	TenFingerVolley3DamageMultiplier = 0.85,
	TenFingerVolley1Knockback = 10,
	TenFingerVolley2Knockback = 10,
	TenFingerVolley3Knockback = 16,

	-- Cuarto ataque: "Danza del Helecho" (Sawarabi no Mai) — Ultimate de arena completa.
	-- Erupcionan púas gigantes directamente bajo cada héroe obligando a usar Dash mientras Kimimaro ya persigue.
	-- Mantener sincronizados los tiempos con `art/Bosses/Kimimaro/Motion/MotionManifest.json` (30 FPS, F0..F150 = 5.00 s).
	BrackenDanceSpeed = 1.50,
	BrackenDanceDuration = 150 / 30, -- 5.00 s a velocidad 1.0
	BrackenDanceCooldown = 14.0,
	BrackenTriggerMax = 60.0,

	-- Tiempos exactos de los markers de Danza del Helecho (30 FPS, escalados por BrackenDanceSpeed).
	BrackenFlameIgniteTime = 6 / 30,       -- F06 (0.20 s): fuego blanco en mano derecha
	BrackenPalmSlamTime = 36 / 30,         -- F36 (1.20 s): palma derecha golpea el suelo (0.80 s real a 1.5x)
	BrackenCracksExpandTime = 42 / 30,     -- F42 (1.40 s): grietas brillantes recorren toda la arena
	BrackenWave1Time = 54 / 30,            -- F54 (1.80 s): erupción visual anillo interior
	BrackenWave2Time = 66 / 30,            -- F66 (2.20 s): erupción visual anillo medio
	BrackenWave3Time = 78 / 30,            -- F78 (2.60 s): erupción visual anillo exterior
	BrackenStandUpTime = 84 / 30,          -- F84 (2.80 s): apaga fuego y se levanta sereno
	BrackenReleaseTime = 96 / 30,          -- F96 (3.20 s): se libera y persigue mientras las últimas púas estallan
	BrackenVulnerableStartTime = 114 / 30, -- F114 (3.80 s): referencia visual
	BrackenShatterTime = 120 / 30,         -- F120: estallido del bosque central (ForestShatter)

	-- Radios concéntricos heredados (compatibilidad) + parámetros de erupción dirigida bajo héroes.
	BrackenWave1Min = 0.0,
	BrackenWave1Max = 14.5,
	BrackenWave2Min = 11.0,
	BrackenWave2Max = 19.5,
	BrackenWave3Min = 18.0,
	BrackenWave3Max = 60.0,

	BrackenCenterRadius = 14.5,           -- Anillo central en F54, al brotar la primera oleada visual
	BrackenTargetWaves = 3,               -- 3 erupciones dirigidas bajo cada héroe en todo el mapa
	BrackenFirstTargetDelay = 0.05,       -- Avisos dirigidos en segundos reales desde la palma
	BrackenTargetWaveInterval = 0.62,     -- Cadencia entre oleadas dirigidas (la 3.ª estalla mientras Kimimaro ya corre)
	BrackenTargetRadius = 11.0,           -- Radio 11 studs (22 diámetro): exige Dash en 0.52 s
	BrackenTargetTelegraphTime = 0.52,    -- Telégrafo justo para reaccionar con Dash
	BrackenTargetHoldTime = 1.65,         -- Permanencia de las púas antes de estallar en fragmentos
	BrackenTargetLeadSeconds = 0.14,      -- Predicción ligera de movimiento
	BrackenTargetDamageMultiplier = 1.15, -- Daño por impacto dirigido (máximo 2 por jugador)
	BrackenCenterDamageMultiplier = 1.35, -- Daño del anillo central
	BrackenMaxHitsPerPlayer = 2,

	-- Daño y empuje del bosque de huesos.
	BrackenDamageMultiplier = 1.65,
	BrackenKnockback = 30,

	-- Fase 2 (Sello Maldito / Danza del Helecho) al bajar del 50% de vida.
	Phase2HealthThreshold = 0.50,
	Phase2WalkSpeedMult = 1.16,
	Phase2CooldownMult = 0.78,
	Phase2AttackSpeedMult = 1.12,

	-- Texturas PNG propias de Danza del Sauce (subidas y verificadas en Place 71010396569731).
	WillowDanceTextures = {
		SlashArc = "rbxassetid://122342975082245",
		PierceStar = "rbxassetid://93678381423661",
		RadialBurst = "rbxassetid://87452603318516",
		BoneShard = "rbxassetid://73147608124783",
	},

	-- Audios verificados en Studio (Creator Store gratuitos, PreloadAsync Success) diferenciados por ataque.
	-- Para usar los .wav exactos y masterizados extraídos de los videos (`art/Bosses/Kimimaro/Audio/`),
	-- súbelos en Asset Manager (universeId 10789141073) y pega los IDs en `TenFinger.Custom*` y `Bracken.Custom*`.
	Sounds = {
		-- Ataque 1: Danza del Sauce (hueso orgánico + estocada rápida + cortes ágiles + ciclón 360°)
		BoneEmerge = "rbxassetid://9113542363",            -- ProSoundEffects: Bone Cracks 10 (0.59 s, hueso seco)
		BoneEmergeEdge = "rbxassetid://9119559518",        -- ProSoundEffects: Squishy Bone Cracks 5 (0.79 s, brote orgánico)
		RightThrust = "rbxassetid://132487795891509",      -- WHOOSH_Air_Blade_RR4_mono (0.41 s, silbido afilado)
		RightThrustImpact = "rbxassetid://139292334907410",-- Spear Thrust V1 (0.67 s, estocada seca)
		LeftCrossSlash = "rbxassetid://74215939319319",    -- Katana Slash Wind 1 (1.08 s, corte diagonal)
		LeftCrossBone = "rbxassetid://137212568357148",    -- hit_bone_crack01 (0.42 s, chasquido óseo)
		SpinStrike = "rbxassetid://85965765584049",        -- Katana Slash Wind 4 (1.24 s, giro cortante)
		SpinBurst = "rbxassetid://106025163621068",        -- Slash - Swing - Sword - Wind (0.99 s, remate aéreo)
		FullSpin = "rbxassetid://9116426650",              -- ProSoundEffects: Magic Transformation Oscillating Flutter (3.36 s, ciclón)
		FullSpinHeavy = "rbxassetid://125132253621935",    -- Sword Whoosh Slash (1.25 s, tajo 360°)
		FullSpinImpact = "rbxassetid://81133751975280",    -- ground slam hard sfx (2.43 s, impacto final)
		FullSpinSub = "rbxassetid://9113542386",           -- ProSoundEffects: Bone Cracks 9 (0.90 s, crujido ciclón)
		Vulnerable = "rbxassetid://9113542363",            -- ProSoundEffects: Bone Cracks 10 (0.59 s, retracción sutil)
		Death = "rbxassetid://70401242195062",             -- cracking-bones-fracture (1.61 s)
		DeathDebris = "rbxassetid://9125869797",           -- ProSoundEffects: Rock Drops Smashes 7 (1.08 s)
		-- Ataque 2: Danza de la Camelia (aura lila + extracción de columna-espada + estocada + media luna 245°)
		Camellia = {
			AuraStart = "rbxassetid://119638010243036",    -- charge_aura (2.95 s, aura anime)
			SwordPull = "rbxassetid://9119559518",         -- ProSoundEffects: Squishy Bone Cracks 5 (0.79 s, extracción ósea)
			SwordEdge = "rbxassetid://106990193581136",    -- Bleach - Sword unsheathe (0.98 s, desenvaine anime)
			SwordReady = "rbxassetid://140410514403093",   -- Sword Unsheathe 01 (1.19 s)
			ThrustWhoosh = "rbxassetid://139292334907410", -- Spear Thrust V1 (0.67 s, embestida veloz)
			ThrustImpact = "rbxassetid://140277245983305", -- sword slash and impact (1.63 s, impacto perforante)
			CrescentWhoosh = "rbxassetid://140180249061198", -- Katana Slash Wind 2 (1.41 s, barrido amplio)
			CrescentSlash = "rbxassetid://132229200249172",-- Katana Slash 3 SFX (2.81 s, gran corte media luna)
			CrescentSub = "rbxassetid://81133751975280",   -- ground slam hard sfx (2.43 s, onda grave)
			Vulnerable = "rbxassetid://140410514403093",   -- Sword Unsheathe 01 (retracción suave)
		},
		-- Ataque 3: Diez Dedos Perforantes (slots Custom* para los .wav del video + fallback Creator Store inmediato)
		TenFinger = {
			CustomCharge = "rbxassetid://121902085521658",      -- art/Bosses/Kimimaro/Audio/Kimimaro_TenFinger_Charge.wav
			CustomVolley1 = "rbxassetid://81454605376887",      -- art/Bosses/Kimimaro/Audio/Kimimaro_TenFinger_Volley1.wav
			CustomVolley2 = "rbxassetid://80121254608457",      -- art/Bosses/Kimimaro/Audio/Kimimaro_TenFinger_Volley2.wav
			CustomVolley3 = "rbxassetid://85606172967703",      -- art/Bosses/Kimimaro/Audio/Kimimaro_TenFinger_Volley3.wav
			AuraStart = "rbxassetid://9114446852",         -- ProSoundEffects: Fire Whoosh 15 (0.83 s, ignición aura azul)
			Charge = "rbxassetid://119638010243036",       -- charge_aura (2.95 s, carga de energía)
			ChargeBone = "rbxassetid://9113542363",        -- ProSoundEffects: Bone Cracks 10 (0.59 s, dedos preparándose)
			FireCrack = "rbxassetid://137212568357148",    -- hit_bone_crack01 (0.42 s, disparo seco de hueso)
			FireWhoosh = "rbxassetid://121306762149693",   -- fireball launch (0.53 s, salida ígnea veloz)
			FirePunch = "rbxassetid://9114444125",         -- ProSoundEffects: Fire Whoosh 6 (0.50 s, ráfaga flama azul)
			FireFinisherCrack = "rbxassetid://9113542386", -- ProSoundEffects: Bone Cracks 9 (0.90 s, descarga múltiple)
			FireFinisher = "rbxassetid://9114444126",      -- ProSoundEffects: Fire Whoosh 7 (0.93 s, explosión flama remate)
			Vulnerable = "rbxassetid://9114446183",        -- ProSoundEffects: Fire Whoosh 2 (0.72 s, disipación suave)
		},
		-- Ataque 4: Danza del Helecho (slots Custom* para los .wav del video + fallback Creator Store inmediato)
		Bracken = {
			CustomFlameIgnite = "rbxassetid://116485136842664", -- art/Bosses/Kimimaro/Audio/Kimimaro_Bracken_FlameIgnite.wav
			CustomPalmSlam = "rbxassetid://112766191577431",    -- art/Bosses/Kimimaro/Audio/Kimimaro_Bracken_PalmSlam.wav
			CustomWaveErupt = "rbxassetid://83406250957556",    -- art/Bosses/Kimimaro/Audio/Kimimaro_Bracken_WaveErupt.wav
			CustomZoneErupt = "rbxassetid://94924132174681",    -- art/Bosses/Kimimaro/Audio/Kimimaro_Bracken_ZoneErupt.wav
			CustomShatter = "rbxassetid://94527010220510",      -- art/Bosses/Kimimaro/Audio/Kimimaro_Bracken_Shatter.wav
			FlameIgnite = "rbxassetid://9114446183",       -- ProSoundEffects: Fire Whoosh 2 (0.72 s, encendido fuego blanco)
			PalmSlam = "rbxassetid://74149238738530",      -- Ground Slam Impact Shockwave (2.19 s, golpe sísmico)
			PalmSub = "rbxassetid://9113222322",           -- ProSoundEffects: Avalanche Rumble 8 (4.99 s, temblor profundo)
			CrackSpread = "rbxassetid://131658899626441",  -- Audio/ground line crack (4.17 s, grietas en suelo)
			WaveErupt = "rbxassetid://82200196123444",     -- Earth_Spike_target2 (0.64 s, brote de púa)
			WaveRock = "rbxassetid://18606089065",         -- Audio/jujutsu rock smash 4 (1.61 s, ruptura de tierra)
			WaveRumble = "rbxassetid://9113540587",        -- ProSoundEffects: Bone Cracks 2 (1.13 s, crujido óseo masivo)
			Shatter = "rbxassetid://103615926684206",      -- DBSZ - Rock Crumbling (2.61 s, colapso del bosque)
			ShatterDust = "rbxassetid://9113546532",       -- ProSoundEffects: Bone Cracks 29 (1.35 s, huesos rompiéndose)
		},
		Movement = {
			StepWalk = "rbxassetid://82615619091463",      -- Stone Footstep 6 (SFX)
			StepRun = "rbxassetid://135139856111678",      -- Land Dirt 2
		},
		Combat = {
			BossHit = "rbxassetid://84911417612526",       -- sfx_hit_block_medium02
			BossGrunt = "",                                -- Sin sonido retro al recibir impacto
			Stun = "rbxassetid://9125671758",              -- Metal Impact Sledge Hammer Hit
			PlayerHit = "rbxassetid://133951524018082",    -- hit_medium_1
		},
	},

	-- Banda sonora dinámica de combate (Creator Store oficial: DistrokidOfficial + APMOfficial, verificada en Studio).
	-- Alternativas validadas: 81644581161031 (Storm of the Shogun, 181 s) | 81035874477631 (Thunder over Kyoto, 193 s) | 90151190692214 (Blades in Motion, 214 s).
	Music = {
		Phase1 = "rbxassetid://81047137733428",      -- DistrokidOfficial: Japanese Shamisen Battle Samurai Rising Blade (177.31 s)
		Phase2 = "rbxassetid://130049042594635",     -- DistrokidOfficial: Last Stand of the Shogun (193.48 s)
		IntroSting = "rbxassetid://9045743266",      -- APMOfficial: A Blink of the Eye sting b (8.83 s)
		VictorySting = "rbxassetid://94590027038118",-- APMOfficial: Victorious Journey Sting (7.26 s)
		Phase1Volume = 0.24,                         -- Punto medio claro: presente sin tapar cortes ni huesos
		Phase2Volume = 0.29,                         -- Sube intensidad en Fase 2 manteniendo legibilidad de SFX
		IntroVolume = 0.30,
		VictoryVolume = 0.30,
		DuckVolumeMultiplier = 0.68,                 -- Caída musical suave (~ -3.3 dB) en remates y Bosque de Huesos
		DuckAttackSeconds = 0.12,
		DuckReleaseSeconds = 0.65,
		FadeInSeconds = 1.4,
		CrossfadeSeconds = 1.6,
		FadeOutSeconds = 1.8,
		MaxAudibleDistance = 165,
	},
}
