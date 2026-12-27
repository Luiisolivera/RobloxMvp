--!strict
-- Datos puros de diseño, plantillas no lineales, coordenadas y perfiles de iluminación
-- para la Dimensión Kamui (Obito), fiel a las referencias del anime:
-- prismas rectangulares de concreto frío azul-grisáceo alzándose desde un abismo negro absoluto
-- bajo un cielo completamente negro, sin neón morado ni Terrain (DECK_Y = 24).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossObito"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

export type VisualPreset =
	"Combat_LosaVacio"
	| "Combat_CampoMonolitos"
	| "Combat_CubosOrbita"
	| "Combat_BordeKamui"
	| "Combat_PasarelaFracturada"
	| "Combat_EspiralVacio"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioKamui"
	| "Event_ClaroReliquias"
	| "Boss_ObitoNucleo"

export type ZoneDef = {
	Id: string,
	DisplayName: string,
	ShortName: string,
	Category: ChamberCategory,
	EventKind: EventKind?,
	Shape: ZoneShape,
	MinX: number, MaxX: number, MinF: number, MaxF: number,
	CenterX: number, CenterF: number, Radius: number?,
	EntryF: number, EntryWidth: number?,
	VisualPreset: VisualPreset,
	LightingPreset: string,
	DoorBays: { DoorBayDef },
	EnemySpawns: { SpawnPointDef },
	EventSpot: SpawnPointDef?,
	EventDescription: string?,
}

export type ZoneLightingProfile = {
	ClockTime: number, Brightness: number, Ambient: Color3, OutdoorAmbient: Color3,
	FogColor: Color3, AtmosphereDensity: number, AtmosphereHaze: number, CloudCover: number,
}

local ObitoLayout = {}

ObitoLayout.DEFAULT_ORIGIN = Vector3.new(12000, 0, 0)
ObitoLayout.DECK_Y = 24
ObitoLayout.GROUND_Y = 24
ObitoLayout.SEED = 2111

ObitoLayout.TOTAL_ANTECHAMBERS = 7
ObitoLayout.TOTAL_CHAMBERS = 8
ObitoLayout.BOSS_ROUND = 8
ObitoLayout.BOSS_TEMPLATE_ID = "Boss_ObitoNucleo"
ObitoLayout.DEFAULT_START_TEMPLATE_ID = "Combat_LosaVacio"

-- Paleta fiel a Kamui (concreto frío azul-grisáceo desgastado + abismo negro + acentos mínimos carmesí Sharingan)
ObitoLayout.Palette = {
	ConcreteTopLight = Color3.fromRGB(186, 200, 212),
	ConcreteTopMid = Color3.fromRGB(152, 168, 182),
	ConcreteTopShade = Color3.fromRGB(124, 140, 154),
	PillarSideMid = Color3.fromRGB(68, 82, 96),
	PillarSideDark = Color3.fromRGB(40, 50, 62),
	PillarShadow = Color3.fromRGB(22, 28, 36),
	AbyssBlack = Color3.fromRGB(4, 6, 9),
	RimHighlight = Color3.fromRGB(204, 218, 230),
	ScuffMark = Color3.fromRGB(96, 110, 124),
	KamuiMist = Color3.fromRGB(154, 178, 196),
	ChainSteel = Color3.fromRGB(78, 86, 96),
	RiftSpiral = Color3.fromRGB(210, 224, 238),
	SharinganAccent = Color3.fromRGB(218, 56, 48),
	SealSealed = Color3.fromRGB(214, 62, 56),
	SealOpen = Color3.fromRGB(192, 218, 236),
	PortalCrimson = Color3.fromRGB(224, 78, 56),
	PortalDeep = Color3.fromRGB(36, 22, 26),
	PortalDormant = Color3.fromRGB(36, 42, 50),
	EventGold = Color3.fromRGB(232, 206, 138),
}

ObitoLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

ObitoLayout.RoundZones = {
	"Obito_S1", "Obito_S2", "Obito_S3", "Obito_S4",
	"Obito_S5", "Obito_S6", "Obito_S7", "Obito_S8",
}

ObitoLayout.CombatTemplateIds = {
	"Combat_LosaVacio", "Combat_CampoMonolitos", "Combat_CubosOrbita",
	"Combat_BordeKamui", "Combat_PasarelaFracturada", "Combat_EspiralVacio",
}

ObitoLayout.EventTemplateIds = {
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioKamui", "Event_ClaroReliquias",
}

