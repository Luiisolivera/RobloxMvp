--!strict
-- Datos puros de diseño, plantillas de escenarios, coordenadas, paleta y perfiles de iluminación
-- para el escenario NO LINEAL de Kimimaro (Claro de Flores y Bosque de Huesos),
-- basado en KIMIMARO1.jpg, KIMIMARO2.jpg y KIMIMARO3.jpg.
--
-- Estructura no lineal estilo Hades (homóloga a Zabuza):
--   * 7 antesalas (pasos 1..7) antes del minijefe Kimimaro (cámara 8).
--   * En cada antesala (1..6) aparecen aleatoriamente 1, 2 o 3 puertas con carteles
--     que indican qué habilidad específica sube +1 nivel al cruzarla y el escenario destino.
--   * La antesala 7 siempre abre 1 puerta hacia el Altar del Helecho (Kimimaro, cámara 8).
--   * 6 escenarios de combate distintos + 4 cámaras de evento VACÍAS (Mercader, Aliado,
--     Santuario, Claro de Reliquias) + 1 arena final de minijefe Kimimaro con portal 3D a Gaara.
--   * Cada cámara se instancia dinámicamente sobre Origin al elegir su puerta,
--     manteniendo escena limpia (sin animales ni efectos ambientales que sobrecarguen).
--
-- Sistema de coordenadas local: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

export type ChamberCategory = "Combat" | "Event" | "Boss"
export type EventKind = "Merchant" | "HelperNPC" | "Shrine" | "CustomEvent"
export type ZoneShape = "Rect" | "Circle"
export type GateStyle = "Combat" | "Event" | "BossKimimaro"

export type VisualPreset =
	"Combat_ClaroFlores"
	| "Combat_AvenidaCostillas"
	| "Combat_SantuarioHuesos"
	| "Combat_RotondaColmillos"
	| "Combat_BarrancoQuebrado"
	| "Combat_ArboledaBambu"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioHelecho"
	| "Event_ClaroReliquias"
	| "Boss_KimimaroAltar"

export type DoorBayDef = {
	Index: number, -- 1 = Izquierda (-X), 2 = Frente (+F), 3 = Derecha (+X)
	X: number,
	F: number,
	YawDeg: number,
	Width: number,
	Side: ("Left" | "Front" | "Right")?,
	ElevatedY: number?, -- Desplazamiento vertical opcional para puertas en escalón
}

export type DoorOffer = {
	DoorIndex: number, -- Índice de bahía física (1..3)
	Slot: Types.UpgradableSlot, -- Habilidad que sube +1 nivel al cruzar esta puerta
	Title: string, -- Ej: "Habilidad 2: Rasengan"
	SubTitle: string, -- Ej: "Al pasar esta puerta: +1 Nivel"
	TargetTemplateId: string, -- Plantilla destino aleatoria
	TargetCategory: ChamberCategory,
	TargetDisplayName: string,
	EventKind: EventKind?,
	AccentColor: Color3,
}

export type SpawnPointDef = {
	X: number,
	F: number,
}

export type ZoneDef = {
	Id: string,
	DisplayName: string,
	ShortName: string,
	Category: ChamberCategory,
	EventKind: EventKind?,
	Shape: ZoneShape,
	MinX: number,
	MaxX: number,
	MinF: number,
	MaxF: number,
	CenterX: number,
	CenterF: number,
	Radius: number?,
	EntryF: number,
	EntryWidth: number?,
	VisualPreset: VisualPreset,
	LightingPreset: string,
	DoorBays: { DoorBayDef },
	EnemySpawns: { SpawnPointDef },
	EventSpot: SpawnPointDef?,
	EventDescription: string?,
}

export type ZoneLightingProfile = {
	ClockTime: number,
	Brightness: number,
	Ambient: Color3,
	OutdoorAmbient: Color3,
	FogColor: Color3,
	AtmosphereDensity: number,
	AtmosphereHaze: number,
	CloudCover: number,
}

