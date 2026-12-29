--!strict
-- Registro centralizado de la cadena de 9 escenarios del arco de Naruto.
-- Orden exacto conectado por portales 3D:
--   1. Zabuza -> 2. Kimimaro -> 3. Gaara ->
--   4. Deidara -> 5. Hidan/Kakuzu -> 6. Pain (Naruto) ->
--   7. Kabuto -> 8. Obito -> 9. Madara (Final)
--
-- Regla de progresión:
--   * Cámaras 1..4: combates contra enemigos básicos; la puerta sellada solo se abre
--     al eliminar a todos los enemigos de la cámara (y elegir poder si hay disponible).
--   * Cámara 5 (Sala de Minijefe/Jefe): queda vacía por ahora; el portal 3D al siguiente
--     mapa permanece sellado hasta que se derrote al jefe/minijefe mediante
--     BindBossModel() o MarkBossDefeated().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local MapsFolder = script.Parent

local ZabuzaFolder = MapsFolder:WaitForChild("Zabuza")
local KimimaroFolder = MapsFolder:WaitForChild("Kimimaro")
local GaaraFolder = MapsFolder:WaitForChild("Gaara")
local DeidaraFolder = MapsFolder:WaitForChild("Deidara")
local HidanKakuzuFolder = MapsFolder:WaitForChild("HidanKakuzu")
local NarutoFolder = MapsFolder:WaitForChild("Naruto")
local KabutoFolder = MapsFolder:WaitForChild("Kabuto")
local ObitoFolder = MapsFolder:WaitForChild("Obito")
local MadaraFolder = MapsFolder:WaitForChild("Madara")

local ZabuzaLayout = require(ZabuzaFolder:WaitForChild("ZabuzaLayout"))
local ZabuzaStage = require(ZabuzaFolder:WaitForChild("ZabuzaStage"))

local KimimaroLayout = require(KimimaroFolder:WaitForChild("KimimaroLayout"))
local KimimaroStage = require(KimimaroFolder:WaitForChild("KimimaroStage"))

local GaaraLayout = require(GaaraFolder:WaitForChild("GaaraLayout"))
local GaaraStage = require(GaaraFolder:WaitForChild("GaaraStage"))

local DeidaraLayout = require(DeidaraFolder:WaitForChild("DeidaraLayout"))
local DeidaraStage = require(DeidaraFolder:WaitForChild("DeidaraStage"))

local HidanKakuzuLayout = require(HidanKakuzuFolder:WaitForChild("HidanKakuzuLayout"))
local HidanKakuzuStage = require(HidanKakuzuFolder:WaitForChild("HidanKakuzuStage"))

local NarutoLayout = require(NarutoFolder:WaitForChild("NarutoLayout"))
local NarutoStage = require(NarutoFolder:WaitForChild("NarutoStage"))

local KabutoLayout = require(KabutoFolder:WaitForChild("KabutoLayout"))
local KabutoStage = require(KabutoFolder:WaitForChild("KabutoStage"))

local ObitoLayout = require(ObitoFolder:WaitForChild("ObitoLayout"))
local ObitoStage = require(ObitoFolder:WaitForChild("ObitoStage"))

local MadaraLayout = require(MadaraFolder:WaitForChild("MadaraLayout"))
local MadaraStage = require(MadaraFolder:WaitForChild("MadaraStage"))

export type BossKind = "MiniBoss" | "Boss"

