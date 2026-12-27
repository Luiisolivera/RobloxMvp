--!strict
-- Datos puros de diseño, plantillas no lineales, coordenadas y perfiles de iluminación
-- para la Aldea de Konoha bajo Asedio (Pain), 100% nativo (sin Blender ni Hunyuan).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossPain"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

export type VisualPreset =
	"Combat_PuertaKonoha"
	| "Combat_AldeaAsediada"
	| "Combat_PlazaHokage"
	| "Combat_CampoDevastado"
	| "Combat_CalleRuinas"
	| "Combat_TrincheraRinnegan"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioHoja"
	| "Event_ClaroReliquias"
	| "Boss_PainCrater"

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

local NarutoLayout = {}

NarutoLayout.DEFAULT_ORIGIN = Vector3.new(2000, 0, 0)
NarutoLayout.GROUND_Y = 2
NarutoLayout.SEED = 2026

NarutoLayout.TOTAL_ANTECHAMBERS = 7
NarutoLayout.TOTAL_CHAMBERS = 8
NarutoLayout.BOSS_ROUND = 8
NarutoLayout.BOSS_TEMPLATE_ID = "Boss_PainCrater"
NarutoLayout.DEFAULT_START_TEMPLATE_ID = "Combat_PuertaKonoha"

NarutoLayout.Palette = {
	Dirt = Color3.fromRGB(192, 158, 114),
	DirtDark = Color3.fromRGB(142, 110, 76),
	Grass = Color3.fromRGB(102, 134, 68),
	GrassDark = Color3.fromRGB(72, 102, 48),
	CliffRed = Color3.fromRGB(162, 92, 68),
	CliffDark = Color3.fromRGB(118, 66, 52),
	StoneMid = Color3.fromRGB(178, 168, 148),
	StoneLight = Color3.fromRGB(204, 196, 178),
	StoneDark = Color3.fromRGB(112, 106, 98),
	Concrete = Color3.fromRGB(148, 144, 136),
	ConcreteCrater = Color3.fromRGB(112, 104, 96),
	HouseWall = Color3.fromRGB(224, 210, 182),
	Wood = Color3.fromRGB(118, 84, 54),
	WoodDark = Color3.fromRGB(84, 56, 36),
	WoodLight = Color3.fromRGB(152, 116, 78),
	GreenTile = Color3.fromRGB(56, 116, 78),
	GreenTileDark = Color3.fromRGB(38, 86, 58),
	RoofRed = Color3.fromRGB(168, 56, 46),
	HokageRed = Color3.fromRGB(182, 68, 54),
	ToriiRed = Color3.fromRGB(186, 48, 42),
	BlackSteel = Color3.fromRGB(32, 30, 38),
	RustedMetal = Color3.fromRGB(132, 84, 58),
	WindowGlass = Color3.fromRGB(58, 72, 88),
	LanternGlow = Color3.fromRGB(255, 218, 142),
	RinneganViolet = Color3.fromRGB(168, 106, 255),
	AkatsukiCrimson = Color3.fromRGB(218, 46, 62),
	GravityCyan = Color3.fromRGB(122, 186, 255),
	SealSealed = Color3.fromRGB(246, 86, 52),
	SealOpen = Color3.fromRGB(88, 236, 168),
	PortalEmerald = Color3.fromRGB(86, 242, 212),
	PortalDeep = Color3.fromRGB(34, 64, 78),
	PortalDormant = Color3.fromRGB(52, 48, 60),
	EventGold = Color3.fromRGB(255, 204, 92),
	AshTint = Color3.fromRGB(216, 198, 182),
}

NarutoLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

NarutoLayout.RoundZones = {
	"Naruto_S1", "Naruto_S2", "Naruto_S3", "Naruto_S4",
	"Naruto_S5", "Naruto_S6", "Naruto_S7", "Naruto_S8",
}

NarutoLayout.CombatTemplateIds = {
	"Combat_PuertaKonoha", "Combat_AldeaAsediada", "Combat_PlazaHokage",
	"Combat_CampoDevastado", "Combat_CalleRuinas", "Combat_TrincheraRinnegan",
}

NarutoLayout.EventTemplateIds = {
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioHoja", "Event_ClaroReliquias",
}

NarutoLayout.AllTemplateIds = {
	"Combat_PuertaKonoha", "Combat_AldeaAsediada", "Combat_PlazaHokage",
	"Combat_CampoDevastado", "Combat_CalleRuinas", "Combat_TrincheraRinnegan",
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioHoja", "Event_ClaroReliquias",
	"Boss_PainCrater",
}