local KimimaroLayout = {}

-- Origen desplazado lejos de DemoMap (0), Naruto/Pain (2000), Zabuza (4000) y Gaara (8000)
KimimaroLayout.DEFAULT_ORIGIN = Vector3.new(6000, 0, 0)

-- Superficie base del Terrain (FillBlock hasta Y=0 con voxel de 4 studs deja la cara superior en Y=2)
KimimaroLayout.GROUND_Y = 2
KimimaroLayout.BOSS_MOUND_HEIGHT = 4.2

-- Semilla determinista para los props procedurales
KimimaroLayout.SEED = 2039

-- Mantiene las mallas 3D de Hunyuan ya calibradas en Studio (01_rift_portal_arch, árboles, rocas musgosas, etc.)
KimimaroLayout.USE_HUNYUAN_MESHES = true

-- Estructura de progresión: 7 antesalas + Cámara 8 (Minijefe Kimimaro)
KimimaroLayout.TOTAL_ANTECHAMBERS = 7
KimimaroLayout.TOTAL_CHAMBERS = 8
KimimaroLayout.BOSS_ROUND = 8
KimimaroLayout.BOSS_TEMPLATE_ID = "Boss_KimimaroAltar"
KimimaroLayout.DEFAULT_START_TEMPLATE_ID = "Combat_ClaroFlores"

-- Paleta luminosa de bosque y hueso marfil inspirada en KIMIMARO1–3.jpg
KimimaroLayout.Palette = {
	-- Pradera y tierra
	MeadowGreen = Color3.fromRGB(118, 166, 78),
	MeadowBright = Color3.fromRGB(142, 186, 92),
	MeadowDark = Color3.fromRGB(78, 118, 56),
	ForestFloor = Color3.fromRGB(64, 96, 52),
	DirtPath = Color3.fromRGB(178, 146, 102),
	DirtDark = Color3.fromRGB(140, 110, 74),
	CliffEarth = Color3.fromRGB(122, 98, 72),
	CliffShade = Color3.fromRGB(92, 74, 56),
	-- Árboles y vegetación
	TrunkWood = Color3.fromRGB(108, 82, 58),
	TrunkDark = Color3.fromRGB(78, 58, 42),
	CanopyDark = Color3.fromRGB(58, 104, 58),
	CanopyMid = Color3.fromRGB(84, 134, 68),
	CanopyLight = Color3.fromRGB(116, 162, 82),
	FlowerWhite = Color3.fromRGB(246, 246, 236),
	FlowerYellow = Color3.fromRGB(250, 228, 126),
	FlowerLavender = Color3.fromRGB(214, 210, 246),
	FlowerCenter = Color3.fromRGB(244, 214, 104),
	-- Huesos (protagonistas visuales de Kimimaro)
	BoneIvory = Color3.fromRGB(234, 226, 206),
	BoneMid = Color3.fromRGB(214, 202, 178),
	BoneJoint = Color3.fromRGB(168, 156, 134),
	BoneShade = Color3.fromRGB(186, 176, 154),
	-- Piedra musgosa / madera de eventos
	MossStone = Color3.fromRGB(126, 128, 118),
	MossStoneDark = Color3.fromRGB(86, 90, 82),
	MossAccent = Color3.fromRGB(96, 138, 66),
	WoodLight = Color3.fromRGB(154, 124, 88),
	WoodMid = Color3.fromRGB(124, 94, 64),
	WoodDark = Color3.fromRGB(86, 62, 42),
	-- Sellos, faroles y portal hacia Gaara (vórtice de arena dorada de KIMIMARO3.jpg)
	SealSealed = Color3.fromRGB(224, 92, 68),
	SealOpen = Color3.fromRGB(106, 232, 146),
	PortalGold = Color3.fromRGB(255, 198, 84),
	PortalAmber = Color3.fromRGB(238, 152, 52),
	PortalCoreLight = Color3.fromRGB(255, 238, 178),
	PortalDormant = Color3.fromRGB(58, 56, 52),
	LanternWarm = Color3.fromRGB(255, 212, 134),
	CampfireGlow = Color3.fromRGB(255, 166, 74),
	EventGold = Color3.fromRGB(255, 206, 98),
	-- Colores distintivos para los carteles y sellos según la habilidad que mejora la puerta
	SlotPassive = Color3.fromRGB(76, 232, 184),
	SlotSkill1 = Color3.fromRGB(88, 200, 255),
	SlotSkill2 = Color3.fromRGB(255, 184, 69),
	SlotUltimate = Color3.fromRGB(210, 110, 255),
}