ObitoLayout.AllTemplateIds = {
	"Combat_LosaVacio", "Combat_CampoMonolitos", "Combat_CubosOrbita",
	"Combat_BordeKamui", "Combat_PasarelaFracturada", "Combat_EspiralVacio",
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioKamui", "Event_ClaroReliquias",
	"Boss_ObitoNucleo",
}

-- Todas las plataformas de Kamui son prismas rectangulares/cuadrados de concreto fieles a las referencias
ObitoLayout.Templates = {
	Combat_LosaVacio = {
		Id = "Combat_LosaVacio", DisplayName = "Losa Central de Kamui", ShortName = "Losa",
		Category = "Combat", Shape = "Rect",
		MinX = -62, MaxX = 62, MinF = 0, MaxF = 116, CenterX = 0, CenterF = 58,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_LosaVacio", LightingPreset = "KamuiVoid",
		DoorBays = Core.ThreeSideDoorBays(62, 116, 58, 58, 18),
		EnemySpawns = Core.RectEnemySpawns(62, 16, 116, 16, 16, 8),
	},
	Combat_CampoMonolitos = {
		Id = "Combat_CampoMonolitos", DisplayName = "Laberinto de Bloques", ShortName = "Bloques",
		Category = "Combat", Shape = "Rect",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 120, CenterX = 0, CenterF = 60,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_CampoMonolitos", LightingPreset = "KamuiMist",
		DoorBays = Core.ThreeSideDoorBays(64, 120, 60, 60, 18),
		EnemySpawns = Core.RectEnemySpawns(64, 16, 120, 16, 16, 8),
	},
	Combat_CubosOrbita = {
		Id = "Combat_CubosOrbita", DisplayName = "Pilares Escalonados", ShortName = "Pilares",
		Category = "Combat", Shape = "Rect",
		MinX = -58, MaxX = 58, MinF = 0, MaxF = 124, CenterX = 0, CenterF = 62,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_CubosOrbita", LightingPreset = "KamuiVoid",
		DoorBays = Core.ThreeSideDoorBays(58, 124, 62, 62, 18),
		EnemySpawns = Core.RectEnemySpawns(58, 16, 124, 16, 16, 8),
	},
	Combat_BordeKamui = {
		Id = "Combat_BordeKamui", DisplayName = "Mirador del Abismo", ShortName = "Abismo",
		Category = "Combat", Shape = "Rect",
		MinX = -60, MaxX = 60, MinF = 0, MaxF = 120, CenterX = 0, CenterF = 60,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_BordeKamui", LightingPreset = "KamuiMist",
		DoorBays = Core.ThreeSideDoorBays(60, 120, 60, 60, 18),
		EnemySpawns = Core.RectEnemySpawns(60, 16, 120, 16, 16, 8),
	},
	Combat_PasarelaFracturada = {
		Id = "Combat_PasarelaFracturada", DisplayName = "Pasarela de Concreto", ShortName = "Pasarela",
		Category = "Combat", Shape = "Rect",
		MinX = -50, MaxX = 50, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Combat_PasarelaFracturada", LightingPreset = "KamuiVoid",
		DoorBays = Core.ThreeSideDoorBays(50, 132, 66, 66, 18),
		EnemySpawns = Core.RectEnemySpawns(50, 16, 132, 14, 16, 8),
	},
	Combat_EspiralVacio = {
		Id = "Combat_EspiralVacio", DisplayName = "Plaza de Prismas", ShortName = "Prismas",
		Category = "Combat", Shape = "Rect",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_EspiralVacio", LightingPreset = "KamuiMist",
		DoorBays = Core.ThreeSideDoorBays(64, 128, 64, 64, 18),
		EnemySpawns = Core.RectEnemySpawns(64, 16, 128, 16, 16, 8),
	},
	Event_Mercader = {
		Id = "Event_Mercader", DisplayName = "Plataforma del Mercader (Vacía)", ShortName = "Mercader",
		Category = "Event", EventKind = "Merchant", EventDescription = "Cámara vacía reservada para el futuro Mercader.",
		Shape = "Rect", MinX = -42, MaxX = 42, MinF = 0, MaxF = 78, CenterX = 0, CenterF = 39,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Event_Mercader", LightingPreset = "KamuiVoid",
		DoorBays = Core.ThreeSideDoorBays(42, 78, 39, 39, 16), EnemySpawns = {}, EventSpot = { X = 0, F = 42 },
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado", DisplayName = "Bloque Silencioso (Vacía)", ShortName = "Refugio",
		Category = "Event", EventKind = "HelperNPC", EventDescription = "Cámara vacía reservada para un personaje que ayude.",
		Shape = "Rect", MinX = -44, MaxX = 44, MinF = 0, MaxF = 88, CenterX = 0, CenterF = 44,
		EntryF = 16, EntryWidth = 18, VisualPreset = "Event_RefugioAliado", LightingPreset = "KamuiMist",
		DoorBays = Core.ThreeSideDoorBays(44, 88, 44, 44, 16),
		EnemySpawns = {}, EventSpot = { X = 0, F = 46 },
	},
	Event_SantuarioKamui = {
		Id = "Event_SantuarioKamui", DisplayName = "Monolito Calmo (Vacía)", ShortName = "Santuario",
		Category = "Event", EventKind = "Shrine", EventDescription = "Cámara vacía reservada para una bendición o evento.",
		Shape = "Rect", MinX = -40, MaxX = 40, MinF = 0, MaxF = 84, CenterX = 0, CenterF = 42,
		EntryF = 16, EntryWidth = 18, VisualPreset = "Event_SantuarioKamui", LightingPreset = "KamuiMist",
		DoorBays = Core.ThreeSideDoorBays(40, 84, 42, 42, 15), EnemySpawns = {}, EventSpot = { X = 0, F = 44 },
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias", DisplayName = "Bóveda de Concreto (Vacía)", ShortName = "Reliquias",
		Category = "Event", EventKind = "CustomEvent", EventDescription = "Cámara vacía reservada para eventos especiales o cofre.",
		Shape = "Rect", MinX = -44, MaxX = 44, MinF = 0, MaxF = 78, CenterX = 0, CenterF = 39,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Event_ClaroReliquias", LightingPreset = "KamuiVoid",
		DoorBays = Core.ThreeSideDoorBays(44, 78, 39, 39, 16), EnemySpawns = {}, EventSpot = { X = 0, F = 42 },
	},
	Boss_ObitoNucleo = {
		Id = "Boss_ObitoNucleo", DisplayName = "Arena Central Kamui (Obito)", ShortName = "Kamui Obito",
		Category = "Boss", Shape = "Rect",
		MinX = -116, MaxX = 116, MinF = 16, MaxF = 248, CenterX = 0, CenterF = 132,
		EntryF = 34, EntryWidth = 30, VisualPreset = "Boss_ObitoNucleo", LightingPreset = "KamuiBoss",
		DoorBays = {}, EnemySpawns = Core.RectEnemySpawns(116, 34, 248, 24, 24, 6),
	},
} :: { [string]: ZoneDef }