export type ArcStageDef = {
	Id: string,
	Order: number,
	DisplayName: string,
	BossArenaLabel: string,
	BossLabel: string,
	BossKind: BossKind,
	NextStageId: string?,
	Origin: Vector3,
	RoundZones: { string },
	TotalRounds: number?,
	FinalBossRound: number?,
	IsNonLinear: boolean?,
	BossTemplateId: string?,
	Build: () -> Model,
	Clear: (() -> ())?,
	ApplyLighting: () -> (),
	ApplyZoneLighting: (zoneId: string) -> (),
	SetZoneGatesLocked: (stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?) -> (),
	GetZoneIdForRound: (roundNum: number) -> string,
	GetZoneEntryPosition: (zoneId: string) -> Vector3,
	GetZoneBounds: (zoneId: string, includeExit: boolean?) -> Types.ActiveZoneInfo,
	GetZoneEnemySpawns: (stage: Model, zoneId: string) -> { Vector3 },
	GetBossSpawn: (stage: Model, zoneId: string) -> Vector3,
	GetZoneExitTrigger: (stage: Model, zoneId: string) -> BasePart?,
	GetExitPortal: (stage: Model) -> Model?,
	GetExitPortalTrigger: (stage: Model) -> BasePart?,
	GetExitPortalPrompt: (stage: Model) -> ProximityPrompt?,
	SetExitPortalActive: (stage: Model, active: boolean, instant: boolean?) -> (),
	BindPortalToBoss: (stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?) -> (),
	IsEventChamber: (zoneId: string) -> boolean,
	-- Hooks opcionales exclusivos para escenarios NO LINEALES con puertas bifurcadas (ej. Zabuza)
	PickInitialTemplateId: (() -> string)?,
	LoadChamber: ((stage: Model, templateId: string, roundNum: number) -> Model)?,
	PickBranchOffers: ((roundNum: number, visitedTemplates: { [string]: boolean }?, candidateSlots: { any }?, isBeforeBoss: boolean?) -> { any })?,
	SetupBranchDoors: ((stage: Model, doorOffers: { any }, locked: boolean, instant: boolean?) -> ())?,
	SetBranchDoorsLocked: ((stage: Model, locked: boolean, instant: boolean?) -> ())?,
	GetDoorTriggers: ((stage: Model) -> { any })?,
	GetActiveTemplateId: ((stage: Model) -> string)?,
	GetActiveEntryPosition: ((stage: Model) -> Vector3)?,
	GetActiveZoneBounds: ((stage: Model, includeExit: boolean?) -> Types.ActiveZoneInfo)?,
	IsActiveEventChamber: ((stage: Model) -> boolean)?,
	GetActiveEventLabel: ((stage: Model) -> string?)?,
	ResetBossEncounter: ((stage: Model, instant: boolean?) -> ())?,
	SetBossFightPhase: ((stage: Model, phase: string, instant: boolean?) -> ())?,
}

local function findPortalPrompt(portal: Model?): ProximityPrompt?
	if not portal then
		return nil
	end
	local core = portal:FindFirstChild("PortalCore")
	if core then
		local prompt = core:FindFirstChildOfClass("ProximityPrompt")
		if prompt then
			return prompt
		end
	end
	return portal:FindFirstChildWhichIsA("ProximityPrompt", true)
end

