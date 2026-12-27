--!strict
-- Datos puros de diseño, plantillas no lineales, coordenadas y perfiles de iluminación
-- para la Cueva Ryuchi (Kabuto), 100% nativo (sin estatuas de serpiente detalladas ni Hunyuan).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossKabuto"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

export type VisualPreset =
	"Combat_VestibuloCueva"
	| "Combat_EstanquesEsmeralda"
	| "Combat_ColumnataRyuchi"
	| "Combat_AntesalaSabio"
	| "Combat_CamaraCristales"
	| "Combat_AcueductoJade"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioJade"
	| "Event_ClaroReliquias"
	| "Boss_KabutoSantuario"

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

local KabutoLayout = {}

KabutoLayout.DEFAULT_ORIGIN = Vector3.new(10000, 0, 0)
KabutoLayout.GROUND_Y = 2
KabutoLayout.SEED = 2101

KabutoLayout.TOTAL_ANTECHAMBERS = 7
KabutoLayout.TOTAL_CHAMBERS = 8
KabutoLayout.BOSS_ROUND = 8
KabutoLayout.BOSS_TEMPLATE_ID = "Boss_KabutoSantuario"
KabutoLayout.DEFAULT_START_TEMPLATE_ID = "Combat_VestibuloCueva"

KabutoLayout.Palette = {
	CavernDark = Color3.fromRGB(48, 56, 54),
	CavernMid = Color3.fromRGB(68, 78, 74),
	CavernLight = Color3.fromRGB(98, 112, 104),
	SlateFloor = Color3.fromRGB(62, 72, 68),
	MossDark = Color3.fromRGB(52, 86, 62),
	VineGreen = Color3.fromRGB(72, 128, 84),
	JadeBright = Color3.fromRGB(72, 232, 168),
	JadeMid = Color3.fromRGB(42, 168, 124),
	JadeDeep = Color3.fromRGB(22, 78, 62),
	VenomLime = Color3.fromRGB(132, 248, 112),
	SonicCyan = Color3.fromRGB(142, 234, 246),
	SkylightTint = Color3.fromRGB(184, 242, 218),
	GoldTrim = Color3.fromRGB(188, 164, 98),
	WoodDark = Color3.fromRGB(72, 54, 40),
	WoodMid = Color3.fromRGB(108, 82, 58),
	SealSealed = Color3.fromRGB(232, 82, 64),
	SealOpen = Color3.fromRGB(82, 236, 174),
	PortalViolet = Color3.fromRGB(168, 108, 246),
	PortalDeep = Color3.fromRGB(48, 26, 82),
	PortalDormant = Color3.fromRGB(44, 48, 54),
	EventGold = Color3.fromRGB(252, 206, 98),
}

KabutoLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

KabutoLayout.RoundZones = {
	"Kabuto_S1", "Kabuto_S2", "Kabuto_S3", "Kabuto_S4",
	"Kabuto_S5", "Kabuto_S6", "Kabuto_S7", "Kabuto_S8",
}

KabutoLayout.CombatTemplateIds = {
	"Combat_VestibuloCueva", "Combat_EstanquesEsmeralda", "Combat_ColumnataRyuchi",
	"Combat_AntesalaSabio", "Combat_CamaraCristales", "Combat_AcueductoJade",
}

KabutoLayout.EventTemplateIds = {
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioJade", "Event_ClaroReliquias",
}

KabutoLayout.AllTemplateIds = {
	"Combat_VestibuloCueva", "Combat_EstanquesEsmeralda", "Combat_ColumnataRyuchi",
	"Combat_AntesalaSabio", "Combat_CamaraCristales", "Combat_AcueductoJade",
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioJade", "Event_ClaroReliquias",
	"Boss_KabutoSantuario",
}

