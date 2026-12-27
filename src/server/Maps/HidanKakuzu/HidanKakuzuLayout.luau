--!strict
-- Datos puros de diseño, plantillas no lineales, coordenadas y perfiles de iluminación
-- para el Bosque del Ritual de Jashin (Hidan y Kakuzu), 100% nativo (sin Hunyuan ni mallas externas).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossHidanKakuzu"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

export type VisualPreset =
	"Combat_SenderoSombrio"
	| "Combat_SantuarioJashin"
	| "Combat_RuinasClaro"
	| "Combat_UmbralTorii"
	| "Combat_BosqueHilos"
	| "Combat_RiscoInmortales"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioMaldito"
	| "Event_ClaroReliquias"
	| "Boss_HidanKakuzuClaro"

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

local HidanKakuzuLayout = {}

HidanKakuzuLayout.DEFAULT_ORIGIN = Vector3.new(18000, 0, 0)
HidanKakuzuLayout.GROUND_Y = 2
HidanKakuzuLayout.SEED = 2091

HidanKakuzuLayout.TOTAL_ANTECHAMBERS = 7
HidanKakuzuLayout.TOTAL_CHAMBERS = 8
HidanKakuzuLayout.BOSS_ROUND = 8
HidanKakuzuLayout.BOSS_TEMPLATE_ID = "Boss_HidanKakuzuClaro"
HidanKakuzuLayout.DEFAULT_START_TEMPLATE_ID = "Combat_SenderoSombrio"

HidanKakuzuLayout.Palette = {
	DirtMain = Color3.fromRGB(112, 92, 70),
	DirtDark = Color3.fromRGB(78, 62, 48),
	ForestFloor = Color3.fromRGB(68, 72, 56),
	GrassDark = Color3.fromRGB(54, 78, 52),
	PineDark = Color3.fromRGB(34, 54, 42),
	PineMid = Color3.fromRGB(46, 72, 54),
	PineLight = Color3.fromRGB(62, 92, 68),
	BarkDark = Color3.fromRGB(64, 48, 36),
	WoodMid = Color3.fromRGB(108, 78, 54),
	WoodLight = Color3.fromRGB(142, 108, 74),
	StoneMoss = Color3.fromRGB(116, 122, 108),
	StoneDark = Color3.fromRGB(72, 78, 72),
	MossAccent = Color3.fromRGB(78, 112, 58),
	ToriiRed = Color3.fromRGB(168, 48, 42),
	ToriiDark = Color3.fromRGB(114, 30, 28),
	RopeTan = Color3.fromRGB(172, 148, 104),
	ShideWhite = Color3.fromRGB(238, 234, 224),
	RitualCrimson = Color3.fromRGB(176, 36, 44),
	RitualDark = Color3.fromRGB(104, 22, 26),
	RuneCoral = Color3.fromRGB(246, 104, 92),
	ThreadBlack = Color3.fromRGB(32, 22, 24),
	LightningCyan = Color3.fromRGB(148, 228, 255),
	SealSealed = Color3.fromRGB(228, 62, 56),
	SealOpen = Color3.fromRGB(92, 206, 232),
	PortalRainBlue = Color3.fromRGB(98, 202, 238),
	PortalDeep = Color3.fromRGB(30, 58, 86),
	PortalMist = Color3.fromRGB(184, 228, 246),
	PortalDormant = Color3.fromRGB(48, 54, 60),
	EventGold = Color3.fromRGB(252, 204, 98),
	ShaftTint = Color3.fromRGB(196, 222, 226),
	MistColor = Color3.fromRGB(158, 182, 184),
}

HidanKakuzuLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

HidanKakuzuLayout.RoundZones = {
	"HidanKakuzu_S1", "HidanKakuzu_S2", "HidanKakuzu_S3", "HidanKakuzu_S4",
	"HidanKakuzu_S5", "HidanKakuzu_S6", "HidanKakuzu_S7", "HidanKakuzu_S8",
}

HidanKakuzuLayout.CombatTemplateIds = {
	"Combat_SenderoSombrio", "Combat_SantuarioJashin", "Combat_RuinasClaro",
	"Combat_UmbralTorii", "Combat_BosqueHilos", "Combat_RiscoInmortales",
}

HidanKakuzuLayout.EventTemplateIds = {
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioMaldito", "Event_ClaroReliquias",
}