local function makeStandardAdapter(config: {
	Id: string,
	Order: number,
	DisplayName: string,
	BossArenaLabel: string,
	BossLabel: string,
	BossKind: BossKind,
	NextStageId: string?,
	Origin: Vector3,
	StageModule: any,
	UsesZoneIdForBossSpawn: boolean?,
	UseBlenderLandmarks: boolean?,
}): ArcStageDef
	local stageMod = config.StageModule
	local orig = config.Origin

	local adapter: ArcStageDef = {
		Id = config.Id,
		Order = config.Order,
		DisplayName = config.DisplayName,
		BossArenaLabel = config.BossArenaLabel,
		BossLabel = config.BossLabel,
		BossKind = config.BossKind,
		NextStageId = config.NextStageId,
		Origin = orig,
		RoundZones = stageMod.ROUND_ZONES,

		Build = function(): Model
			local built: Model = stageMod.Build({
				Origin = orig,
				ApplyLighting = false,
				CreateSpawnLocation = false,
				UseBlenderLandmarks = if config.UseBlenderLandmarks ~= nil then config.UseBlenderLandmarks else false,
			})
			built:SetAttribute("ArcStageId", config.Id)
			built:SetAttribute("ArcStageOrder", config.Order)
			built:SetAttribute("ArcNextStageId", config.NextStageId or "")
			built:SetAttribute("ArcBossKind", config.BossKind)
			built:SetAttribute("ArcBossDefeated", false)
			-- El portal 3D inicia sellado hasta derrotar al jefe/minijefe de la sala final.
			stageMod.SetExitPortalActive(built, false, true)
			return built
		end,

		Clear = if stageMod.Clear
			then function()
				stageMod.Clear(orig)
			end
			else nil,

		ApplyLighting = function()
			stageMod.ApplyLighting()
		end,

		ApplyZoneLighting = function(zoneId: string)
			stageMod.ApplyZoneLighting(zoneId)
		end,

		SetZoneGatesLocked = function(stage: Model, zoneId: string, lockEntry: boolean, lockExit: boolean, instant: boolean?)
			stageMod.SetZoneGatesLocked(stage, zoneId, lockEntry, lockExit, instant)
		end,

		GetZoneIdForRound = function(roundNum: number): string
			return stageMod.GetZoneIdForRound(roundNum)
		end,

		GetZoneEntryPosition = function(zoneId: string): Vector3
			return stageMod.GetZoneEntryPosition(zoneId, orig)
		end,

		GetZoneBounds = function(zoneId: string, includeExit: boolean?): Types.ActiveZoneInfo
			return stageMod.GetZoneBounds(zoneId, orig, includeExit)
		end,

		GetZoneEnemySpawns = function(stage: Model, zoneId: string): { Vector3 }
			return stageMod.GetZoneEnemySpawns(stage, zoneId)
		end,

		GetBossSpawn = function(stage: Model, zoneId: string): Vector3
			if config.UsesZoneIdForBossSpawn then
				return stageMod.GetBossSpawn(stage, zoneId, orig)
			end
			return stageMod.GetBossSpawn(stage, orig)
		end,

		GetZoneExitTrigger = function(stage: Model, zoneId: string): BasePart?
			return stageMod.GetZoneExitTrigger(stage, zoneId)
		end,

		GetExitPortal = function(stage: Model): Model?
			return stageMod.GetExitPortal(stage)
		end,

		GetExitPortalTrigger = function(stage: Model): BasePart?
			return stageMod.GetExitPortalTrigger(stage)
		end,

		GetExitPortalPrompt = function(stage: Model): ProximityPrompt?
			return findPortalPrompt(stageMod.GetExitPortal(stage))
		end,

		SetExitPortalActive = function(stage: Model, active: boolean, instant: boolean?)
			stageMod.SetExitPortalActive(stage, active, instant)
		end,

		BindPortalToBoss = function(stage: Model, bossModel: Model, onEnterPortal: ((player: Player) -> ())?)
			stageMod.BindPortalToBoss(stage, bossModel, onEnterPortal)
		end,

		IsEventChamber = function(zoneId: string): boolean
			if stageMod.IsEventChamber then
				return stageMod.IsEventChamber(zoneId)
			end
			return false
		end,
	}

	return adapter
end

local function attachNonLinearHooks(adapter: ArcStageDef, layoutMod: any, stageMod: any): ArcStageDef
	adapter.TotalRounds = layoutMod.TOTAL_CHAMBERS
	adapter.FinalBossRound = layoutMod.BOSS_ROUND
	adapter.IsNonLinear = true
	adapter.BossTemplateId = layoutMod.BOSS_TEMPLATE_ID
	adapter.PickInitialTemplateId = function(): string
		return layoutMod.PickInitialTemplateId()
	end
	adapter.LoadChamber = function(stage: Model, templateId: string, roundNum: number): Model
		return stageMod.LoadChamber(stage, templateId, roundNum, false)
	end
	adapter.PickBranchOffers = function(
		roundNum: number,
		visitedTemplates: { [string]: boolean }?,
		candidateSlots: { any }?,
		isBeforeBoss: boolean?
	): { any }
		return stageMod.PickBranchOffers(roundNum, visitedTemplates, candidateSlots, isBeforeBoss)
	end
	adapter.SetupBranchDoors = function(stage: Model, doorOffers: { any }, locked: boolean, instant: boolean?)
		stageMod.SetupBranchDoors(stage, doorOffers, locked, instant)
	end
	adapter.SetBranchDoorsLocked = function(stage: Model, locked: boolean, instant: boolean?)
		stageMod.SetBranchDoorsLocked(stage, locked, instant)
	end
	adapter.GetDoorTriggers = function(stage: Model): { any }
		return stageMod.GetDoorTriggers(stage)
	end
	adapter.GetActiveTemplateId = function(stage: Model): string
		return stageMod.GetActiveTemplateId(stage)
	end
	adapter.GetActiveEntryPosition = function(stage: Model): Vector3
		return stageMod.GetActiveEntryPosition(stage)
	end
	adapter.GetActiveZoneBounds = function(stage: Model, includeExit: boolean?): Types.ActiveZoneInfo
		return stageMod.GetActiveZoneBounds(stage, includeExit)
	end
	adapter.IsActiveEventChamber = function(stage: Model): boolean
		return stageMod.IsActiveEventChamber(stage)
	end
	adapter.GetActiveEventLabel = function(stage: Model): string?
		return stageMod.GetActiveEventLabel(stage)
	end
	if stageMod.ResetBossEncounter then
		adapter.ResetBossEncounter = function(stage: Model, instant: boolean?)
			stageMod.ResetBossEncounter(stage, instant)
		end
	end
	if stageMod.SetBossFightPhase then
		adapter.SetBossFightPhase = function(stage: Model, phase: string, instant: boolean?)
			stageMod.SetBossFightPhase(stage, phase, instant)
		end
	end
	return adapter