-- Metadatos legibles en español por slot de habilidad
KimimaroLayout.SlotMeta = {
	Passive = {
		Label = "Pasiva",
		KeyHint = "F",
		Color = KimimaroLayout.Palette.SlotPassive,
	},
	Skill1 = {
		Label = "Habilidad 1",
		KeyHint = "Q",
		Color = KimimaroLayout.Palette.SlotSkill1,
	},
	Skill2 = {
		Label = "Habilidad 2",
		KeyHint = "E",
		Color = KimimaroLayout.Palette.SlotSkill2,
	},
	Ultimate = {
		Label = "Definitiva",
		KeyHint = "R",
		Color = KimimaroLayout.Palette.SlotUltimate,
	},
} :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

-- Nombres lógicos de los 8 pasos del recorrido (7 antesalas + Cámara 8 = Kimimaro)
KimimaroLayout.RoundZones = {
	"Kimimaro_S1",
	"Kimimaro_S2",
	"Kimimaro_S3",
	"Kimimaro_S4",
	"Kimimaro_S5",
	"Kimimaro_S6",
	"Kimimaro_S7",
	"Kimimaro_S8",
}

-- Pools de plantillas por categoría para selección aleatoria sin repeticiones inmediatas
KimimaroLayout.CombatTemplateIds = {
	"Combat_ClaroFlores",
	"Combat_AvenidaCostillas",
	"Combat_SantuarioHuesos",
	"Combat_RotondaColmillos",
	"Combat_BarrancoQuebrado",
	"Combat_ArboledaBambu",
}

KimimaroLayout.EventTemplateIds = {
	"Event_Mercader",
	"Event_RefugioAliado",
	"Event_SantuarioHelecho",
	"Event_ClaroReliquias",
}

KimimaroLayout.AllTemplateIds = {
	"Combat_ClaroFlores",
	"Combat_AvenidaCostillas",
	"Combat_SantuarioHuesos",
	"Combat_RotondaColmillos",
	"Combat_BarrancoQuebrado",
	"Combat_ArboledaBambu",
	"Event_Mercader",
	"Event_RefugioAliado",
	"Event_SantuarioHelecho",
	"Event_ClaroReliquias",
	"Boss_KimimaroAltar",
}

-- Genera spawns enemigos en elipse segura garantizando distancia >= 34 studs respecto a EntryF
local function rectEnemySpawns(
	halfX: number,
	entryF: number,
	maxF: number,
	insetX: number,
	insetF: number,
	count: number
): { SpawnPointDef }
	local list: { SpawnPointDef } = {}
	local minSpawnF = math.min(maxF - insetF, entryF + 34)
	local midF = (minSpawnF + (maxF - insetF)) * 0.5
	local rx = math.max(12, halfX - insetX)
	local rf = math.max(10, ((maxF - insetF) - minSpawnF) * 0.5)
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + 0.35
		table.insert(list, {
			X = math.cos(ang) * rx,
			F = midF + math.sin(ang) * rf,
		})
	end
	return list
end