KabutoLayout.Templates = {
	Combat_VestibuloCueva = {
		Id = "Combat_VestibuloCueva", DisplayName = "Vestíbulo de la Cueva Ryuchi", ShortName = "Vestíbulo",
		Category = "Combat", Shape = "Rect",
		MinX = -68, MaxX = 68, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_VestibuloCueva", LightingPreset = "RyuchiGlow",
		DoorBays = Core.ThreeSideDoorBays(68, 128, 64, 64, 22),
		EnemySpawns = Core.RectEnemySpawns(68, 16, 128, 16, 16, 5),
	},
	Combat_EstanquesEsmeralda = {
		Id = "Combat_EstanquesEsmeralda", DisplayName = "Estanques Esmeralda", ShortName = "Estanques",
		Category = "Combat", Shape = "Rect",
		MinX = -72, MaxX = 72, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_EstanquesEsmeralda", LightingPreset = "JadeMist",
		DoorBays = Core.ThreeSideDoorBays(72, 132, 66, 66, 22),
		EnemySpawns = Core.RectEnemySpawns(72, 16, 132, 16, 16, 6),
	},
	Combat_ColumnataRyuchi = {
		Id = "Combat_ColumnataRyuchi", DisplayName = "Columnata del Sabio", ShortName = "Columnata",
		Category = "Combat", Shape = "Rect",
		MinX = -68, MaxX = 68, MinF = 0, MaxF = 136, CenterX = 0, CenterF = 68, EntryF = 16, EntryWidth = 26,
		VisualPreset = "Combat_ColumnataRyuchi", LightingPreset = "RyuchiGlow",
		DoorBays = Core.ThreeSideDoorBays(68, 136, 68, 68, 22),
		EnemySpawns = Core.RectEnemySpawns(68, 16, 136, 16, 16, 6),
	},
	Combat_AntesalaSabio = {
		Id = "Combat_AntesalaSabio", DisplayName = "Antesala del Santuario", ShortName = "Antesala",
		Category = "Combat", Shape = "Circle",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, Radius = 64, EntryF = 18, EntryWidth = 26,
		VisualPreset = "Combat_AntesalaSabio", LightingPreset = "JadeMist",
		DoorBays = {
			{ Index = 1, X = -63, F = 64, YawDeg = 90, Width = 22, Side = "Left" },
			{ Index = 2, X = 0, F = 127, YawDeg = 0, Width = 22, Side = "Front" },
			{ Index = 3, X = 63, F = 64, YawDeg = -90, Width = 22, Side = "Right" },
		},
		EnemySpawns = Core.CircleEnemySpawns(64, 64, 18, 18, 6),
	},
	Combat_CamaraCristales = {
		Id = "Combat_CamaraCristales", DisplayName = "Cámara de Cristales Sonoros", ShortName = "Cristales",
		Category = "Combat", Shape = "Rect",
		MinX = -70, MaxX = 70, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_CamaraCristales", LightingPreset = "CrystalEcho",
		DoorBays = Core.ThreeSideDoorBays(70, 128, 64, 64, 22),
		EnemySpawns = Core.RectEnemySpawns(70, 16, 128, 16, 16, 5),
	},
	Combat_AcueductoJade = {
		Id = "Combat_AcueductoJade", DisplayName = "Acueducto de Jade", ShortName = "Acueducto",
		Category = "Combat", Shape = "Rect",
		MinX = -72, MaxX = 72, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_AcueductoJade", LightingPreset = "JadeMist",
		DoorBays = Core.ThreeSideDoorBays(72, 132, 66, 66, 22),
		EnemySpawns = Core.RectEnemySpawns(72, 16, 132, 16, 16, 6),
	},
	Event_Mercader = {
		Id = "Event_Mercader", DisplayName = "Gruta del Mercader (Vacío)", ShortName = "Mercader",
		Category = "Event", EventKind = "Merchant", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_Mercader", LightingPreset = "RyuchiGlow",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Mercader",
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado", DisplayName = "Refugio Subterráneo (Vacío)", ShortName = "Aliado",
		Category = "Event", EventKind = "HelperNPC", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_RefugioAliado", LightingPreset = "JadeMist",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Aliado",
	},
	Event_SantuarioJade = {
		Id = "Event_SantuarioJade", DisplayName = "Santuario de Jade (Vacío)", ShortName = "Santuario",
		Category = "Event", EventKind = "Shrine", Shape = "Rect",
		MinX = -54, MaxX = 54, MinF = 0, MaxF = 96, CenterX = 0, CenterF = 48, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_SantuarioJade", LightingPreset = "CrystalEcho",
		DoorBays = Core.ThreeSideDoorBays(54, 96, 48, 48, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 52 }, EventDescription = "Cámara vacía — Santuario",
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias", DisplayName = "Bóveda de Reliquias (Vacío)", ShortName = "Reliquias",
		Category = "Event", EventKind = "CustomEvent", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_ClaroReliquias", LightingPreset = "RyuchiGlow",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Reliquias",
	},
	Boss_KabutoSantuario = {
		Id = "Boss_KabutoSantuario", DisplayName = "Santuario Ryuchi (Kabuto)", ShortName = "Santuario",
		Category = "Boss", Shape = "Circle",
		MinX = -124, MaxX = 124, MinF = 10, MaxF = 258, CenterX = 0, CenterF = 134, Radius = 124, EntryF = 30, EntryWidth = 30,
		VisualPreset = "Boss_KabutoSantuario", LightingPreset = "BossRyuchi",
		DoorBays = {}, EnemySpawns = Core.CircleEnemySpawns(134, 124, 30, 26, 6),
	},
} :: { [string]: ZoneDef }

