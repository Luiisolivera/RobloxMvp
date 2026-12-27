--!strict
-- Datos puros de diseño, plantillas no lineales, coordenadas y perfiles de iluminación
-- para el Campo de Guerra / Cráter de Madara, 100% nativo (sin Hunyuan).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))
local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))

export type ChamberCategory = Core.ChamberCategory
export type EventKind = Core.EventKind
export type ZoneShape = Core.ZoneShape
export type GateStyle = "Combat" | "Event" | "BossMadara"
export type DoorBayDef = Core.DoorBayDef
export type DoorOffer = Core.DoorOffer
export type SpawnPointDef = Core.SpawnPointDef

export type VisualPreset =
	"Combat_LlanuraCalcinada"
	| "Combat_CampoEspadas"
	| "Combat_CrestaMeteoros"
	| "Combat_BordeTsukuyomi"
	| "Combat_TrincheraMagma"
	| "Combat_RaicesDivinas"
	| "Event_Mercader"
	| "Event_RefugioAliado"
	| "Event_SantuarioGuerra"
	| "Event_ClaroReliquias"
	| "Boss_MadaraCrater"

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

local MadaraLayout = {}

MadaraLayout.DEFAULT_ORIGIN = Vector3.new(14000, 0, 0)
MadaraLayout.GROUND_Y = 2
MadaraLayout.SEED = 2121

MadaraLayout.TOTAL_ANTECHAMBERS = 7
MadaraLayout.TOTAL_CHAMBERS = 8
MadaraLayout.BOSS_ROUND = 8
MadaraLayout.BOSS_TEMPLATE_ID = "Boss_MadaraCrater"
MadaraLayout.DEFAULT_START_TEMPLATE_ID = "Combat_LlanuraCalcinada"

MadaraLayout.Palette = {
	ScorchedGround = Color3.fromRGB(92, 68, 56),
	AshMid = Color3.fromRGB(72, 58, 52),
	RockDark = Color3.fromRGB(54, 44, 42),
	CraterRock = Color3.fromRGB(64, 52, 48),
	MeteorRock = Color3.fromRGB(78, 56, 48),
	MagmaCrimson = Color3.fromRGB(238, 62, 44),
	MagmaOrange = Color3.fromRGB(255, 134, 48),
	BloodMoon = Color3.fromRGB(214, 38, 46),
	BloodHalo = Color3.fromRGB(255, 96, 82),
	RootWood = Color3.fromRGB(84, 58, 44),
	RootDark = Color3.fromRGB(52, 36, 28),
	BladeSteel = Color3.fromRGB(162, 168, 178),
	BannerRed = Color3.fromRGB(154, 38, 42),
	SealSealed = Color3.fromRGB(238, 68, 52),
	SealOpen = Color3.fromRGB(255, 212, 108),
	PortalGold = Color3.fromRGB(255, 214, 112),
	PortalSky = Color3.fromRGB(158, 224, 255),
	PortalDeep = Color3.fromRGB(72, 56, 32),
	PortalDormant = Color3.fromRGB(52, 44, 42),
	EventGold = Color3.fromRGB(255, 212, 104),
	EmberTint = Color3.fromRGB(255, 152, 88),
}

MadaraLayout.SlotMeta = Core.DEFAULT_SLOT_META :: { [Types.UpgradableSlot]: { Label: string, KeyHint: string, Color: Color3 } }

MadaraLayout.RoundZones = {
	"Madara_S1", "Madara_S2", "Madara_S3", "Madara_S4",
	"Madara_S5", "Madara_S6", "Madara_S7", "Madara_S8",
}

MadaraLayout.CombatTemplateIds = {
	"Combat_LlanuraCalcinada", "Combat_CampoEspadas", "Combat_CrestaMeteoros",
	"Combat_BordeTsukuyomi", "Combat_TrincheraMagma", "Combat_RaicesDivinas",
}

MadaraLayout.EventTemplateIds = {
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioGuerra", "Event_ClaroReliquias",
}

MadaraLayout.AllTemplateIds = {
	"Combat_LlanuraCalcinada", "Combat_CampoEspadas", "Combat_CrestaMeteoros",
	"Combat_BordeTsukuyomi", "Combat_TrincheraMagma", "Combat_RaicesDivinas",
	"Event_Mercader", "Event_RefugioAliado", "Event_SantuarioGuerra", "Event_ClaroReliquias",
	"Boss_MadaraCrater",
}

