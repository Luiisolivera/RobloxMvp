--!strict
-- Datos puros de diseño, plantillas no lineales, coordenadas y perfiles de iluminación
-- para el escenario de Gaara (Estadio Chunin invadido por arena), 100% nativo (sin Hunyuan).
-- Estructura no lineal estilo Hades:
--   * 7 antesalas (pasos 1..7) + Cámara 8 AMPLIA (Radio 150 = 300 studs Ø) para Gaara y Shukaku Fase 2.
--   * 6 escenarios de combate + 4 cámaras de evento VACÍAS + 1 arena final con portal nativo a Deidara.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossGaara"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

export type VisualPreset =
	"Combat_PatioArenisca"
	| "Combat_GradasColiseo"
	| "Combat_PlazaDunas"
	| "Combat_ColumnataSol"
	| "Combat_FosoArena"
	| "Combat_UmbralTormenta"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioArena"
	| "Event_ClaroReliquias"
	| "Boss_GaaraEstadio"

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

local GaaraLayout = {}

GaaraLayout.DEFAULT_ORIGIN = Vector3.new(8000, 0, 0)
GaaraLayout.GROUND_Y = 2
GaaraLayout.BOSS_DAIS_HEIGHT = 2.6
GaaraLayout.SEED = 2047

GaaraLayout.TOTAL_ANTECHAMBERS = 7
GaaraLayout.TOTAL_CHAMBERS = 8
GaaraLayout.BOSS_ROUND = 8
GaaraLayout.BOSS_TEMPLATE_ID = "Boss_GaaraEstadio"
GaaraLayout.DEFAULT_START_TEMPLATE_ID = "Combat_PatioArenisca"

-- Paleta cálida dorada-ámbar inspirada en GAARA1–3.jpg
GaaraLayout.Palette = {
	SandstoneLight = Color3.fromRGB(218, 186, 134),
	SandstoneMid = Color3.fromRGB(192, 156, 108),
	SandstoneDark = Color3.fromRGB(148, 114, 76),
	SandstoneShade = Color3.fromRGB(116, 86, 56),
	TileJoint = Color3.fromRGB(122, 92, 60),
	SandGolden = Color3.fromRGB(228, 194, 128),
	SandWarm = Color3.fromRGB(214, 174, 108),
	SandWaveCrest = Color3.fromRGB(242, 214, 152),
	SandShadow = Color3.fromRGB(178, 140, 86),
	BronzeDark = Color3.fromRGB(88, 66, 44),
	BannerGold = Color3.fromRGB(224, 166, 68),
	BannerCrimson = Color3.fromRGB(168, 56, 48),
	WoodDark = Color3.fromRGB(98, 70, 44),
	WoodMid = Color3.fromRGB(136, 98, 62),
	WoodLight = Color3.fromRGB(166, 128, 86),
	SealSealed = Color3.fromRGB(218, 86, 58),
	SealOpen = Color3.fromRGB(248, 194, 78),
	PortalGold = Color3.fromRGB(255, 200, 82),
	PortalAmber = Color3.fromRGB(232, 142, 42),
	PortalIndigo = Color3.fromRGB(64, 54, 118),
	PortalWhiteGold = Color3.fromRGB(255, 242, 198),
	PortalDormant = Color3.fromRGB(74, 62, 48),
	BrazierFlame = Color3.fromRGB(255, 176, 68),
	DustColor = Color3.fromRGB(238, 202, 138),
	EventGold = Color3.fromRGB(255, 206, 98),
	SunbeamColor = Color3.fromRGB(255, 232, 176),
}

GaaraLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

GaaraLayout.RoundZones = {
	"Gaara_S1", "Gaara_S2", "Gaara_S3", "Gaara_S4",
	"Gaara_S5", "Gaara_S6", "Gaara_S7", "Gaara_S8",
}