HidanKakuzuLayout.AllTemplateIds = {
	"Combat_SenderoSombrio", "Combat_SantuarioJashin", "Combat_RuinasClaro",
	"Combat_UmbralTorii", "Combat_BosqueHilos", "Combat_RiscoInmortales",
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioMaldito", "Event_ClaroReliquias",
	"Boss_HidanKakuzuClaro",
}

HidanKakuzuLayout.Templates = {
	Combat_SenderoSombrio = {
		Id = "Combat_SenderoSombrio", DisplayName = "Sendero Sombrío de Pinos", ShortName = "Sendero",
		Category = "Combat", Shape = "Rect",
		MinX = -68, MaxX = 68, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_SenderoSombrio", LightingPreset = "ForestDusk",
		DoorBays = Core.ThreeSideDoorBays(68, 128, 64, 64, 22),
		EnemySpawns = Core.RectEnemySpawns(68, 16, 128, 16, 16, 5),
	},
	Combat_SantuarioJashin = {
		Id = "Combat_SantuarioJashin", DisplayName = "Santuario del Ritual de Jashin", ShortName = "Santuario",
		Category = "Combat", Shape = "Rect",
		MinX = -72, MaxX = 72, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_SantuarioJashin", LightingPreset = "BloodMoonFog",
		DoorBays = Core.ThreeSideDoorBays(72, 132, 66, 66, 22),
		EnemySpawns = Core.RectEnemySpawns(72, 16, 132, 16, 16, 6),
	},
	Combat_RuinasClaro = {
		Id = "Combat_RuinasClaro", DisplayName = "Ruinas Musgosas del Claro", ShortName = "Ruinas",
		Category = "Combat", Shape = "Rect",
		MinX = -70, MaxX = 70, MinF = 0, MaxF = 124, CenterX = 0, CenterF = 62, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_RuinasClaro", LightingPreset = "ForestMist",
		DoorBays = Core.ThreeSideDoorBays(70, 124, 62, 62, 22),
		EnemySpawns = Core.RectEnemySpawns(70, 16, 124, 16, 16, 5),
	},
	Combat_UmbralTorii = {
		Id = "Combat_UmbralTorii", DisplayName = "Umbral de los Torii Carmesí", ShortName = "Torii",
		Category = "Combat", Shape = "Rect",
		MinX = -66, MaxX = 66, MinF = 0, MaxF = 138, CenterX = 0, CenterF = 69, EntryF = 16, EntryWidth = 26,
		VisualPreset = "Combat_UmbralTorii", LightingPreset = "ForestDusk",
		DoorBays = Core.ThreeSideDoorBays(66, 138, 69, 69, 22),
		EnemySpawns = Core.RectEnemySpawns(66, 16, 138, 16, 16, 6),
	},
	Combat_BosqueHilos = {
		Id = "Combat_BosqueHilos", DisplayName = "Bosque de los Hilos Negros", ShortName = "Hilos",
		Category = "Combat", Shape = "Rect",
		MinX = -74, MaxX = 74, MinF = 0, MaxF = 130, CenterX = 0, CenterF = 65, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_BosqueHilos", LightingPreset = "ForestMist",
		DoorBays = Core.ThreeSideDoorBays(74, 130, 65, 65, 22),
		EnemySpawns = Core.RectEnemySpawns(74, 16, 130, 16, 16, 6),
	},
	Combat_RiscoInmortales = {
		Id = "Combat_RiscoInmortales", DisplayName = "Claro de los Inmortales", ShortName = "Claro",
		Category = "Combat", Shape = "Circle",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, Radius = 64, EntryF = 18, EntryWidth = 26,
		VisualPreset = "Combat_RiscoInmortales", LightingPreset = "BloodMoonFog",
		DoorBays = {
			{ Index = 1, X = -63, F = 64, YawDeg = 90, Width = 22, Side = "Left" },
			{ Index = 2, X = 0, F = 127, YawDeg = 0, Width = 22, Side = "Front" },
			{ Index = 3, X = 63, F = 64, YawDeg = -90, Width = 22, Side = "Right" },
		},
		EnemySpawns = Core.CircleEnemySpawns(64, 64, 18, 18, 6),
	},
	Event_Mercader = {
		Id = "Event_Mercader", DisplayName = "Puesto del Mercader (Vacío)", ShortName = "Mercader",
		Category = "Event", EventKind = "Merchant", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_Mercader", LightingPreset = "ForestMist",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Mercader",
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado", DisplayName = "Refugio Shinobi (Vacío)", ShortName = "Aliado",
		Category = "Event", EventKind = "HelperNPC", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_RefugioAliado", LightingPreset = "ForestDusk",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Aliado",
	},
	Event_SantuarioMaldito = {
		Id = "Event_SantuarioMaldito", DisplayName = "Altar Silencioso (Vacío)", ShortName = "Santuario",
		Category = "Event", EventKind = "Shrine", Shape = "Rect",
		MinX = -54, MaxX = 54, MinF = 0, MaxF = 96, CenterX = 0, CenterF = 48, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_SantuarioMaldito", LightingPreset = "ForestMist",
		DoorBays = Core.ThreeSideDoorBays(54, 96, 48, 48, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 52 }, EventDescription = "Cámara vacía — Santuario",
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias", DisplayName = "Claro de Reliquias (Vacío)", ShortName = "Reliquias",
		Category = "Event", EventKind = "CustomEvent", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_ClaroReliquias", LightingPreset = "ForestDusk",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Reliquias",
	},
	Boss_HidanKakuzuClaro = {
		Id = "Boss_HidanKakuzuClaro", DisplayName = "Claro del Ritual de Jashin (Hidan y Kakuzu)", ShortName = "Ritual",
		Category = "Boss", Shape = "Circle",
		MinX = -126, MaxX = 126, MinF = 10, MaxF = 262, CenterX = 0, CenterF = 136, Radius = 126, EntryF = 30, EntryWidth = 30,
		VisualPreset = "Boss_HidanKakuzuClaro", LightingPreset = "BossRainDusk",
		DoorBays = {}, EnemySpawns = Core.CircleEnemySpawns(136, 126, 30, 26, 6),
	},
} :: { [string]: ZoneDef }