MadaraLayout.Templates = {
	Combat_LlanuraCalcinada = {
		Id = "Combat_LlanuraCalcinada", DisplayName = "Llanura Calcinada", ShortName = "Llanura",
		Category = "Combat", Shape = "Rect",
		MinX = -62, MaxX = 62, MinF = 0, MaxF = 116, CenterX = 0, CenterF = 58,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_LlanuraCalcinada", LightingPreset = "WarCrimson",
		DoorBays = Core.ThreeSideDoorBays(62, 116, 58, 58, 18),
		EnemySpawns = Core.RectEnemySpawns(62, 16, 116, 16, 16, 8),
	},
	Combat_CampoEspadas = {
		Id = "Combat_CampoEspadas", DisplayName = "Campo de Espadas Caídas", ShortName = "Espadas",
		Category = "Combat", Shape = "Rect",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 120, CenterX = 0, CenterF = 60,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_CampoEspadas", LightingPreset = "BloodMoon",
		DoorBays = Core.ThreeSideDoorBays(64, 120, 60, 60, 18),
		EnemySpawns = Core.RectEnemySpawns(64, 16, 120, 16, 16, 8),
	},
	Combat_CrestaMeteoros = {
		Id = "Combat_CrestaMeteoros", DisplayName = "Cresta de los Meteoros", ShortName = "Meteoros",
		Category = "Combat", Shape = "Rect",
		MinX = -60, MaxX = 60, MinF = 0, MaxF = 124, CenterX = 0, CenterF = 62,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_CrestaMeteoros", LightingPreset = "WarCrimson",
		DoorBays = Core.ThreeSideDoorBays(60, 124, 62, 62, 18),
		EnemySpawns = Core.RectEnemySpawns(60, 16, 124, 16, 16, 8),
	},
	Combat_BordeTsukuyomi = {
		Id = "Combat_BordeTsukuyomi", DisplayName = "Borde del Tsukuyomi", ShortName = "Tsukuyomi",
		Category = "Combat", Shape = "Circle",
		MinX = -64, MaxX = 64, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64, Radius = 64,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_BordeTsukuyomi", LightingPreset = "BloodMoon",
		DoorBays = {
			{ Index = 1, X = -63, F = 64, YawDeg = 90, Width = 18, Side = "Left" },
			{ Index = 2, X = 0, F = 127, YawDeg = 0, Width = 18, Side = "Front" },
			{ Index = 3, X = 63, F = 64, YawDeg = -90, Width = 18, Side = "Right" },
		},
		EnemySpawns = Core.CircleEnemySpawns(64, 64, 16, 18, 8),
	},
	Combat_TrincheraMagma = {
		Id = "Combat_TrincheraMagma", DisplayName = "Trinchera de Magma", ShortName = "Magma",
		Category = "Combat", Shape = "Rect",
		MinX = -56, MaxX = 56, MinF = 0, MaxF = 128, CenterX = 0, CenterF = 64,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Combat_TrincheraMagma", LightingPreset = "WarCrimson",
		DoorBays = Core.ThreeSideDoorBays(56, 128, 64, 64, 18),
		EnemySpawns = Core.RectEnemySpawns(56, 16, 128, 16, 16, 8),
	},
	Combat_RaicesDivinas = {
		Id = "Combat_RaicesDivinas", DisplayName = "Raíces del Árbol Divino", ShortName = "Raíces",
		Category = "Combat", Shape = "Rect",
		MinX = -62, MaxX = 62, MinF = 0, MaxF = 122, CenterX = 0, CenterF = 61,
		EntryF = 16, EntryWidth = 22, VisualPreset = "Combat_RaicesDivinas", LightingPreset = "BloodMoon",
		DoorBays = Core.ThreeSideDoorBays(62, 122, 61, 61, 18),
		EnemySpawns = Core.RectEnemySpawns(62, 16, 122, 16, 16, 8),
	},
	Event_Mercader = {
		Id = "Event_Mercader", DisplayName = "Campamento del Mercader (Vacía)", ShortName = "Mercader",
		Category = "Event", EventKind = "Merchant", EventDescription = "Cámara vacía reservada para el futuro Mercader.",
		Shape = "Rect", MinX = -42, MaxX = 42, MinF = 0, MaxF = 78, CenterX = 0, CenterF = 39,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Event_Mercader", LightingPreset = "WarCrimson",
		DoorBays = Core.ThreeSideDoorBays(42, 78, 39, 39, 16), EnemySpawns = {}, EventSpot = { X = 0, F = 42 },
	},
	Event_RefugioAliado = {
		Id = "Event_RefugioAliado", DisplayName = "Refugio de la Alianza (Vacía)", ShortName = "Refugio",
		Category = "Event", EventKind = "HelperNPC", EventDescription = "Cámara vacía reservada para un personaje que ayude.",
		Shape = "Circle", MinX = -42, MaxX = 42, MinF = 0, MaxF = 84, CenterX = 0, CenterF = 42, Radius = 42,
		EntryF = 16, EntryWidth = 18, VisualPreset = "Event_RefugioAliado", LightingPreset = "BloodMoon",
		DoorBays = {
			{ Index = 1, X = -41, F = 42, YawDeg = 90, Width = 15, Side = "Left" },
			{ Index = 2, X = 0, F = 83, YawDeg = 0, Width = 15, Side = "Front" },
			{ Index = 3, X = 41, F = 42, YawDeg = -90, Width = 15, Side = "Right" },
		},
		EnemySpawns = {}, EventSpot = { X = 0, F = 44 },
	},
	Event_SantuarioGuerra = {
		Id = "Event_SantuarioGuerra", DisplayName = "Santuario de Guerra (Vacía)", ShortName = "Santuario",
		Category = "Event", EventKind = "Shrine", EventDescription = "Cámara vacía reservada para una bendición o evento.",
		Shape = "Rect", MinX = -40, MaxX = 40, MinF = 0, MaxF = 84, CenterX = 0, CenterF = 42,
		EntryF = 16, EntryWidth = 18, VisualPreset = "Event_SantuarioGuerra", LightingPreset = "WarCrimson",
		DoorBays = Core.ThreeSideDoorBays(40, 84, 42, 42, 15), EnemySpawns = {}, EventSpot = { X = 0, F = 44 },
	},
	Event_ClaroReliquias = {
		Id = "Event_ClaroReliquias", DisplayName = "Reliquias de los Sabios (Vacía)", ShortName = "Reliquias",
		Category = "Event", EventKind = "CustomEvent", EventDescription = "Cámara vacía reservada para eventos especiales o cofre.",
		Shape = "Rect", MinX = -44, MaxX = 44, MinF = 0, MaxF = 78, CenterX = 0, CenterF = 39,
		EntryF = 16, EntryWidth = 20, VisualPreset = "Event_ClaroReliquias", LightingPreset = "WarCrimson",
		DoorBays = Core.ThreeSideDoorBays(44, 78, 39, 39, 16), EnemySpawns = {}, EventSpot = { X = 0, F = 42 },
	},
	Boss_MadaraCrater = {
		Id = "Boss_MadaraCrater", DisplayName = "Cráter de la Guerra (Madara)", ShortName = "Cráter Madara",
		Category = "Boss", Shape = "Circle",
		MinX = -148, MaxX = 148, MinF = 14, MaxF = 310, CenterX = 0, CenterF = 162, Radius = 148,
		EntryF = 30, EntryWidth = 30, VisualPreset = "Boss_MadaraCrater", LightingPreset = "MadaraBoss",
		DoorBays = {}, EnemySpawns = Core.CircleEnemySpawns(162, 148, 30, 30, 6),
	},
} :: { [string]: ZoneDef }