NarutoLayout.Templates = {
	Combat_PuertaKonoha = {
		Id = "Combat_PuertaKonoha", DisplayName = "Puerta Principal de Konoha", ShortName = "Puerta",
		Category = "Combat", Shape = "Rect",
		MinX = -68, MaxX = 68, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_PuertaKonoha", LightingPreset = "KonohaDusk",
		DoorBays = Core.ThreeSideDoorBays(68, 128, 64, 64, 22),
		EnemySpawns = Core.RectEnemySpawns(68, 16, 128, 16, 16, 5),
	},
	Combat_AldeaAsediada = {
		Id = "Combat_AldeaAsediada", DisplayName = "Avenida de la Aldea Asediada", ShortName = "Aldea",
		Category = "Combat", Shape = "Rect",
		MinX = -72, MaxX = 72, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_AldeaAsediada", LightingPreset = "SiegeDust",
		DoorBays = Core.ThreeSideDoorBays(72, 132, 66, 66, 22),
		EnemySpawns = Core.RectEnemySpawns(72, 16, 132, 16, 16, 6),
	},
	Combat_PlazaHokage = {
		Id = "Combat_PlazaHokage", DisplayName = "Plaza del Monumento Hokage", ShortName = "Plaza",
		Category = "Combat", Shape = "Circle",
		MinX = -66, MaxX = 66, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66, Radius = 66, EntryF = 18, EntryWidth = 26,
		VisualPreset = "Combat_PlazaHokage", LightingPreset = "KonohaDusk",
		DoorBays = {
			{ Index = 1, X = -65, F = 66, YawDeg = 90, Width = 22, Side = "Left" },
			{ Index = 2, X = 0, F = 131, YawDeg = 0, Width = 22, Side = "Front" },
			{ Index = 3, X = 65, F = 66, YawDeg = -90, Width = 22, Side = "Right" },
		},
		EnemySpawns = Core.CircleEnemySpawns(66, 66, 18, 18, 6),
	},
	Combat_CampoDevastado = {
		Id = "Combat_CampoDevastado", DisplayName = "Campo Devastado por Shinra", ShortName = "Devastado",
		Category = "Combat", Shape = "Rect",
		MinX = -74, MaxX = 74, MinF = 0, MaxF = 134, CenterX = 0, CenterF = 67, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_CampoDevastado", LightingPreset = "PainCrater",
		DoorBays = Core.ThreeSideDoorBays(74, 134, 67, 67, 22),
		EnemySpawns = Core.RectEnemySpawns(74, 16, 134, 16, 16, 6),
	},
	Combat_CalleRuinas = {
		Id = "Combat_CalleRuinas", DisplayName = "Calle de Casas en Ruinas", ShortName = "Ruinas",
		Category = "Combat", Shape = "Rect",
		MinX = -68, MaxX = 68, MinF = 0, MaxF = 130, CenterX = 0, CenterF = 65, EntryF = 16, EntryWidth = 26,
		VisualPreset = "Combat_CalleRuinas", LightingPreset = "SiegeDust",
		DoorBays = Core.ThreeSideDoorBays(68, 130, 65, 65, 22),
		EnemySpawns = Core.RectEnemySpawns(68, 16, 130, 16, 16, 5),
	},
	Combat_TrincheraRinnegan = {
		Id = "Combat_TrincheraRinnegan", DisplayName = "Trinchera del Rinnegan", ShortName = "Rinnegan",
		Category = "Combat", Shape = "Rect",
		MinX = -70, MaxX = 70, MinF = 0, MaxF = 132, CenterX = 0, CenterF = 66, EntryF = 16, EntryWidth = 28,
		VisualPreset = "Combat_TrincheraRinnegan", LightingPreset = "PainCrater",
		DoorBays = Core.ThreeSideDoorBays(70, 132, 66, 66, 22),
		EnemySpawns = Core.RectEnemySpawns(70, 16, 132, 16, 16, 6),
	},
	Event_Mercader = {
		Id = "Event_Mercader", DisplayName = "Puesto del Mercader (Vacío)", ShortName = "Mercader",
		Category = "Event", EventKind = "Merchant", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_Mercader", LightingPreset = "KonohaDusk",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Mercader",
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado", DisplayName = "Refugio de la Hoja (Vacío)", ShortName = "Aliado",
		Category = "Event", EventKind = "HelperNPC", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_RefugioAliado", LightingPreset = "KonohaDusk",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Aliado",
	},
	Event_SantuarioHoja = {
		Id = "Event_SantuarioHoja", DisplayName = "Santuario de la Hoja (Vacío)", ShortName = "Santuario",
		Category = "Event", EventKind = "Shrine", Shape = "Rect",
		MinX = -54, MaxX = 54, MinF = 0, MaxF = 96, CenterX = 0, CenterF = 48, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_SantuarioHoja", LightingPreset = "SiegeDust",
		DoorBays = Core.ThreeSideDoorBays(54, 96, 48, 48, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 52 }, EventDescription = "Cámara vacía — Santuario",
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias", DisplayName = "Almacén de Reliquias (Vacío)", ShortName = "Reliquias",
		Category = "Event", EventKind = "CustomEvent", Shape = "Rect",
		MinX = -52, MaxX = 52, MinF = 0, MaxF = 92, CenterX = 0, CenterF = 46, EntryF = 14, EntryWidth = 24,
		VisualPreset = "Event_ClaroReliquias", LightingPreset = "KonohaDusk",
		DoorBays = Core.ThreeSideDoorBays(52, 92, 46, 46, 20),
		EnemySpawns = {}, EventSpot = { X = 0, F = 50 }, EventDescription = "Cámara vacía — Reliquias",
	},
	Boss_PainCrater = {
		Id = "Boss_PainCrater", DisplayName = "Cráter de Konoha (Pain)", ShortName = "Cráter",
		Category = "Boss", Shape = "Circle",
		MinX = -132, MaxX = 132, MinF = 10, MaxF = 274, CenterX = 0, CenterF = 142, Radius = 132, EntryF = 30, EntryWidth = 30,
		VisualPreset = "Boss_PainCrater", LightingPreset = "PainCrater",
		DoorBays = {}, EnemySpawns = Core.CircleEnemySpawns(142, 132, 30, 26, 6),
	},
} :: { [string]: ZoneDef }