local function circleEnemySpawns(centerF: number, radius: number, entryF: number, inset: number, count: number): { SpawnPointDef }
	local list: { SpawnPointDef } = {}
	local r = math.max(14, radius - inset)
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + 0.4
		local px = math.cos(ang) * r
		local pf = centerF + math.sin(ang) * r
		if math.sqrt(px * px + (pf - entryF) * (pf - entryF)) < 36 then
			pf = math.min(centerF + r, entryF + 38)
		end
		table.insert(list, { X = px, F = pf })
	end
	return list
end

local function threeSideDoorBays(
	halfW: number,
	frontF: number,
	leftF: number,
	rightF: number,
	doorW: number,
	frontElevY: number?
): { DoorBayDef }
	return {
		{ Index = 1, X = -halfW, F = leftF, YawDeg = 90, Width = doorW, Side = "Left" },
		{ Index = 2, X = 0, F = frontF, YawDeg = 0, Width = doorW, Side = "Front", ElevatedY = frontElevY },
		{ Index = 3, X = halfW, F = rightF, YawDeg = -90, Width = doorW, Side = "Right" },
	}
end

-- Catálogo de 11 escenarios distintos (6 Combate + 4 Evento vacío + 1 Arena de Minijefe Kimimaro)
KimimaroLayout.Templates = {
	--------------------------------------------------------------------
	-- ESCENARIOS DE COMBATE (6 tamaños, siluetas y composición distintas)
	--------------------------------------------------------------------

	-- 1. Claro soleado de flores y colmillos de hueso (KIMIMARO1.jpg — 116 x 104)
	Combat_ClaroFlores = {
		Id = "Combat_ClaroFlores",
		DisplayName = "Claro de las Flores",
		ShortName = "Claro",
		Category = "Combat",
		Shape = "Rect",
		MinX = -58,
		MaxX = 58,
		MinF = 0,
		MaxF = 104,
		CenterX = 0,
		CenterF = 52,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_ClaroFlores",
		LightingPreset = "SunlitMeadow",
		DoorBays = threeSideDoorBays(58, 104, 58, 56, 19),
		EnemySpawns = rectEnemySpawns(58, 16, 104, 16, 16, 8),
	},

	-- 2. Avenida estrecha de costillas óseas curvas (KIMIMARO2.jpg — 84 x 138)
	Combat_AvenidaCostillas = {
		Id = "Combat_AvenidaCostillas",
		DisplayName = "Avenida de las Costillas",
		ShortName = "Costillas",
		Category = "Combat",
		Shape = "Rect",
		MinX = -42,
		MaxX = 42,
		MinF = 0,
		MaxF = 138,
		CenterX = 0,
		CenterF = 69,
		EntryF = 16,
		EntryWidth = 20,
		VisualPreset = "Combat_AvenidaCostillas",
		LightingPreset = "BoneCanopy",
		DoorBays = threeSideDoorBays(42, 138, 92, 52, 16, 0.8),
		EnemySpawns = {
			{ X = -20, F = 52 }, { X = 20, F = 54 },
			{ X = -22, F = 78 }, { X = 22, F = 80 },
			{ X = -18, F = 102 }, { X = 18, F = 104 },
			{ X = 0, F = 68 }, { X = 0, F = 114 },
		},
	},

	-- 3. Santuario abierto y amplio con fémures gigantes visibles sobre el bosque (138 x 116)
	Combat_SantuarioHuesos = {
		Id = "Combat_SantuarioHuesos",
		DisplayName = "Santuario de los Fémures",
		ShortName = "Santuario Huesos",
		Category = "Combat",
		Shape = "Rect",
		MinX = -69,
		MaxX = 69,
		MinF = 0,
		MaxF = 116,
		CenterX = 0,
		CenterF = 58,
		EntryF = 16,
		EntryWidth = 24,
		VisualPreset = "Combat_SantuarioHuesos",
		LightingPreset = "SunlitClear",
		DoorBays = threeSideDoorBays(69, 116, 58, 72, 20),
		EnemySpawns = rectEnemySpawns(69, 16, 116, 18, 18, 8),
	},

	-- 4. Rotonda circular de colmillos y rocas musgosas (Radio 64)
	Combat_RotondaColmillos = {
		Id = "Combat_RotondaColmillos",
		DisplayName = "Rotonda de los Colmillos",
		ShortName = "Rotonda",
		Category = "Combat",
		Shape = "Circle",
		MinX = -64,
		MaxX = 64,
		MinF = 0,
		MaxF = 128,
		CenterX = 0,
		CenterF = 64,
		Radius = 64,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_RotondaColmillos",
		LightingPreset = "ForestClearing",
		DoorBays = {
			{ Index = 1, X = -63, F = 64, YawDeg = 90, Width = 18, Side = "Left" },
			{ Index = 2, X = 0, F = 127, YawDeg = 0, Width = 18, Side = "Front" },
			{ Index = 3, X = 63, F = 64, YawDeg = -90, Width = 18, Side = "Right" },
		},
		EnemySpawns = circleEnemySpawns(64, 64, 16, 18, 8),
	},

	-- 5. Barranco quebrado con lajas inclinadas, troncos caídos y espinas (108 x 120)
	Combat_BarrancoQuebrado = {
		Id = "Combat_BarrancoQuebrado",
		DisplayName = "Barranco de las Espinas",
		ShortName = "Barranco",
		Category = "Combat",
		Shape = "Rect",
		MinX = -54,
		MaxX = 54,
		MinF = 0,
		MaxF = 120,
		CenterX = 0,
		CenterF = 60,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_BarrancoQuebrado",
		LightingPreset = "MossyShade",
		DoorBays = threeSideDoorBays(54, 120, 74, 44, 18),
		EnemySpawns = {
			{ X = -32, F = 50 }, { X = 30, F = 52 },
			{ X = -34, F = 74 }, { X = 34, F = 76 },
			{ X = -20, F = 96 }, { X = 22, F = 94 },
			{ X = 0, F = 64 }, { X = 0, F = 86 },
		},
	},

	-- 6. Arboleda de bambú con terrazas laterales elevadas de musgo (100 x 130)
	Combat_ArboledaBambu = {
		Id = "Combat_ArboledaBambu",
		DisplayName = "Arboleda del Bambú Óseo",
		ShortName = "Arboleda",
		Category = "Combat",
		Shape = "Rect",
		MinX = -50,
		MaxX = 50,
		MinF = 0,
		MaxF = 130,
		CenterX = 0,
		CenterF = 65,
		EntryF = 16,
		EntryWidth = 22,
		VisualPreset = "Combat_ArboledaBambu",
		LightingPreset = "BambooSun",
		DoorBays = threeSideDoorBays(50, 130, 65, 65, 18),
		EnemySpawns = rectEnemySpawns(50, 16, 130, 15, 18, 8),
	},

	--------------------------------------------------------------------
	-- CÁMARAS DE EVENTO VACÍAS (listas para Mercader, Aliado, etc.)
	--------------------------------------------------------------------

	-- 7. Claro acogedor vacío reservado para el Mercader (78 x 74)
	Event_Mercader = {
		Id = "Event_Mercader",
		DisplayName = "Claro del Mercader (Vacía)",
		ShortName = "Mercader",
		Category = "Event",
		EventKind = "Merchant",
		EventDescription = "Cámara vacía reservada para el futuro Mercader.",
		Shape = "Rect",
		MinX = -39,
		MaxX = 39,
		MinF = 0,
		MaxF = 74,
		CenterX = 0,
		CenterF = 37,
		EntryF = 16,
		EntryWidth = 20,
		VisualPreset = "Event_Mercader",
		LightingPreset = "MerchantSun",
		DoorBays = threeSideDoorBays(39, 74, 52, 37, 16),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 40 },
	},

	-- 8. Refugio circular vacío reservado para personaje de ayuda (Radio 42)
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado",
		DisplayName = "Refugio del Helecho (Vacía)",
		ShortName = "Refugio",
		Category = "Event",
		EventKind = "HelperNPC",
		EventDescription = "Cámara vacía reservada para un personaje que ayude.",
		Shape = "Circle",
		MinX = -42,
		MaxX = 42,
		MinF = 0,
		MaxF = 84,
		CenterX = 0,
		CenterF = 42,
		Radius = 42,
		EntryF = 16,
		EntryWidth = 18,
		VisualPreset = "Event_RefugioAliado",
		LightingPreset = "CampfireCozy",
		DoorBays = {
			{ Index = 1, X = -41, F = 42, YawDeg = 90, Width = 15, Side = "Left" },
			{ Index = 2, X = 0, F = 83, YawDeg = 0, Width = 15, Side = "Front" },
			{ Index = 3, X = 41, F = 42, YawDeg = -90, Width = 15, Side = "Right" },
		},
		EnemySpawns = {},
		EventSpot = { X = 0, F = 44 },
	},

	-- 9. Santuario estrecho vacío reservado para bendiciones/evento (72 x 86)
	Event_SantuarioHelecho = {
		Id = "Event_SantuarioHelecho",
		DisplayName = "Santuario Silencioso (Vacía)",
		ShortName = "Santuario",
		Category = "Event",
		EventKind = "Shrine",
		EventDescription = "Cámara vacía reservada para un santuario o bendición.",
		Shape = "Rect",
		MinX = -36,
		MaxX = 36,
		MinF = 0,
		MaxF = 86,
		CenterX = 0,
		CenterF = 43,
		EntryF = 16,
		EntryWidth = 18,
		VisualPreset = "Event_SantuarioHelecho",
		LightingPreset = "ShrineSerene",
		DoorBays = threeSideDoorBays(36, 86, 43, 43, 15),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 46 },
	},

	-- 10. Campamento vacío para cofres o eventos especiales (90 x 76)
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias",
		DisplayName = "Claro de Reliquias (Vacía)",
		ShortName = "Reliquias",
		Category = "Event",
		EventKind = "CustomEvent",
		EventDescription = "Cámara vacía reservada para eventos especiales o cofre.",
		Shape = "Rect",
		MinX = -45,
		MaxX = 45,
		MinF = 0,
		MaxF = 76,
		CenterX = 0,
		CenterF = 38,
		EntryF = 16,
		EntryWidth = 20,
		VisualPreset = "Event_ClaroReliquias",
		LightingPreset = "ForestClearing",
		DoorBays = threeSideDoorBays(45, 76, 38, 38, 16),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 40 },
	},

	--------------------------------------------------------------------
	-- CÁMARA 8: ARENA DEL MINIJEFE KIMIMARO (con portal 3D hacia Gaara detrás)
	--------------------------------------------------------------------
	Boss_KimimaroAltar = {
		Id = "Boss_KimimaroAltar",
		DisplayName = "Altar del Helecho (Minijefe Kimimaro)",
		ShortName = "Altar Kimimaro",
		Category = "Boss",
		Shape = "Circle",
		MinX = -76,
		MaxX = 76,
		MinF = 0,
		MaxF = 152,
		CenterX = 0,
		CenterF = 76,
		Radius = 76,
		EntryF = 18,
		EntryWidth = 26,
		VisualPreset = "Boss_KimimaroAltar",
		LightingPreset = "KimimaroBossCanopy",
		DoorBays = {}, -- La salida es el portal 3D de Hunyuan detrás de Kimimaro
		EnemySpawns = circleEnemySpawns(76, 76, 18, 22, 4),
	},
} :: { [string]: ZoneDef }