GaaraLayout.CombatTemplateIds = {
	"Combat_PatioArenisca",
	"Combat_GradasColiseo",
	"Combat_PlazaDunas",
	"Combat_ColumnataSol",
	"Combat_FosoArena",
	"Combat_UmbralTormenta",
}

GaaraLayout.EventTemplateIds = {
	"Event_Mercader",
	"Event_RefugioAliado",
	"Event_SantuarioArena",
	"Event_ClaroReliquias",
}

GaaraLayout.AllTemplateIds = {
	"Combat_PatioArenisca",
	"Combat_GradasColiseo",
	"Combat_PlazaDunas",
	"Combat_ColumnataSol",
	"Combat_FosoArena",
	"Combat_UmbralTormenta",
	"Event_Mercader",
	"Event_RefugioAliado",
	"Event_SantuarioArena",
	"Event_ClaroReliquias",
	"Boss_GaaraEstadio",
}

GaaraLayout.Templates = {
	Combat_PatioArenisca = {
		Id = "Combat_PatioArenisca", DisplayName = "Patio de Arenisca", ShortName = "Patio",
		Category = "Combat", Shape = "Rect",
		MinX = -60, MaxX = 60, MinF = 0, MaxF = 112, CenterX = 0, CenterF = 56,
		EntryF = 16, EntryWidth = 24,
		VisualPreset = "Combat_PatioArenisca", LightingPreset = "DesertAfternoon",
		DoorBays = Core.ThreeSideDoorBays(60, 112, 56, 56, 20),
		EnemySpawns = Core.RectEnemySpawns(60, 16, 112, 16, 16, 8),
	},
	Combat_GradasColiseo = {
		Id = "Combat_GradasColiseo", DisplayName = "Gradas en Ruinas", ShortName = "Gradas",
		Category = "Combat", Shape = "Rect",
		MinX = -56, MaxX = 56, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64,
		EntryF = 16, EntryWidth = 22,
		VisualPreset = "Combat_GradasColiseo", LightingPreset = "DesertAfternoon",
		DoorBays = Core.ThreeSideDoorBays(56, 128, 72, 52, 18),
		EnemySpawns = Core.RectEnemySpawns(56, 16, 128, 16, 18, 8),
	},
	Combat_PlazaDunas = {
		Id = "Combat_PlazaDunas", DisplayName = "Plaza de las Dunas", ShortName = "Dunas",
		Category = "Combat", Shape = "Rect",
		MinX = -68, MaxX = 68, MinF = 0, MaxF = 116, CenterX = 0, CenterF = 58,
		EntryF = 16, EntryWidth = 24,
		VisualPreset = "Combat_PlazaDunas", LightingPreset = "SandHaze",
		DoorBays = Core.ThreeSideDoorBays(68, 116, 58, 68, 20),
		EnemySpawns = Core.RectEnemySpawns(68, 16, 116, 18, 18, 8),
	},
	Combat_ColumnataSol = {
		Id = "Combat_ColumnataSol", DisplayName = "Columnata del Sol", ShortName = "Columnata",
		Category = "Combat", Shape = "Rect",
		MinX = -46, MaxX = 46, MinF = 0, MaxF = 136, CenterX = 0, CenterF = 68,
		EntryF = 16, EntryWidth = 20,
		VisualPreset = "Combat_ColumnataSol", LightingPreset = "DesertAfternoon",
		DoorBays = Core.ThreeSideDoorBays(46, 136, 86, 50, 18),
		EnemySpawns = {
			{ X = -22, F = 52 }, { X = 22, F = 54 },
			{ X = -24, F = 78 }, { X = 24, F = 80 },
			{ X = -20, F = 104 }, { X = 20, F = 106 },
			{ X = 0, F = 68 }, { X = 0, F = 116 },
		},
	},
	Combat_FosoArena = {
		Id = "Combat_FosoArena", DisplayName = "Foso de la Arena", ShortName = "Foso",
		Category = "Combat", Shape = "Circle",
		MinX = -66, MaxX = 66, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66, Radius = 66,
		EntryF = 16, EntryWidth = 22,
		VisualPreset = "Combat_FosoArena", LightingPreset = "SandHaze",
		DoorBays = {
			{ Index = 1, X = -65, F = 66, YawDeg = 90, Width = 18, Side = "Left" },
			{ Index = 2, X = 0, F = 131, YawDeg = 0, Width = 18, Side = "Front" },
			{ Index = 3, X = 65, F = 66, YawDeg = -90, Width = 18, Side = "Right" },
		},
		EnemySpawns = Core.CircleEnemySpawns(66, 66, 16, 18, 8),
	},
	Combat_UmbralTormenta = {
		Id = "Combat_UmbralTormenta", DisplayName = "Umbral de la Tormenta", ShortName = "Tormenta",
		Category = "Combat", Shape = "Rect",
		MinX = -58, MaxX = 58, MinF = 0, MaxF = 122, CenterX = 0, CenterF = 61,
		EntryF = 16, EntryWidth = 22,
		VisualPreset = "Combat_UmbralTormenta", LightingPreset = "ShukakuSunset",
		DoorBays = Core.ThreeSideDoorBays(58, 122, 62, 62, 18),
		EnemySpawns = Core.RectEnemySpawns(58, 16, 122, 16, 18, 8),
	},
	Event_Mercader = {
		Id = "Event_Mercader", DisplayName = "Puesto del Desierto (Vacía)", ShortName = "Mercader",
		Category = "Event", EventKind = "Merchant",
		EventDescription = "Cámara vacía reservada para el futuro Mercader.",
		Shape = "Rect", MinX = -40, MaxX = 40, MinF = 0, MaxF = 76, CenterX = 0, CenterF = 38,
		EntryF = 16, EntryWidth = 20,
		VisualPreset = "Event_Mercader", LightingPreset = "DesertAfternoon",
		DoorBays = Core.ThreeSideDoorBays(40, 76, 48, 38, 16),
		EnemySpawns = {}, EventSpot = { X = 0, F = 40 },
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado", DisplayName = "Oasis de Arenisca (Vacía)", ShortName = "Refugio",
		Category = "Event", EventKind = "HelperNPC",
		EventDescription = "Cámara vacía reservada para un personaje que ayude.",
		Shape = "Circle", MinX = -42, MaxX = 42, MinF = 0, MaxF = 84, CenterX = 0, CenterF = 42, Radius = 42,
		EntryF = 16, EntryWidth = 18,
		VisualPreset = "Event_RefugioAliado", LightingPreset = "SandHaze",
		DoorBays = {
			{ Index = 1, X = -41, F = 42, YawDeg = 90, Width = 15, Side = "Left" },
			{ Index = 2, X = 0, F = 83, YawDeg = 0, Width = 15, Side = "Front" },
			{ Index = 3, X = 41, F = 42, YawDeg = -90, Width = 15, Side = "Right" },
		},
		EnemySpawns = {}, EventSpot = { X = 0, F = 44 },
	},
	Event_SantuarioArena = {
		Id = "Event_SantuarioArena", DisplayName = "Santuario Solar (Vacía)", ShortName = "Santuario",
		Category = "Event", EventKind = "Shrine",
		EventDescription = "Cámara vacía reservada para una bendición o evento.",
		Shape = "Rect", MinX = -38, MaxX = 38, MinF = 0, MaxF = 86, CenterX = 0, CenterF = 43,
		EntryF = 16, EntryWidth = 18,
		VisualPreset = "Event_SantuarioArena", LightingPreset = "DesertAfternoon",
		DoorBays = Core.ThreeSideDoorBays(38, 86, 43, 43, 15),
		EnemySpawns = {}, EventSpot = { X = 0, F = 46 },
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias", DisplayName = "Depósito Chunin (Vacía)", ShortName = "Reliquias",
		Category = "Event", EventKind = "CustomEvent",
		EventDescription = "Cámara vacía reservada para eventos especiales o cofre.",
		Shape = "Rect", MinX = -44, MaxX = 44, MinF = 0, MaxF = 76, CenterX = 0, CenterF = 38,
		EntryF = 16, EntryWidth = 20,
		VisualPreset = "Event_ClaroReliquias", LightingPreset = "DesertAfternoon",
		DoorBays = Core.ThreeSideDoorBays(44, 76, 38, 38, 16),
		EnemySpawns = {}, EventSpot = { X = 0, F = 40 },
	},
	-- Arena circular amplia (300 studs Ø) para Gaara Fase 1 y Shukaku Fase 2
	Boss_GaaraEstadio = {
		Id = "Boss_GaaraEstadio",
		DisplayName = "Estadio Chunin (Gaara / Shukaku)",
		ShortName = "Estadio Gaara",
		Category = "Boss", Shape = "Circle",
		MinX = -150, MaxX = 150, MinF = 0, MaxF = 300, CenterX = 0, CenterF = 150, Radius = 150,
		EntryF = 24, EntryWidth = 30,
		VisualPreset = "Boss_GaaraEstadio", LightingPreset = "ShukakuSunset",
		DoorBays = {},
		EnemySpawns = Core.CircleEnemySpawns(150, 150, 24, 28, 6),
	},
} :: { [string]: ZoneDef }

