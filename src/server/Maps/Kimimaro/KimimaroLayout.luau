--!strict
-- Datos puros de diseño, plantillas de escenarios, coordenadas, paleta y perfiles de iluminación
-- para el escenario NO LINEAL de Kimimaro (Claro de Flores y Bosque de Huesos),
-- 100% nativo en Luau (sin modelos 3D Hunyuan ni Blender).
--
-- Estructura no lineal estilo Hades:
--   * 7 antesalas (pasos 1..7) antes del minijefe Kimimaro (cámara 8).
--   * 6 escenarios de combate + 4 cámaras de evento VACÍAS + 1 arena final de minijefe con portal nativo a Gaara.
--   * Coordenadas locales: x = derecha (+X), f = avance (-Z mundial), y = altura (+Y).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossKimimaro"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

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

-- Origen desplazado lejos de DemoMap (0), Pain (2000), Zabuza (4000) y Gaara (8000)
KimimaroLayout.DEFAULT_ORIGIN = Vector3.new(6000, 0, 0)
KimimaroLayout.GROUND_Y = 2
KimimaroLayout.BOSS_MOUND_HEIGHT = 4.2
KimimaroLayout.SEED = 2039

KimimaroLayout.TOTAL_ANTECHAMBERS = 7
KimimaroLayout.TOTAL_CHAMBERS = 8
KimimaroLayout.BOSS_ROUND = 8
KimimaroLayout.BOSS_TEMPLATE_ID = "Boss_KimimaroAltar"
KimimaroLayout.DEFAULT_START_TEMPLATE_ID = "Combat_ClaroFlores"

-- Paleta luminosa de bosque y hueso marfil inspirada en KIMIMARO1–3.jpg
KimimaroLayout.Palette = {
	MeadowGreen = Color3.fromRGB(118, 166, 78),
	MeadowBright = Color3.fromRGB(142, 186, 92),
	MeadowDark = Color3.fromRGB(78, 118, 56),
	ForestFloor = Color3.fromRGB(64, 96, 52),
	DirtPath = Color3.fromRGB(178, 146, 102),
	DirtDark = Color3.fromRGB(140, 110, 74),
	CliffEarth = Color3.fromRGB(122, 98, 72),
	CliffShade = Color3.fromRGB(92, 74, 56),
	TrunkWood = Color3.fromRGB(108, 82, 58),
	TrunkDark = Color3.fromRGB(78, 58, 42),
	CanopyDark = Color3.fromRGB(58, 104, 58),
	CanopyMid = Color3.fromRGB(84, 134, 68),
	CanopyLight = Color3.fromRGB(116, 162, 82),
	PineDark = Color3.fromRGB(48, 88, 52),
	PineMid = Color3.fromRGB(62, 112, 62),
	PineLight = Color3.fromRGB(86, 138, 76),
	BambooGreen = Color3.fromRGB(102, 152, 76),
	BambooNode = Color3.fromRGB(74, 114, 54),
	FlowerWhite = Color3.fromRGB(246, 246, 236),
	FlowerYellow = Color3.fromRGB(250, 228, 126),
	FlowerLavender = Color3.fromRGB(214, 210, 246),
	FlowerCenter = Color3.fromRGB(244, 214, 104),
	BoneIvory = Color3.fromRGB(234, 226, 206),
	BoneMid = Color3.fromRGB(214, 202, 178),
	BoneJoint = Color3.fromRGB(168, 156, 134),
	BoneShade = Color3.fromRGB(186, 176, 154),
	MossStone = Color3.fromRGB(126, 128, 118),
	MossStoneDark = Color3.fromRGB(86, 90, 82),
	MossAccent = Color3.fromRGB(96, 138, 66),
	WoodLight = Color3.fromRGB(154, 124, 88),
	WoodMid = Color3.fromRGB(124, 94, 64),
	WoodDark = Color3.fromRGB(86, 62, 42),
	SealSealed = Color3.fromRGB(224, 92, 68),
	SealOpen = Color3.fromRGB(106, 232, 146),
	PortalGold = Color3.fromRGB(255, 198, 84),
	PortalAmber = Color3.fromRGB(238, 152, 52),
	PortalCoreLight = Color3.fromRGB(255, 238, 178),
	PortalDormant = Color3.fromRGB(58, 56, 52),
	LanternWarm = Color3.fromRGB(255, 212, 134),
	CampfireGlow = Color3.fromRGB(255, 166, 74),
	EventGold = Color3.fromRGB(255, 206, 98),
	SunbeamColor = Color3.fromRGB(255, 244, 200),
	SlotPassive = Color3.fromRGB(76, 232, 184),
	SlotSkill1 = Color3.fromRGB(88, 200, 255),
	SlotSkill2 = Color3.fromRGB(255, 184, 69),
	SlotUltimate = Color3.fromRGB(210, 110, 255),
}

KimimaroLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

KimimaroLayout.RoundZones = {
	"Kimimaro_S1", "Kimimaro_S2", "Kimimaro_S3", "Kimimaro_S4",
	"Kimimaro_S5", "Kimimaro_S6", "Kimimaro_S7", "Kimimaro_S8",
}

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

KimimaroLayout.Templates = {
	Combat_ClaroFlores = {
		Id = "Combat_ClaroFlores",
		DisplayName = "Claro de las Flores",
		ShortName = "Claro",
		Category = "Combat",
		Shape = "Rect",
		MinX = -58, MaxX = 58, MinF = 0, MaxF = 104, CenterX = 0, CenterF = 52,
		EntryF = 16, EntryWidth = 22,
		VisualPreset = "Combat_ClaroFlores",
		LightingPreset = "SunlitMeadow",
		DoorBays = Core.ThreeSideDoorBays(58, 104, 58, 56, 19),
		EnemySpawns = Core.RectEnemySpawns(58, 16, 104, 16, 16, 8),
	},
	Combat_AvenidaCostillas = {
		Id = "Combat_AvenidaCostillas",
		DisplayName = "Avenida de las Costillas",
		ShortName = "Costillas",
		Category = "Combat",
		Shape = "Rect",
		MinX = -42, MaxX = 42, MinF = 0, MaxF = 138, CenterX = 0, CenterF = 69,
		EntryF = 16, EntryWidth = 20,
		VisualPreset = "Combat_AvenidaCostillas",
		LightingPreset = "BoneCanopy",
		DoorBays = Core.ThreeSideDoorBays(42, 138, 92, 52, 16, 0.8),
		EnemySpawns = {
			{ X = -20, F = 52 }, { X = 20, F = 54 },
			{ X = -22, F = 78 }, { X = 22, F = 80 },
			{ X = -18, F = 102 }, { X = 18, F = 104 },
			{ X = 0, F = 68 }, { X = 0, F = 114 },
		},
	},
	Combat_SantuarioHuesos = {
		Id = "Combat_SantuarioHuesos",
		DisplayName = "Santuario de los Fémures",
		ShortName = "Santuario Huesos",
		Category = "Combat",
		Shape = "Rect",
		MinX = -69, MaxX = 69, MinF = 0, MaxF = 116, CenterX = 0, CenterF = 58,
		EntryF = 16, EntryWidth = 24,
		VisualPreset = "Combat_SantuarioHuesos",
		LightingPreset = "SunlitClear",
		DoorBays = Core.ThreeSideDoorBays(69, 116, 58, 72, 20),
		EnemySpawns = Core.RectEnemySpawns(69, 16, 116, 18, 18, 8),
	},
	Combat_RotondaColmillos = {
		Id = "Combat_RotondaColmillos",
		DisplayName = "Rotonda de los Colmillos",
		ShortName = "Rotonda",
		Category = "Combat",
		Shape = "Circle",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, Radius = 64,
		EntryF = 16, EntryWidth = 22,
		VisualPreset = "Combat_RotondaColmillos",
		LightingPreset = "ForestClearing",
		DoorBays = {
			{ Index = 1, X = -63, F = 64, YawDeg = 90, Width = 18, Side = "Left" },
			{ Index = 2, X = 0, F = 127, YawDeg = 0, Width = 18, Side = "Front" },
			{ Index = 3, X = 63, F = 64, YawDeg = -90, Width = 18, Side = "Right" },
		},
		EnemySpawns = Core.CircleEnemySpawns(64, 64, 16, 18, 8),
	},
	Combat_BarrancoQuebrado = {
		Id = "Combat_BarrancoQuebrado",
		DisplayName = "Barranco de las Espinas",
		ShortName = "Barranco",
		Category = "Combat",
		Shape = "Rect",
		MinX = -54, MaxX = 54, MinF = 0, MaxF = 120, CenterX = 0, CenterF = 60,
		EntryF = 16, EntryWidth = 22,
		VisualPreset = "Combat_BarrancoQuebrado",
		LightingPreset = "MossyShade",
		DoorBays = Core.ThreeSideDoorBays(54, 120, 74, 44, 18),
		EnemySpawns = {
			{ X = -32, F = 50 }, { X = 30, F = 52 },
			{ X = -34, F = 74 }, { X = 34, F = 76 },
			{ X = -20, F = 96 }, { X = 22, F = 94 },
			{ X = 0, F = 64 }, { X = 0, F = 86 },
		},
	},
	Combat_ArboledaBambu = {
		Id = "Combat_ArboledaBambu",
		DisplayName = "Arboleda del Bambú Óseo",
		ShortName = "Arboleda",
		Category = "Combat",
		Shape = "Rect",
		MinX = -50, MaxX = 50, MinF = 0, MaxF = 130, CenterX = 0, CenterF = 65,
		EntryF = 16, EntryWidth = 22,
		VisualPreset = "Combat_ArboledaBambu",
		LightingPreset = "BambooSun",
		DoorBays = Core.ThreeSideDoorBays(50, 130, 65, 65, 18),
		EnemySpawns = Core.RectEnemySpawns(50, 16, 130, 15, 18, 8),
	},
	Event_Mercader = {
		Id = "Event_Mercader",
		DisplayName = "Claro del Mercader (Vacía)",
		ShortName = "Mercader",
		Category = "Event",
		EventKind = "Merchant",
		EventDescription = "Cámara vacía reservada para el futuro Mercader.",
		Shape = "Rect",
		MinX = -39, MaxX = 39, MinF = 0, MaxF = 74, CenterX = 0, CenterF = 37,
		EntryF = 16, EntryWidth = 20,
		VisualPreset = "Event_Mercader",
		LightingPreset = "MerchantSun",
		DoorBays = Core.ThreeSideDoorBays(39, 74, 52, 37, 16),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 40 },
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado",
		DisplayName = "Refugio del Helecho (Vacía)",
		ShortName = "Refugio",
		Category = "Event",
		EventKind = "HelperNPC",
		EventDescription = "Cámara vacía reservada para un personaje que ayude.",
		Shape = "Circle",
		MinX = -42, MaxX = 42, MinF = 0, MaxF = 84, CenterX = 0, CenterF = 42, Radius = 42,
		EntryF = 16, EntryWidth = 18,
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
	Event_SantuarioHelecho = {
		Id = "Event_SantuarioHelecho",
		DisplayName = "Santuario Silencioso (Vacía)",
		ShortName = "Santuario",
		Category = "Event",
		EventKind = "Shrine",
		EventDescription = "Cámara vacía reservada para un santuario o bendición.",
		Shape = "Rect",
		MinX = -36, MaxX = 36, MinF = 0, MaxF = 86, CenterX = 0, CenterF = 43,
		EntryF = 16, EntryWidth = 18,
		VisualPreset = "Event_SantuarioHelecho",
		LightingPreset = "ShrineSerene",
		DoorBays = Core.ThreeSideDoorBays(36, 86, 43, 43, 15),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 46 },
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias",
		DisplayName = "Claro de Reliquias (Vacía)",
		ShortName = "Reliquias",
		Category = "Event",
		EventKind = "CustomEvent",
		EventDescription = "Cámara vacía reservada para eventos especiales o cofre.",
		Shape = "Rect",
		MinX = -45, MaxX = 45, MinF = 0, MaxF = 76, CenterX = 0, CenterF = 38,
		EntryF = 16, EntryWidth = 20,
		VisualPreset = "Event_ClaroReliquias",
		LightingPreset = "ForestClearing",
		DoorBays = Core.ThreeSideDoorBays(45, 76, 38, 38, 16),
		EnemySpawns = {},
		EventSpot = { X = 0, F = 40 },
	},
	Boss_KimimaroAltar = {
		Id = "Boss_KimimaroAltar",
		DisplayName = "Altar del Helecho (Minijefe Kimimaro)",
		ShortName = "Altar Kimimaro",
		Category = "Boss",
		Shape = "Circle",
		MinX = -76, MaxX = 76, MinF = 0, MaxF = 152, CenterX = 0, CenterF = 76, Radius = 76,
		EntryF = 18, EntryWidth = 26,
		VisualPreset = "Boss_KimimaroAltar",
		LightingPreset = "KimimaroBossCanopy",
		DoorBays = {},
		EnemySpawns = Core.CircleEnemySpawns(76, 76, 18, 22, 4),
	},
} :: { [string]: ZoneDef }