-- Compatibilidad para consultas heredadas
KimimaroLayout.Zones = KimimaroLayout.Templates

-- Posición del montículo musgoso de Kimimaro y del portal 3D detrás de él (hacia la Arena de Gaara)
KimimaroLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 76 }
KimimaroLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 128 } -- 52 studs detrás de Kimimaro

-- Perfiles de iluminación soleada de bosque limpio (KIMIMARO1–3.jpg), sin niebla densa
KimimaroLayout.LightingPresets = {
	SunlitMeadow = {
		ClockTime = 11.4,
		Brightness = 2.55,
		Ambient = Color3.fromRGB(118, 134, 108),
		OutdoorAmbient = Color3.fromRGB(154, 174, 144),
		FogColor = Color3.fromRGB(200, 224, 240),
		AtmosphereDensity = 0.22,
		AtmosphereHaze = 1.0,
		CloudCover = 0.34,
	},
	SunlitClear = {
		ClockTime = 12.1,
		Brightness = 2.6,
		Ambient = Color3.fromRGB(122, 136, 112),
		OutdoorAmbient = Color3.fromRGB(160, 178, 148),
		FogColor = Color3.fromRGB(206, 228, 242),
		AtmosphereDensity = 0.20,
		AtmosphereHaze = 0.9,
		CloudCover = 0.30,
	},
	ForestClearing = {
		ClockTime = 12.8,
		Brightness = 2.45,
		Ambient = Color3.fromRGB(110, 128, 102),
		OutdoorAmbient = Color3.fromRGB(146, 168, 138),
		FogColor = Color3.fromRGB(192, 218, 232),
		AtmosphereDensity = 0.24,
		AtmosphereHaze = 1.15,
		CloudCover = 0.38,
	},
	BoneCanopy = {
		ClockTime = 13.6,
		Brightness = 2.45,
		Ambient = Color3.fromRGB(114, 128, 108),
		OutdoorAmbient = Color3.fromRGB(150, 166, 140),
		FogColor = Color3.fromRGB(198, 218, 226),
		AtmosphereDensity = 0.26,
		AtmosphereHaze = 1.25,
		CloudCover = 0.40,
	},
	MossyShade = {
		ClockTime = 14.3,
		Brightness = 2.30,
		Ambient = Color3.fromRGB(104, 122, 98),
		OutdoorAmbient = Color3.fromRGB(138, 158, 130),
		FogColor = Color3.fromRGB(186, 210, 222),
		AtmosphereDensity = 0.27,
		AtmosphereHaze = 1.30,
		CloudCover = 0.44,
	},
	BambooSun = {
		ClockTime = 11.8,
		Brightness = 2.50,
		Ambient = Color3.fromRGB(108, 132, 100),
		OutdoorAmbient = Color3.fromRGB(146, 174, 136),
		FogColor = Color3.fromRGB(194, 222, 232),
		AtmosphereDensity = 0.24,
		AtmosphereHaze = 1.10,
		CloudCover = 0.35,
	},
	MerchantSun = {
		ClockTime = 15.2,
		Brightness = 2.15,
		Ambient = Color3.fromRGB(132, 126, 108),
		OutdoorAmbient = Color3.fromRGB(160, 152, 132),
		FogColor = Color3.fromRGB(210, 208, 194),
		AtmosphereDensity = 0.26,
		AtmosphereHaze = 1.25,
		CloudCover = 0.42,
	},
	CampfireCozy = {
		ClockTime = 16.4,
		Brightness = 1.90,
		Ambient = Color3.fromRGB(122, 118, 104),
		OutdoorAmbient = Color3.fromRGB(144, 140, 126),
		FogColor = Color3.fromRGB(194, 196, 186),
		AtmosphereDensity = 0.28,
		AtmosphereHaze = 1.35,
		CloudCover = 0.46,
	},
	ShrineSerene = {
		ClockTime = 13.2,
		Brightness = 2.25,
		Ambient = Color3.fromRGB(110, 130, 118),
		OutdoorAmbient = Color3.fromRGB(144, 168, 154),
		FogColor = Color3.fromRGB(194, 220, 226),
		AtmosphereDensity = 0.26,
		AtmosphereHaze = 1.30,
		CloudCover = 0.36,
	},
	KimimaroBossCanopy = {
		ClockTime = 13.9,
		Brightness = 2.40,
		Ambient = Color3.fromRGB(112, 124, 104),
		OutdoorAmbient = Color3.fromRGB(148, 164, 138),
		FogColor = Color3.fromRGB(196, 214, 216),
		AtmosphereDensity = 0.26,
		AtmosphereHaze = 1.30,
		CloudCover = 0.40,
	},
} :: { [string]: ZoneLightingProfile }