GaaraLayout.Zones = GaaraLayout.Templates
GaaraLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 174 }
GaaraLayout.SHUKAKU_ANCHOR_LOCAL = { X = 0, F = 136 }
GaaraLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 278 }

GaaraLayout.LightingPresets = {
	DesertAfternoon = {
		ClockTime = 16.0, Brightness = 2.70,
		Ambient = Color3.fromRGB(134, 114, 86), OutdoorAmbient = Color3.fromRGB(178, 150, 112),
		FogColor = Color3.fromRGB(240, 210, 158), AtmosphereDensity = 0.26, AtmosphereHaze = 1.5, CloudCover = 0.30,
	},
	SandHaze = {
		ClockTime = 16.8, Brightness = 2.60,
		Ambient = Color3.fromRGB(138, 112, 82), OutdoorAmbient = Color3.fromRGB(182, 148, 106),
		FogColor = Color3.fromRGB(242, 202, 142), AtmosphereDensity = 0.32, AtmosphereHaze = 1.9, CloudCover = 0.36,
	},
	ShukakuSunset = {
		ClockTime = 17.3, Brightness = 2.50,
		Ambient = Color3.fromRGB(142, 108, 76), OutdoorAmbient = Color3.fromRGB(186, 142, 98),
		FogColor = Color3.fromRGB(244, 194, 128), AtmosphereDensity = 0.35, AtmosphereHaze = 2.2, CloudCover = 0.42,
	},
} :: { [string]: ZoneLightingProfile }

GaaraLayout.ZoneLightingProfiles = GaaraLayout.LightingPresets

GaaraLayout.TerrainBounds = {
	MinX = -360, MaxX = 360,
	MinY = -28, MaxY = 96,
	MinF = -180, MaxF = 440,
}

function GaaraLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function GaaraLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, GaaraLayout.TOTAL_ANTECHAMBERS, rng)
end

function GaaraLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?, excludeId: string?): string
	return Core.PickTemplateId(category, GaaraLayout.CombatTemplateIds, GaaraLayout.EventTemplateIds, GaaraLayout.BOSS_TEMPLATE_ID, visited, rng, excludeId)
end

function GaaraLayout.PickInitialTemplateId(rng: Random?): string
	return GaaraLayout.PickTemplateId("Combat", nil, rng, nil)
end

function GaaraLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function GaaraLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = GaaraLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return GaaraLayout
