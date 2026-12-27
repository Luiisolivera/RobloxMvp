--!strict
-- Datos puros de diseño, plantillas no lineales, coordenadas y perfiles de iluminación
-- para el escenario de Deidara (Cañón de Arcilla Explosiva), 100% nativo (sin Hunyuan ni esculturas de criaturas).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossDeidara"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

export type VisualPreset =
	"Combat_BocaCanon"
	| "Combat_FosasC1"
	| "Combat_RiscoEsculturas"
	| "Combat_BordeMesa"
	| "Combat_GargantaOcre"
	| "Combat_AnfiteatroArcilla"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioArcilla"
	| "Event_ClaroReliquias"
	| "Boss_DeidaraCrater"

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

local DeidaraLayout = {}

DeidaraLayout.DEFAULT_ORIGIN = Vector3.new(16000, 0, 0)
DeidaraLayout.GROUND_Y = 2
DeidaraLayout.SEED = 2081

DeidaraLayout.TOTAL_ANTECHAMBERS = 7
DeidaraLayout.TOTAL_CHAMBERS = 8
DeidaraLayout.BOSS_ROUND = 8
DeidaraLayout.BOSS_TEMPLATE_ID = "Boss_DeidaraCrater"
DeidaraLayout.DEFAULT_START_TEMPLATE_ID = "Combat_BocaCanon"

DeidaraLayout.Palette = {
	SandLight = Color3.fromRGB(224, 178, 122),
	SandMid = Color3.fromRGB(198, 146, 94),
	SandDark = Color3.fromRGB(156, 108, 68),
	MesaLight = Color3.fromRGB(204, 134, 86),
	MesaMid = Color3.fromRGB(172, 104, 66),
	MesaDark = Color3.fromRGB(128, 74, 48),
	CraterAsh = Color3.fromRGB(98, 72, 54),
	CraterScorch = Color3.fromRGB(64, 46, 38),
	ClayWhite = Color3.fromRGB(238, 236, 228),
	ClayShade = Color3.fromRGB(204, 200, 188),
	ClayMound = Color3.fromRGB(226, 214, 184),
	ScrubGrass = Color3.fromRGB(122, 128, 74),
	StoneWall = Color3.fromRGB(192, 158, 118),
	StoneDark = Color3.fromRGB(142, 110, 82),
	WoodDark = Color3.fromRGB(98, 68, 44),
	WoodMid = Color3.fromRGB(134, 96, 60),
	WoodLight = Color3.fromRGB(164, 124, 84),
	BlastOrange = Color3.fromRGB(255, 136, 52),
	BlastYellow = Color3.fromRGB(255, 220, 108),
	SealSealed = Color3.fromRGB(234, 92, 52),
	SealOpen = Color3.fromRGB(94, 228, 194),
	PortalTeal = Color3.fromRGB(82, 228, 206),
	PortalViolet = Color3.fromRGB(156, 112, 228),
	PortalDeep = Color3.fromRGB(36, 96, 92),
	PortalDormant = Color3.fromRGB(64, 58, 54),
	EventGold = Color3.fromRGB(255, 206, 98),
	SunbeamColor = Color3.fromRGB(255, 240, 204),
}

DeidaraLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

DeidaraLayout.RoundZones = {
	"Deidara_S1", "Deidara_S2", "Deidara_S3", "Deidara_S4",
	"Deidara_S5", "Deidara_S6", "Deidara_S7", "Deidara_S8",
}

DeidaraLayout.CombatTemplateIds = {
	"Combat_BocaCanon", "Combat_FosasC1", "Combat_RiscoEsculturas",
	"Combat_BordeMesa", "Combat_GargantaOcre", "Combat_AnfiteatroArcilla",
}

DeidaraLayout.EventTemplateIds = {
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioArcilla", "Event_ClaroReliquias",
}

DeidaraLayout.AllTemplateIds = {
	"Combat_BocaCanon", "Combat_FosasC1", "Combat_RiscoEsculturas",
	"Combat_BordeMesa", "Combat_GargantaOcre", "Combat_AnfiteatroArcilla",
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioArcilla", "Event_ClaroReliquias",
	"Boss_DeidaraCrater",
}