KabutoLayout.Zones = KabutoLayout.Templates
KabutoLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 136 }
KabutoLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 224 }

KabutoLayout.LightingPresets = {
	RyuchiGlow = {
		ClockTime = 20.4, Brightness = 1.65, Ambient = Color3.fromRGB(58, 86, 78), OutdoorAmbient = Color3.fromRGB(76, 114, 102),
		FogColor = Color3.fromRGB(72, 108, 96), AtmosphereDensity = 0.36, AtmosphereHaze = 2.2, CloudCover = 0.80,
	},
	JadeMist = {
		ClockTime = 20.8, Brightness = 1.55, Ambient = Color3.fromRGB(52, 92, 80), OutdoorAmbient = Color3.fromRGB(68, 122, 104),
		FogColor = Color3.fromRGB(64, 116, 98), AtmosphereDensity = 0.40, AtmosphereHaze = 2.4, CloudCover = 0.84,
	},
	CrystalEcho = {
		ClockTime = 21.0, Brightness = 1.75, Ambient = Color3.fromRGB(62, 96, 96), OutdoorAmbient = Color3.fromRGB(82, 128, 124),
		FogColor = Color3.fromRGB(78, 124, 120), AtmosphereDensity = 0.34, AtmosphereHaze = 2.0, CloudCover = 0.78,
	},
	BossRyuchi = {
		ClockTime = 21.2, Brightness = 1.65, Ambient = Color3.fromRGB(56, 88, 82), OutdoorAmbient = Color3.fromRGB(74, 116, 108),
		FogColor = Color3.fromRGB(68, 108, 100), AtmosphereDensity = 0.38, AtmosphereHaze = 2.3, CloudCover = 0.86,
	},
} :: { [string]: ZoneLightingProfile }

KabutoLayout.ZoneLightingProfiles = KabutoLayout.LightingPresets
KabutoLayout.TerrainBounds = {
	MinX = -340, MaxX = 340, MinY = -28, MaxY = 96, MinF = -180, MaxF = 400,
}

function KabutoLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function KabutoLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, KabutoLayout.TOTAL_ANTECHAMBERS, rng)
end

function KabutoLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?, excludeId: string?): string
	return Core.PickTemplateId(category, KabutoLayout.CombatTemplateIds, KabutoLayout.EventTemplateIds, KabutoLayout.BOSS_TEMPLATE_ID, visited, rng, excludeId)
end

function KabutoLayout.PickInitialTemplateId(rng: Random?): string
	return KabutoLayout.PickTemplateId("Combat", nil, rng, nil)
end

function KabutoLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function KabutoLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local cf = CFrame.new(KabutoLayout.ToWorld(origin, x, y, f))
	if yawDeg and yawDeg ~= 0 then
		return cf * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return cf
end

return KabutoLayout