-- Compatibilidad con consultas heredadas
KimimaroLayout.ZoneLightingProfiles = KimimaroLayout.LightingPresets

-- Límites del Terrain persistente alrededor de Origin (no se solapa con Zabuza en 4000 ni Gaara en 8000)
KimimaroLayout.TerrainBounds = {
	MinX = -340,
	MaxX = 340,
	MinY = -28,
	MaxY = 64,
	MinF = -180,
	MaxF = 380,
}

-- RNG independiente de math.randomseed para garantizar aleatoriedad real en cada run y cada puerta
local defaultRng = Random.new()

-- Elige aleatoriamente qué lados/bahías (1=Izquierda, 2=Frente, 3=Derecha) se activan para 1, 2 o 3 puertas
function KimimaroLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	local r = rng or defaultRng
	local pool = { 1, 2, 3 }
	for i = #pool, 2, -1 do
		local j = r:NextInteger(1, i)
		pool[i], pool[j] = pool[j], pool[i]
	end
	local count = math.clamp(doorCount, 1, 3)
	local picked: { number } = {}
	for i = 1, count do
		table.insert(picked, pool[i])
	end
	table.sort(picked)
	return picked
end

-- Decide aleatoriamente cuántas puertas aparecen en la antesala actual (1, 2 o 3).
-- En la antesala 7 (última antes de Kimimaro) siempre aparece 1 puerta hacia el minijefe.
function KimimaroLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	if stepNumber >= KimimaroLayout.TOTAL_ANTECHAMBERS then
		return 1
	end
	local r = rng or defaultRng
	return r:NextInteger(1, 3)