DeidaraLayout.Templates = {
	Combat_BocaCanon = {
		Id = "Combat_BocaCanon", DisplayName = "Boca del Cañón de Arcilla", ShortName = "Cañón",
		Category = "Combat", Shape = "Rect",
		MinX = -58, MaxX = 58, MinF = 0, MaxF = 112, CenterX = 0, CenterF = 56,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_BocaCanon", LightingPreset = "CanyonDay",
		DoorBays = Core.ThreeSideDoorBays(58, 112, 56, 56, 18),
		EnemySpawns = Core.RectEnemySpawns(58, 16, 112, 16, 16, 8),
	},
	Combat_FosasC1 = {
		Id = "Combat_FosasC1", DisplayName = "Cráteres de Arcilla C1", ShortName = "Cráteres",
		Category = "Combat", Shape = "Rect",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 116, CenterX = 0, CenterF = 58,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_FosasC1", LightingPreset = "CanyonHighNoon",
		DoorBays = Core.ThreeSideDoorBays(64, 116, 58, 66, 18),
		EnemySpawns = Core.RectEnemySpawns(64, 16, 116, 18, 16, 8),
	},
	Combat_RiscoEsculturas = {
		Id = "Combat_RiscoEsculturas", DisplayName = "Risco de los Prismas", ShortName = "Risco",
		Category = "Combat", Shape = "Rect",
		MinX = -54, MaxX = 54, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_RiscoEsculturas", LightingPreset = "CanyonHighNoon",
		DoorBays = Core.ThreeSideDoorBays(54, 128, 72, 52, 18),
		EnemySpawns = Core.RectEnemySpawns(54, 16, 128, 16, 18, 8),
	},
	Combat_BordeMesa = {
		Id = "Combat_BordeMesa", DisplayName = "Borde de la Mesa", ShortName = "Mesa",
		Category = "Combat", Shape = "Rect",
		MinX = -60, MaxX = 60, MinF = 0, MaxF = 120, CenterX = 0, CenterF = 60,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_BordeMesa", LightingPreset = "CanyonDay",
		DoorBays = Core.ThreeSideDoorBays(60, 120, 60, 60, 18),
		EnemySpawns = Core.RectEnemySpawns(60, 16, 120, 16, 18, 8),
	},
	Combat_GargantaOcre = {
		Id = "Combat_GargantaOcre", DisplayName = "Garganta Ocre", ShortName = "Garganta",
		Category = "Combat", Shape = "Rect",
		MinX = -46, MaxX = 46, MinF = 0, MaxF = 134, CenterX = 0, CenterF = 67,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Combat_GargantaOcre", LightingPreset = "CanyonDay",
		DoorBays = Core.ThreeSideDoorBays(46, 134, 84, 50, 18),
		EnemySpawns = {
			{ X = -22, F = 50 }, { X = 22, F = 52 }, { X = -24, F = 78 }, { X = 24, F = 80 },
			{ X = -20, F = 104 }, { X = 20, F = 106 }, { X = 0, F = 68 }, { X = 0, F = 114 },
		},
	},
	Combat_AnfiteatroArcilla = {
		Id = "Combat_AnfiteatroArcilla", DisplayName = "Anfiteatro de Arcilla", ShortName = "Anfiteatro",
		Category = "Combat", Shape = "Circle",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, Radius = 64,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_AnfiteatroArcilla", LightingPreset = "CanyonBoss",
		DoorBays = {
			{ Index = 1, X = -63, F = 64, YawDeg = 90, Width = 18, Side = "Left" },
			{ Index = 2, X = 0, F = 127, YawDeg = 0, Width = 18, Side = "Front" },
			{ Index = 3, X = 63, F = 64, YawDeg = -90, Width = 18, Side = "Right" },
		},
		EnemySpawns = Core.CircleEnemySpawns(64, 64, 16, 18, 8),
	},
	Event_Mercader = {
		Id = "Event_Mercader", DisplayName = "Puesto del Cañón (Vacía)", ShortName = "Mercader",
		Category = "Event", EventKind = "Merchant", EventDescription = "Cámara vacía reservada para el futuro Mercader.",
		Shape = "Rect", MinX = -40, MaxX = 40, MinF = 0, MaxF = 76, CenterX = 0, CenterF = 38,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Event_Mercader", LightingPreset = "CanyonDay",
		DoorBays = Core.ThreeSideDoorBays(40, 76, 48, 38, 16), EnemySpawns = {}, EventSpot = { X = 0, F = 40 },
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado", DisplayName = "Refugio Ocre (Vacía)", ShortName = "Refugio",
		Category = "Event", EventKind = "HelperNPC", EventDescription = "Cámara vacía reservada para un personaje que ayude.",
		Shape = "Circle", MinX = -42, MaxX = 42, MinF = 0, MaxF = 84, CenterX = 0, CenterF = 42, Radius = 42,
		EntryF = 16, EntryWidth = 18, VisualPreset = "Event_RefugioAliado", LightingPreset = "CanyonDay",
		DoorBays = {
			{ Index = 1, X = -41, F = 42, YawDeg = 90, Width = 15, Side = "Left" },
			{ Index = 2, X = 0, F = 83, YawDeg = 0, Width = 15, Side = "Front" },
			{ Index = 3, X = 41, F = 42, YawDeg = -90, Width = 15, Side = "Right" },
		},
		EnemySpawns = {}, EventSpot = { X = 0, F = 44 },
	},
	Event_SantuarioArcilla = {
		Id = "Event_SantuarioArcilla", DisplayName = "Santuario de Esculturas (Vacía)", ShortName = "Santuario",
		Category = "Event", EventKind = "Shrine", EventDescription = "Cámara vacía reservada para una bendición o evento.",
		Shape = "Rect", MinX = -38, MaxX = 38, MinF = 0, MaxF = 86, CenterX = 0, CenterF = 43,
		EntryF = 16, EntryWidth = 18, VisualPreset = "Event_SantuarioArcilla", LightingPreset = "CanyonHighNoon",
		DoorBays = Core.ThreeSideDoorBays(38, 86, 43, 43, 15), EnemySpawns = {}, EventSpot = { X = 0, F = 46 },
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias", DisplayName = "Depósito Explosivo (Vacía)", ShortName = "Reliquias",
		Category = "Event", EventKind = "CustomEvent", EventDescription = "Cámara vacía reservada para eventos especiales o cofre.",
		Shape = "Rect", MinX = -44, MaxX = 44, MinF = 0, MaxF = 76, CenterX = 0, CenterF = 38,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Event_ClaroReliquias", LightingPreset = "CanyonDay",
		DoorBays = Core.ThreeSideDoorBays(44, 76, 38, 38, 16), EnemySpawns = {}, EventSpot = { X = 0, F = 40 },
	},
	Boss_DeidaraCrater = {
		Id = "Boss_DeidaraCrater", DisplayName = "Cráter de Deidara", ShortName = "Cráter Deidara",
		Category = "Boss", Shape = "Circle",
		MinX = -128, MaxX = 128, MinF = 0, MaxF = 256, CenterX = 0, CenterF = 128, Radius = 128,
		EntryF = 22, EntryWidth = 28, VisualPreset = "Boss_DeidaraCrater", LightingPreset = "CanyonBoss",
		DoorBays = {}, EnemySpawns = Core.CircleEnemySpawns(128, 128, 22, 26, 6),
	},
} :: { [string]: ZoneDef }