ObitoLayout.Zones = ObitoLayout.Templates
ObitoLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 138 }
ObitoLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 224 }

ObitoLayout.LightingPresets = {
	KamuiVoid = {
		ClockTime = 0, Brightness = 2.15,
		Ambient = Color3.fromRGB(76, 90, 106), OutdoorAmbient = Color3.fromRGB(138, 158, 176),
		FogColor = Color3.fromRGB(6, 9, 14), AtmosphereDensity = 0.44, AtmosphereHaze = 2.8, CloudCover = 0,
	},
	KamuiMist = {
		ClockTime = 0, Brightness = 2.25,
		Ambient = Color3.fromRGB(82, 98, 114), OutdoorAmbient = Color3.fromRGB(148, 168, 186),
		FogColor = Color3.fromRGB(8, 11, 16), AtmosphereDensity = 0.46, AtmosphereHaze = 2.9, CloudCover = 0,
	},
	KamuiBoss = {
		ClockTime = 0, Brightness = 2.35,
		Ambient = Color3.fromRGB(86, 102, 118), OutdoorAmbient = Color3.fromRGB(158, 178, 196),
		FogColor = Color3.fromRGB(6, 8, 12), AtmosphereDensity = 0.44, AtmosphereHaze = 2.8, CloudCover = 0,
	},
} :: { [string]: ZoneLightingProfile }

ObitoLayout.ZoneLightingProfiles = ObitoLayout.LightingPresets
-- Sin Terrain para Obito (dimensión de prismas sobre el vacío negro)
ObitoLayout.TerrainBounds = nil

function ObitoLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function ObitoLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, ObitoLayout.TOTAL_ANTECHAMBERS, rng)
end

function ObitoLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?, excludeId: string?): string
	return Core.PickTemplateId(category, ObitoLayout.CombatTemplateIds, ObitoLayout.EventTemplateIds, ObitoLayout.BOSS_TEMPLATE_ID, visited, rng, excludeId)
end

function ObitoLayout.PickInitialTemplateId(rng: Random?): string
	return ObitoLayout.PickTemplateId("Combat", nil, rng, nil)
end

function ObitoLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function ObitoLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = ObitoLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return ObitoLayout