end

local NarutoArcRegistry = {}

NarutoArcRegistry.STAGE_ORDER = {
	"Zabuza",
	"Kimimaro",
	"Gaara",
	"Deidara",
	"HidanKakuzu",
	"Naruto",
	"Kabuto",
	"Obito",
	"Madara",
}

NarutoArcRegistry.FIRST_STAGE_ID = "Zabuza"
NarutoArcRegistry.PAIN_STAGE_ID = "Naruto"
NarutoArcRegistry.FINAL_STAGE_ID = "Madara"

NarutoArcRegistry.Stages = {
	Zabuza = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Zabuza",
			Order = 1,
			DisplayName = "Puente de la Niebla · Zabuza",
			BossArenaLabel = "Altar de la Niebla (Zabuza)",
			BossLabel = "Zabuza Momochi",
			BossKind = "MiniBoss",
			NextStageId = "Kimimaro",
			Origin = ZabuzaLayout.DEFAULT_ORIGIN,
			StageModule = ZabuzaStage,
		}),
		ZabuzaLayout,
		ZabuzaStage
	),

	Kimimaro = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Kimimaro",
			Order = 2,
			DisplayName = "Bosque de Helechos · Kimimaro",
			BossArenaLabel = "Altar del Helecho (Kimimaro)",
			BossLabel = "Kimimaro Kaguya",
			BossKind = "MiniBoss",
			NextStageId = "Gaara",
			Origin = KimimaroLayout.DEFAULT_ORIGIN,
			StageModule = KimimaroStage,
		}),
		KimimaroLayout,
		KimimaroStage
	),

	Gaara = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Gaara",
			Order = 3,
			DisplayName = "Estadio Chunin · Gaara / Shukaku",
			BossArenaLabel = "Estadio Chunin (Gaara / Shukaku)",
			BossLabel = "Gaara / Shukaku",
			BossKind = "Boss",
			NextStageId = "Deidara",
			Origin = GaaraLayout.DEFAULT_ORIGIN,
			StageModule = GaaraStage,
		}),
		GaaraLayout,
		GaaraStage
	),

	Deidara = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Deidara",
			Order = 4,
			DisplayName = "Cañón de Arcilla · Deidara",
			BossArenaLabel = "Cráter de Deidara",
			BossLabel = "Deidara",
			BossKind = "MiniBoss",
			NextStageId = "HidanKakuzu",
			Origin = DeidaraLayout.DEFAULT_ORIGIN,
			StageModule = DeidaraStage,
		}),
		DeidaraLayout,
		DeidaraStage
	),

	HidanKakuzu = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "HidanKakuzu",
			Order = 5,
			DisplayName = "Bosque de Jashin · Hidan y Kakuzu",
			BossArenaLabel = "Claro de Hidan y Kakuzu",
			BossLabel = "Hidan y Kakuzu",
			BossKind = "MiniBoss",
			NextStageId = "Naruto",
			Origin = HidanKakuzuLayout.DEFAULT_ORIGIN,
			StageModule = HidanKakuzuStage,
		}),
		HidanKakuzuLayout,
		HidanKakuzuStage
	),

	Naruto = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Naruto",
			Order = 6,
			DisplayName = "Konoha Asediada · Pain",
			BossArenaLabel = "Cráter de Pain",
			BossLabel = "Pain",
			BossKind = "Boss",
			NextStageId = "Kabuto",
			Origin = NarutoLayout.DEFAULT_ORIGIN,
			StageModule = NarutoStage,
			UsesZoneIdForBossSpawn = true,
		}),
		NarutoLayout,
		NarutoStage
	),

	Kabuto = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Kabuto",
			Order = 7,
			DisplayName = "Cueva del Sabio · Kabuto",
			BossArenaLabel = "Cueva del Sabio Serpiente (Kabuto)",
			BossLabel = "Kabuto Yakushi",
			BossKind = "MiniBoss",
			NextStageId = "Obito",
			Origin = KabutoLayout.DEFAULT_ORIGIN,
			StageModule = KabutoStage,
		}),
		KabutoLayout,
		KabutoStage
	),

	Obito = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Obito",
			Order = 8,
			DisplayName = "Dimensión Kamui · Obito",
			BossArenaLabel = "Núcleo de Kamui (Obito)",
			BossLabel = "Obito Uchiha",
			BossKind = "MiniBoss",
			NextStageId = "Madara",
			Origin = ObitoLayout.DEFAULT_ORIGIN,
			StageModule = ObitoStage,
		}),
		ObitoLayout,
		ObitoStage
	),

	Madara = attachNonLinearHooks(
		makeStandardAdapter({
			Id = "Madara",
			Order = 9,
			DisplayName = "Campo de Guerra · Madara",
			BossArenaLabel = "Cráter de la Luna Carmesí (Madara)",
			BossLabel = "Madara Uchiha",
			BossKind = "Boss",
			NextStageId = nil,
			Origin = MadaraLayout.DEFAULT_ORIGIN,
			StageModule = MadaraStage,
		}),
		MadaraLayout,
		MadaraStage
	),
} :: { [string]: ArcStageDef }