NarutoLayout.Zones = NarutoLayout.Templates
NarutoLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 142 }
NarutoLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 236 }

NarutoLayout.LightingPresets = {
	KonohaDusk = {
		ClockTime = 16.8, Brightness = 2.4, Ambient = Color3.fromRGB(118, 108, 96), OutdoorAmbient = Color3.fromRGB(154, 138, 122),
		FogColor = Color3.fromRGB(204, 184, 162), AtmosphereDensity = 0.28, AtmosphereHaze = 1.6, CloudCover = 0.52,
	},
	SiegeDust = {
		ClockTime = 17.4, Brightness = 2.0, Ambient = Color3.fromRGB(114, 98, 88), OutdoorAmbient = Color3.fromRGB(146, 124, 108),
		FogColor = Color3.fromRGB(186, 158, 138), AtmosphereDensity = 0.34, AtmosphereHaze = 2.1, CloudCover = 0.64,
	},
	PainCrater = {
		ClockTime = 18.0, Brightness = 1.85, Ambient = Color3.fromRGB(108, 94, 106), OutdoorAmbient = Color3.fromRGB(136, 118, 132),
		FogColor = Color3.fromRGB(162, 138, 148), AtmosphereDensity = 0.36, AtmosphereHaze = 2.3, CloudCover = 0.72,
	},
} :: { [string]: ZoneLightingProfile }

NarutoLayout.ZoneLightingProfiles = NarutoLayout.LightingPresets
NarutoLayout.TerrainBounds = {
	MinX = -340, MaxX = 340, MinY = -28, MaxY = 98, MinF = -180, MaxF = 410,
}

function NarutoLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function NarutoLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, NarutoLayout.TOTAL_ANTECHAMBERS, rng)
end

function NarutoLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?, excludeId: string?): string
	return Core.PickTemplateId(category, NarutoLayout.CombatTemplateIds, NarutoLayout.EventTemplateIds, NarutoLayout.BOSS_TEMPLATE_ID, visited, rng, excludeId)
end

function NarutoLayout.PickInitialTemplateId(rng: Random?): string
	return NarutoLayout.PickTemplateId("Combat", nil, rng, nil)
end

function NarutoLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function NarutoLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local cf = CFrame.new(NarutoLayout.ToWorld(origin, x, y, f))
	if yawDeg and yawDeg ~= 0 then
		return cf * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return cf
end

return NarutoLayout