HidanKakuzuLayout.Zones = HidanKakuzuLayout.Templates
HidanKakuzuLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 136 }
HidanKakuzuLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 226 }

HidanKakuzuLayout.LightingPresets = {
	ForestDusk = {
		ClockTime = 17.5, Brightness = 1.75, Ambient = Color3.fromRGB(78, 92, 92), OutdoorAmbient = Color3.fromRGB(108, 124, 122),
		FogColor = Color3.fromRGB(132, 152, 154), AtmosphereDensity = 0.34, AtmosphereHaze = 2.0, CloudCover = 0.64,
	},
	ForestMist = {
		ClockTime = 16.4, Brightness = 1.85, Ambient = Color3.fromRGB(88, 104, 104), OutdoorAmbient = Color3.fromRGB(120, 138, 136),
		FogColor = Color3.fromRGB(152, 174, 174), AtmosphereDensity = 0.38, AtmosphereHaze = 2.3, CloudCover = 0.72,
	},
	BloodMoonFog = {
		ClockTime = 18.2, Brightness = 1.55, Ambient = Color3.fromRGB(86, 74, 78), OutdoorAmbient = Color3.fromRGB(118, 98, 102),
		FogColor = Color3.fromRGB(142, 118, 122), AtmosphereDensity = 0.36, AtmosphereHaze = 2.2, CloudCover = 0.68,
	},
	BossRainDusk = {
		ClockTime = 18.4, Brightness = 1.60, Ambient = Color3.fromRGB(84, 88, 96), OutdoorAmbient = Color3.fromRGB(112, 118, 128),
		FogColor = Color3.fromRGB(126, 138, 154), AtmosphereDensity = 0.37, AtmosphereHaze = 2.4, CloudCover = 0.78,
	},
} :: { [string]: ZoneLightingProfile }

HidanKakuzuLayout.ZoneLightingProfiles = HidanKakuzuLayout.LightingPresets
HidanKakuzuLayout.TerrainBounds = {
	MinX = -340, MaxX = 340, MinY = -28, MaxY = 96, MinF = -180, MaxF = 400,
}

function HidanKakuzuLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function HidanKakuzuLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, HidanKakuzuLayout.TOTAL_ANTECHAMBERS, rng)
end

function HidanKakuzuLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?, excludeId: string?): string
	return Core.PickTemplateId(category, HidanKakuzuLayout.CombatTemplateIds, HidanKakuzuLayout.EventTemplateIds, HidanKakuzuLayout.BOSS_TEMPLATE_ID, visited, rng, excludeId)
end

function HidanKakuzuLayout.PickInitialTemplateId(rng: Random?): string
	return HidanKakuzuLayout.PickTemplateId("Combat", nil, rng, nil)
end

function HidanKakuzuLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function HidanKakuzuLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local cf = CFrame.new(HidanKakuzuLayout.ToWorld(origin, x, y, f))
	if yawDeg and yawDeg ~= 0 then
		return cf * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return cf
end

return HidanKakuzuLayout