KimimaroLayout.Zones = KimimaroLayout.Templates
KimimaroLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 76 }
KimimaroLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 128 }

KimimaroLayout.LightingPresets = {
	SunlitMeadow = {
		ClockTime = 11.4, Brightness = 2.55,
		Ambient = Color3.fromRGB(118, 134, 108), OutdoorAmbient = Color3.fromRGB(154, 174, 144),
		FogColor = Color3.fromRGB(200, 224, 240), AtmosphereDensity = 0.22, AtmosphereHaze = 1.0, CloudCover = 0.34,
	},
	SunlitClear = {
		ClockTime = 12.1, Brightness = 2.6,
		Ambient = Color3.fromRGB(122, 136, 112), OutdoorAmbient = Color3.fromRGB(160, 178, 148),
		FogColor = Color3.fromRGB(206, 228, 242), AtmosphereDensity = 0.20, AtmosphereHaze = 0.9, CloudCover = 0.30,
	},
	ForestClearing = {
		ClockTime = 12.8, Brightness = 2.45,
		Ambient = Color3.fromRGB(110, 128, 102), OutdoorAmbient = Color3.fromRGB(146, 168, 138),
		FogColor = Color3.fromRGB(192, 218, 232), AtmosphereDensity = 0.24, AtmosphereHaze = 1.15, CloudCover = 0.38,
	},
	BoneCanopy = {
		ClockTime = 13.6, Brightness = 2.45,
		Ambient = Color3.fromRGB(114, 128, 108), OutdoorAmbient = Color3.fromRGB(150, 166, 140),
		FogColor = Color3.fromRGB(198, 218, 226), AtmosphereDensity = 0.26, AtmosphereHaze = 1.25, CloudCover = 0.40,
	},
	MossyShade = {
		ClockTime = 14.3, Brightness = 2.30,
		Ambient = Color3.fromRGB(104, 122, 98), OutdoorAmbient = Color3.fromRGB(138, 158, 130),
		FogColor = Color3.fromRGB(186, 210, 222), AtmosphereDensity = 0.27, AtmosphereHaze = 1.30, CloudCover = 0.44,
	},
	BambooSun = {
		ClockTime = 11.8, Brightness = 2.50,
		Ambient = Color3.fromRGB(108, 132, 100), OutdoorAmbient = Color3.fromRGB(146, 174, 136),
		FogColor = Color3.fromRGB(194, 222, 232), AtmosphereDensity = 0.24, AtmosphereHaze = 1.10, CloudCover = 0.35,
	},
	MerchantSun = {
		ClockTime = 15.2, Brightness = 2.15,
		Ambient = Color3.fromRGB(132, 126, 108), OutdoorAmbient = Color3.fromRGB(160, 152, 132),
		FogColor = Color3.fromRGB(210, 208, 194), AtmosphereDensity = 0.26, AtmosphereHaze = 1.25, CloudCover = 0.42,
	},
	CampfireCozy = {
		ClockTime = 16.4, Brightness = 1.90,
		Ambient = Color3.fromRGB(122, 118, 104), OutdoorAmbient = Color3.fromRGB(144, 140, 126),
		FogColor = Color3.fromRGB(194, 196, 186), AtmosphereDensity = 0.28, AtmosphereHaze = 1.35, CloudCover = 0.46,
	},
	ShrineSerene = {
		ClockTime = 13.2, Brightness = 2.25,
		Ambient = Color3.fromRGB(110, 130, 118), OutdoorAmbient = Color3.fromRGB(144, 168, 154),
		FogColor = Color3.fromRGB(194, 220, 226), AtmosphereDensity = 0.26, AtmosphereHaze = 1.30, CloudCover = 0.36,
	},
	KimimaroBossCanopy = {
		ClockTime = 13.9, Brightness = 2.40,
		Ambient = Color3.fromRGB(112, 124, 104), OutdoorAmbient = Color3.fromRGB(148, 164, 138),
		FogColor = Color3.fromRGB(196, 214, 216), AtmosphereDensity = 0.26, AtmosphereHaze = 1.30, CloudCover = 0.40,
	},
} :: { [string]: ZoneLightingProfile }

KimimaroLayout.ZoneLightingProfiles = KimimaroLayout.LightingPresets

KimimaroLayout.TerrainBounds = {
	MinX = -340, MaxX = 340,
	MinY = -28, MaxY = 64,
	MinF = -180, MaxF = 380,
}

function KimimaroLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function KimimaroLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, KimimaroLayout.TOTAL_ANTECHAMBERS, rng)
end

function KimimaroLayout.PickTemplateId(
	category: ChamberCategory,
	visited: { [string]: boolean }?,
	rng: Random?,
	excludeId: string?
): string
	return Core.PickTemplateId(
		category,
		KimimaroLayout.CombatTemplateIds,
		KimimaroLayout.EventTemplateIds,
		KimimaroLayout.BOSS_TEMPLATE_ID,
		visited,
		rng,
		excludeId
	)
end

function KimimaroLayout.PickInitialTemplateId(rng: Random?): string
	return KimimaroLayout.PickTemplateId("Combat", nil, rng, nil)
end

function KimimaroLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function KimimaroLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = KimimaroLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return KimimaroLayout