DeidaraLayout.Zones = DeidaraLayout.Templates
DeidaraLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 140 }
DeidaraLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 232 }

DeidaraLayout.LightingPresets = {
	CanyonDay = {
		ClockTime = 13.8, Brightness = 2.80,
		Ambient = Color3.fromRGB(132, 114, 96), OutdoorAmbient = Color3.fromRGB(178, 152, 124),
		FogColor = Color3.fromRGB(194, 218, 240), AtmosphereDensity = 0.24, AtmosphereHaze = 1.4, CloudCover = 0.42,
	},
	CanyonHighNoon = {
		ClockTime = 12.6, Brightness = 2.90,
		Ambient = Color3.fromRGB(140, 120, 98), OutdoorAmbient = Color3.fromRGB(186, 160, 128),
		FogColor = Color3.fromRGB(184, 216, 244), AtmosphereDensity = 0.22, AtmosphereHaze = 1.2, CloudCover = 0.36,
	},
	CanyonBoss = {
		ClockTime = 14.4, Brightness = 2.85,
		Ambient = Color3.fromRGB(136, 112, 94), OutdoorAmbient = Color3.fromRGB(182, 148, 118),
		FogColor = Color3.fromRGB(198, 220, 238), AtmosphereDensity = 0.26, AtmosphereHaze = 1.6, CloudCover = 0.48,
	},
} :: { [string]: ZoneLightingProfile }

DeidaraLayout.ZoneLightingProfiles = DeidaraLayout.LightingPresets

DeidaraLayout.TerrainBounds = {
	MinX = -340, MaxX = 340,
	MinY = -28, MaxY = 88,
	MinF = -180, MaxF = 400,
}

function DeidaraLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function DeidaraLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, DeidaraLayout.TOTAL_ANTECHAMBERS, rng)
end

function DeidaraLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?, excludeId: string?): string
	return Core.PickTemplateId(category, DeidaraLayout.CombatTemplateIds, DeidaraLayout.EventTemplateIds, DeidaraLayout.BOSS_TEMPLATE_ID, visited, rng, excludeId)
end

function DeidaraLayout.PickInitialTemplateId(rng: Random?): string
	return DeidaraLayout.PickTemplateId("Combat", nil, rng, nil)
end

function DeidaraLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function DeidaraLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = DeidaraLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return DeidaraLayout