MadaraLayout.Zones = MadaraLayout.Templates
MadaraLayout.BOSS_SPAWN_LOCAL = { X = 0, F = 162 }
MadaraLayout.EXIT_PORTAL_LOCAL = { X = 0, F = 268 }

MadaraLayout.LightingPresets = {
	WarCrimson = {
		ClockTime = 18.2, Brightness = 1.95,
		Ambient = Color3.fromRGB(112, 72, 64), OutdoorAmbient = Color3.fromRGB(148, 88, 76),
		FogColor = Color3.fromRGB(154, 78, 66), AtmosphereDensity = 0.34, AtmosphereHaze = 2.2, CloudCover = 0.62,
	},
	BloodMoon = {
		ClockTime = 19.4, Brightness = 1.75,
		Ambient = Color3.fromRGB(108, 56, 56), OutdoorAmbient = Color3.fromRGB(142, 68, 64),
		FogColor = Color3.fromRGB(136, 54, 54), AtmosphereDensity = 0.38, AtmosphereHaze = 2.4, CloudCover = 0.56,
	},
	MadaraBoss = {
		ClockTime = 19.8, Brightness = 1.85,
		Ambient = Color3.fromRGB(118, 62, 58), OutdoorAmbient = Color3.fromRGB(158, 78, 68),
		FogColor = Color3.fromRGB(148, 58, 52), AtmosphereDensity = 0.36, AtmosphereHaze = 2.3, CloudCover = 0.58,
	},
} :: { [string]: ZoneLightingProfile }

MadaraLayout.ZoneLightingProfiles = MadaraLayout.LightingPresets

MadaraLayout.TerrainBounds = {
	MinX = -360, MaxX = 360,
	MinY = -28, MaxY = 98,
	MinF = -180, MaxF = 440,
}

function MadaraLayout.GetActiveDoorBayIndices(doorCount: number, rng: Random?): { number }
	return Core.GetActiveDoorBayIndices(doorCount, rng)
end

function MadaraLayout.RollDoorCount(stepNumber: number, rng: Random?): number
	return Core.RollDoorCount(stepNumber, MadaraLayout.TOTAL_ANTECHAMBERS, rng)
end

function MadaraLayout.PickTemplateId(category: ChamberCategory, visited: { [string]: boolean }?, rng: Random?, excludeId: string?): string
	return Core.PickTemplateId(category, MadaraLayout.CombatTemplateIds, MadaraLayout.EventTemplateIds, MadaraLayout.BOSS_TEMPLATE_ID, visited, rng, excludeId)
end

function MadaraLayout.PickInitialTemplateId(rng: Random?): string
	return MadaraLayout.PickTemplateId("Combat", nil, rng, nil)
end

function MadaraLayout.ToWorld(origin: Vector3, x: number, y: number, f: number): Vector3
	return origin + Vector3.new(x, y, -f)
end

function MadaraLayout.ToCFrame(origin: Vector3, x: number, y: number, f: number, yawDeg: number?): CFrame
	local pos = MadaraLayout.ToWorld(origin, x, y, f)
	if yawDeg and yawDeg ~= 0 then
		return CFrame.new(pos) * CFrame.Angles(0, math.rad(yawDeg), 0)
	end
	return CFrame.new(pos)
end

return MadaraLayout