end

-- Selecciona una plantilla aleatoria de una categoría evitando repetir las recién visitadas (y excludeId si se agota el pool)
function KimimaroLayout.PickTemplateId(
	category: ChamberCategory,
	visited: { [string]: boolean }?,
	rng: Random?,
	excludeId: string?
): string
	if category == "Boss" then
		return KimimaroLayout.BOSS_TEMPLATE_ID
	end
	local r = rng or defaultRng
	local pool = if category == "Event" then KimimaroLayout.EventTemplateIds else KimimaroLayout.CombatTemplateIds
	local fresh: { string } = {}
	if visited then
		for _, id in ipairs(pool) do
			if not visited[id] and id ~= excludeId then
				table.insert(fresh, id)
			end
		end
	end
	local candidates: { string }
	if #fresh > 0 then
		candidates = fresh
	elseif excludeId then
		local filtered: { string } = {}
		for _, id in ipairs(pool) do
			if id ~= excludeId then
				table.insert(filtered, id)
			end
		end
		candidates = if #filtered > 0 then filtered else pool
	else
		candidates = pool
	end
	return candidates[r:NextInteger(1, #candidates)]
end

-- Elige aleatoriamente la primera cámara al iniciar el recorrido de Kimimaro
function KimimaroLayout.PickInitialTemplateId(rng: Random?): string
	return KimimaroLayout.PickTemplateId("Combat", nil, rng, nil)
end

-- Convierte coordenadas locales (x derecha, y arriba sobre origen, f avance) a posición mundial
function KimimaroLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

-- Convierte coordenadas locales + rotación yaw en grados a CFrame mundial
function KimimaroLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = KimimaroLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return KimimaroLayout