local bossDefeatedCallbacks: { (stageId: string) -> () } = {}

function NarutoArcRegistry.GetStage(stageId: string): ArcStageDef?
	return NarutoArcRegistry.Stages[stageId]
end

function NarutoArcRegistry.GetNextStageId(stageId: string): string?
	local def = NarutoArcRegistry.Stages[stageId]
	return if def then def.NextStageId else nil
end

function NarutoArcRegistry.GetStageCount(): number
	return #NarutoArcRegistry.STAGE_ORDER
end

-- Permite a GameServer escuchar cuando un script externo de jefe/minijefe notifica su derrota.
function NarutoArcRegistry.OnBossDefeated(callback: (stageId: string) -> ())
	table.insert(bossDefeatedCallbacks, callback)
end

-- Punto único para desbloquear el portal de salida de un mapa tras vencer a su jefe/minijefe.
function NarutoArcRegistry.NotifyBossDefeated(stageId: string)
	if not NarutoArcRegistry.Stages[stageId] then
		warn("[NarutoArcRegistry] Stage desconocido en NotifyBossDefeated: " .. tostring(stageId))
		return
	end
	for _, cb in ipairs(bossDefeatedCallbacks) do
		cb(stageId)
	end
end

-- Enlaza automáticamente un modelo de jefe/minijefe futuro con la derrota del escenario y apertura del portal.
function NarutoArcRegistry.BindBossModel(stageId: string, stageModel: Model, bossModel: Model)
	local def = NarutoArcRegistry.Stages[stageId]
	if not def then
		warn("[NarutoArcRegistry] Stage desconocido en BindBossModel: " .. tostring(stageId))
		return
	end
	if def.BindPortalToBoss then
		def.BindPortalToBoss(stageModel, bossModel, nil)
	else
		def.SetExitPortalActive(stageModel, false, true)
	end
	local room = stageModel:FindFirstChild("ActiveChamber")
	local version = (stageModel:GetAttribute("EncounterVersion") or 0) + 1
	stageModel:SetAttribute("EncounterVersion", version)
	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			if stageModel.Parent and stageModel:GetAttribute("EncounterVersion") == version
				and stageModel:FindFirstChild("ActiveChamber") == room then
				NarutoArcRegistry.NotifyBossDefeated(stageId)
			end
		end)
	end
end

return NarutoArcRegistry
