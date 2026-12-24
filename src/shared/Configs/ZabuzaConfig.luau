--!strict
-- Configuración del ataque principal de Zabuza (`Zabuza_HeavySpinSlash`, 30 FPS / 51 frames / 1.7 s).
-- Mantener sincronizados los tiempos con los markers del clip publicado en Roblox Studio.

return {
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

	-- Los clips (`Walk_Agile`, `Run_Ninja`, `HeavySpinSlash`) viven empaquetados en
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

	-- Audios opcionales de agua (sin voz). Subir los .wav de `art/Bosses/Zabuza/Audio/`
	-- en Roblox Asset Manager (universeId: 10789141073) y pegar aquí sus `rbxassetid://`.
	WaterDragonSounds = {
		Charge = "",
		Surge = "",
		Impact = "",
	},

	-- Texturas de agua líquida (fallbacks nativos activos mientras Roblox termina de
	-- procesar/moderar las 4 texturas custom subidas desde `art/Bosses/Zabuza/VFX/Textures/`).
	-- IDs custom subidos para reactivar cuando terminen de procesarse:
	--   Stream   = "rbxassetid://92228514077657"
	--   Splash   = "rbxassetid://104332109998704"
	--   Mist     = "rbxassetid://128043051489635"
	--   WaveRing = "rbxassetid://77686137450318"
	WaterDragonTextures = {
		Stream = "rbxasset://textures/particles/explosion01_implosion_main.dds",
		Splash = "rbxasset://textures/particles/sparkles_main.dds",
		Mist = "rbxasset://textures/particles/smoke_main.dds",
		WaveRing = "rbxasset://textures/particles/explosion01_shockwave_main.dds",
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
