--!strict
-- Servidor principal: controla la Grieta, las 5 Salas (4 Antesalas + Jefe Final), Tienda (Ítems + Aumentos)
-- y delega el combate de héroes a CombatService / HeroRuntime.
-- [Cambio documentado — Rol 2 en coordinación con Rol 1] Se reemplazó la habilidad única de demo por el
-- despacho modular de CombatService, XP/niveles 1->15, compra de Aumentos e Ítems Anime, y estructura de 5 salas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Config = require(Shared:WaitForChild("Config"))
local Configs = Shared:WaitForChild("Configs")
local VorakConfig = require(Configs:WaitForChild("VorakConfig"))
local VaelConfig = require(Configs:WaitForChild("VaelConfig"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Skins = require(Shared:WaitForChild("Definitions"):WaitForChild("Skins"))
local Items = require(Shared:WaitForChild("Definitions"):WaitForChild("Items"))
local Augments = require(Shared:WaitForChild("Definitions"):WaitForChild("Augments"))
local Universes = require(Shared:WaitForChild("Definitions"):WaitForChild("Universes"))
local MidRankDemonConfig = require(Configs:WaitForChild("MidRankDemonConfig"))

local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local EnemyService = require(script.Parent:WaitForChild("EnemyService"))
local Services = script.Parent:WaitForChild("Services")
local AppearanceService = require(Services:WaitForChild("AppearanceService"))
local CombatService = require(Services:WaitForChild("CombatService"))
local CombatUtil = require(Services:WaitForChild("Combat"):WaitForChild("CombatUtil"))
local HeroRuntime = require(Services:WaitForChild("Combat"):WaitForChild("HeroRuntime"))
local MapsFolder = script.Parent:WaitForChild("Maps")
local NarutoArcRegistry = require(MapsFolder:WaitForChild("NarutoArcRegistry"))

-- Inicializar carpetas de assets predefinidos sin sobrescribir modelos existentes en Studio
AssetRegistry.EnsureAssetFolders()

-- Crear carpeta de Remotes
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local castAbilityRemote = Instance.new("RemoteEvent")
castAbilityRemote.Name = "CastAbility"
castAbilityRemote.Parent = remotes

local levelUpAbilityRemote = Instance.new("RemoteEvent")
levelUpAbilityRemote.Name = "LevelUpAbility"
levelUpAbilityRemote.Parent = remotes

local abilityEffectRemote = Instance.new("RemoteEvent")
abilityEffectRemote.Name = "AbilityEffect"
abilityEffectRemote.Parent = remotes

local buyShopItemRemote = Instance.new("RemoteEvent")
buyShopItemRemote.Name = "BuyShopItem"
buyShopItemRemote.Parent = remotes

local nextRoundRemote = Instance.new("RemoteEvent")
nextRoundRemote.Name = "NextRound"
nextRoundRemote.Parent = remotes

local leavePreviewRemote = Instance.new("RemoteEvent")
leavePreviewRemote.Name = "LeaveDungeonPreview"
leavePreviewRemote.Parent = remotes

local selectCharacterRemote = Instance.new("RemoteEvent")
selectCharacterRemote.Name = "SelectCharacter"
selectCharacterRemote.Parent = remotes

local selectSkinRemote = Instance.new("RemoteEvent")
selectSkinRemote.Name = "SelectSkin"
selectSkinRemote.Parent = remotes

local selectUniverseRemote = Instance.new("RemoteEvent")
selectUniverseRemote.Name = "SelectUniverse"
selectUniverseRemote.Parent = remotes

local stateUpdateRemote = Instance.new("RemoteEvent")
stateUpdateRemote.Name = "GameStateUpdate"
stateUpdateRemote.Parent = remotes

-- Construir mapa base (Lobby + Arena JJK)
local mapRefs = MapBuilder.Build()

-- Universos jugables desde el Lobby
local PLAYABLE_UNIVERSES: { [string]: boolean } = {
	BlackClover = true,
	JJK = true,
	Naruto = true,
}
local selectedUniverseId: Types.UniverseId = "BlackClover"
local activeUniverse = Universes[selectedUniverseId]
mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName

-- Estado por jugador
type PlayerState = {
	InRun: boolean,
	CharacterId: string,
	EquippedSkins: { [string]: string },
	RunGold: number,
	Fragments: number,
	DamageMult: number,
	CooldownMult: number,
	MaxHPBonus: number,
	WalkSpeedBonus: number,
	EquippedItems: { string },
	BestRound: number,
}

local playerStates: { [Player]: PlayerState } = {}

local function isInRun(player: Player): boolean
	local state = playerStates[player]
	return state ~= nil and state.InRun
end

local function getTotalRounds(): number
	if activeUniverse.Id == "BlackClover" or activeUniverse.Id == "Naruto" then
		return activeUniverse.TotalRounds
	end
	return if Config.DungeonPrototype.Enabled then Config.DungeonPrototype.MinibossRound else activeUniverse.TotalRounds
end

-- Estado global de la incursión
local runState = {
	Active = false,
	Phase = "Lobby", -- "Lobby" | "Combat" | "Boss" | "Shop" | "AwaitingMiniBoss"
	Round = 0,
	TotalRounds = getTotalRounds(),
	UniverseId = selectedUniverseId :: Types.UniverseId,
	ZoneId = "",
	ZoneName = "",
	ActiveZone = nil :: Types.ActiveZoneInfo?,
	EnemiesToKill = 0,
	EnemiesKilled = 0,
	EnemiesSpawned = 0,
	BossHealth = 0,
	BossMaxHealth = 0,
	BossName = "",
	IsFinalBoss = false,
	PowerPicked = false,
}

local function getOrCreateState(player: Player): PlayerState
	local st = playerStates[player]
	if not st then
		st = {
			InRun = false,
			CharacterId = Config.Hero.DefaultCharacterId,
			EquippedSkins = {},
			RunGold = 0,
			Fragments = 0,
			DamageMult = 1.0,
			CooldownMult = 1.0,
			MaxHPBonus = 0,
			WalkSpeedBonus = 0,
			EquippedItems = {},
			BestRound = 0,
		}
		playerStates[player] = st
	end
	return st
end

local function isMiniBossRound(roundNum: number): boolean
	for _, r in ipairs(activeUniverse.MiniBossRounds) do
		if r == roundNum then
			return true
		end
	end
	return false
end

local function getActiveSkin(st: PlayerState): Types.SkinDef?
	local skinId = st.EquippedSkins[st.CharacterId]
	local skinDef = Skins.GetById(skinId)
	if skinDef and skinDef.CharacterId == st.CharacterId then
		return skinDef
	end
	return nil
end

local function getAppearanceKey(st: PlayerState): string
	local skinDef = getActiveSkin(st)
	return if skinDef then (st.CharacterId .. ":" .. skinDef.Id) else st.CharacterId
end

local function syncPlayerSkinAttribute(player: Player, st: PlayerState)
	local skinDef = getActiveSkin(st)
	player:SetAttribute("EquippedSkinId", if skinDef then skinDef.Id else "")
end

local function pushState(player: Player, extra: { [string]: any }?)
	local st = getOrCreateState(player)
	local activeSkin = getActiveSkin(st)
	local payload: { [string]: any } = {
		InRun = st.InRun,
		CharacterId = st.CharacterId,
		SkinId = if activeSkin then activeSkin.Id else "",
		RunGold = st.RunGold,
		Fragments = st.Fragments,
		DamageMult = st.DamageMult,
		CooldownMult = st.CooldownMult,
		EquippedItems = st.EquippedItems,
		BestRound = st.BestRound,
		Phase = runState.Phase,
		Round = runState.Round,
		TotalRounds = runState.TotalRounds,
		DungeonPrototype = Config.DungeonPrototype.Enabled,
		UniverseId = activeUniverse.Id,
		UniverseDisplayName = activeUniverse.DisplayName,
		ZoneName = runState.ZoneName,
		ActiveZone = runState.ActiveZone,
		IsFinalBoss = runState.IsFinalBoss,
		EnemiesKilled = runState.EnemiesKilled,
		EnemiesToKill = runState.EnemiesToKill,
		BossHealth = runState.BossHealth,
		BossMaxHealth = runState.BossMaxHealth,
		BossName = runState.BossName,
		PowerPicked = runState.PowerPicked,
		Hero = HeroRuntime.Snapshot(player),
	}
	if extra then
		for k, v in pairs(extra) do
			payload[k] = v
		end
	end
	stateUpdateRemote:FireClient(player, payload)
end

local function broadcastState(extra: { [string]: any }?)
	for _, player in ipairs(Players:GetPlayers()) do
		pushState(player, extra)
	end
end

local function applyPlayerCharacterStats(player: Player, fullHeal: boolean)
	local st = getOrCreateState(player)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end

	local charDef = Characters[st.CharacterId]
	local heroState = HeroRuntime.Get(player)
	local level = if heroState then heroState.Level else 1

	local oldMax = hum.MaxHealth
	local newMax = if charDef
		then AbilityMath.GetMaxHealth(charDef, level, st.MaxHPBonus)
		else Config.Game.BasePlayerHealth + st.MaxHPBonus
	hum.MaxHealth = newMax
	hum:SetAttribute("MoveBonus", st.WalkSpeedBonus)
	if fullHeal then
		hum.Health = newMax
	elseif newMax > oldMax and hum.Health > 0 then
		hum.Health = math.min(newMax, hum.Health + (newMax - oldMax))
	end

	-- En el Lobby (sin HeroRuntime activo), mostrar el maná base del personaje seleccionado
	if not heroState and charDef then
		local lobbyMana = AbilityMath.GetMaxMana(charDef, 1)
		player:SetAttribute("Mana", lobbyMana)
		player:SetAttribute("MaxMana", lobbyMana)
	end
end

-- Conectar callbacks de HeroRuntime y CombatService
HeroRuntime.SetChangedCallback(function(player: Player)
	pushState(player)
end)

HeroRuntime.SetLevelUpCallback(function(player: Player, newLevel: number, _oldLevel: number)
	applyPlayerCharacterStats(player, false)
	local st = getOrCreateState(player)
	local charDef = Characters[st.CharacterId]
	local innateName = if charDef and charDef.Innate then charDef.Innate.Name else "Innata"
	pushState(player, {
		BannerMessage = string.format("¡NIVEL %d! +1 Punto de Habilidad (%s mejorada)", newLevel, innateName),
	})
end)

CombatService.Init(abilityEffectRemote, function(player: Player): CombatService.RunContext?
	local st = playerStates[player]
	if not st then
		return nil
	end
	return {
		InRun = st.InRun,
		DamageMult = st.DamageMult,
		CooldownMult = st.CooldownMult,
	}
end, function(): { Model }
	return EnemyService.GetActiveEnemies()
end)

local function teleportPlayer(player: Player, pos: Vector3)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		root.CFrame = CFrame.new(pos + Vector3.new(math.random(-4, 4), 2, math.random(-4, 4)))
	end
end

local narutoArcState = {
	StageId = NarutoArcRegistry.FIRST_STAGE_ID,
	StageModels = {} :: { [string]: Model },
	WiredStages = {} :: { [string]: boolean },
	BossDefeated = {} :: { [string]: boolean },
	ChambersCleared = {} :: { [string]: { [number]: boolean } },
}
local buildingArcStages: { [string]: boolean } = {}
local narutoNextPortalPart: Part? = nil
local narutoNextPrompt: ProximityPrompt? = nil
local lastChamberAdvanceTime = 0
local lastStagePortalTime = 0

local handleNextRoundRequest: (player: Player) -> ()
local handleStageExitPortal: (player: Player, sourceStageId: string) -> ()

local function getActiveArcStageDef(): NarutoArcRegistry.ArcStageDef
	local def = NarutoArcRegistry.GetStage(narutoArcState.StageId)
	if def then
		return def
	end
	narutoArcState.StageId = NarutoArcRegistry.FIRST_STAGE_ID
	return NarutoArcRegistry.Stages[NarutoArcRegistry.FIRST_STAGE_ID]
end

local function arePreChambersCleared(stageId: string): boolean
	local cleared = narutoArcState.ChambersCleared[stageId]
	if not cleared then
		return false
	end
	for chamberNum = 1, 4 do
		if not cleared[chamberNum] then
			return false
		end
	end
	return true
end

local function resetNarutoArcProgress()
	narutoArcState.StageId = NarutoArcRegistry.FIRST_STAGE_ID
	narutoArcState.BossDefeated = {}
	narutoArcState.ChambersCleared = {}
	for stageId, stageModel in pairs(narutoArcState.StageModels) do
		if stageModel.Parent then
			stageModel:SetAttribute("ArcBossDefeated", false)
			local stageDef = NarutoArcRegistry.GetStage(stageId)
			if stageDef then
				stageDef.SetExitPortalActive(stageModel, false, true)
			end
		end
	end
end

local function ensureArcStage(stageId: string): (NarutoArcRegistry.ArcStageDef, Model)
	local stageDef = NarutoArcRegistry.GetStage(stageId)
	assert(stageDef ~= nil, "[GameServer] Stage de arco Naruto desconocido: " .. tostring(stageId))

	local existing = narutoArcState.StageModels[stageId]
	if existing and existing.Parent then
		return stageDef, existing
	end
	if buildingArcStages[stageId] then
		while buildingArcStages[stageId] do
			task.wait(0.05)
		end
		local afterWait = narutoArcState.StageModels[stageId]
		if afterWait and afterWait.Parent then
			return stageDef, afterWait
		end
	end

	buildingArcStages[stageId] = true
	broadcastState({ BannerMessage = string.format("Construyendo %s (%d/%d)...", stageDef.DisplayName, stageDef.Order, NarutoArcRegistry.GetStageCount()) })
	local built = stageDef.Build()

	-- Conectar avance físico al cruzar la puerta ninja abierta de cada cámara (1..4)
	for chamberNum, zoneId in ipairs(stageDef.RoundZones) do
		local exitTrigger = stageDef.GetZoneExitTrigger(built, zoneId)
		if exitTrigger then
			exitTrigger.Touched:Connect(function(hit: BasePart)
				if activeUniverse.Id ~= "Naruto" or not runState.Active then
					return
				end
				if narutoArcState.StageId ~= stageId or runState.Round ~= chamberNum then
					return
				end
				if runState.Phase ~= "Shop" and runState.Phase ~= "Event" then
					return
				end
				local char = hit.Parent
				local player = if char then Players:GetPlayerFromCharacter(char) else nil
				if player and isInRun(player) then
					handleNextRoundRequest(player)
				end
			end)
		end
	end

	-- Conectar el portal 3D de salida de Cámara 5 hacia el siguiente mapa del arco
	local portalTrigger = stageDef.GetExitPortalTrigger(built)
	if portalTrigger then
		portalTrigger.Touched:Connect(function(hit: BasePart)
			local char = hit.Parent
			local player = if char then Players:GetPlayerFromCharacter(char) else nil
			if player and isInRun(player) then
				handleStageExitPortal(player, stageId)
			end
		end)
	end

	local portalPrompt = stageDef.GetExitPortalPrompt(built)
	if portalPrompt then
		portalPrompt.Triggered:Connect(function(player: Player)
			handleStageExitPortal(player, stageId)
		end)
	end

	-- Portal auxiliar flotante para cámaras 1..4 (nunca se muestra en cámara 5)
	if not narutoNextPortalPart or not narutoNextPortalPart.Parent then
		local portalPart = Instance.new("Part")
		portalPart.Name = "NarutoNextRoundPortal"
		portalPart.Shape = Enum.PartType.Ball
		portalPart.Anchored = true
		portalPart.CanCollide = false
		portalPart.Size = Vector3.new(8, 12, 3)
		portalPart.Color = Color3.fromRGB(70, 255, 175)
		portalPart.Material = Enum.Material.Neon
		portalPart.Transparency = 1
		portalPart.Parent = workspace

		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Cruzar Puerta"
		prompt.ObjectText = "Siguiente Cámara"
		prompt.HoldDuration = 0.15
		prompt.MaxActivationDistance = 16
		prompt.Enabled = false
		prompt.Parent = portalPart
		prompt.Triggered:Connect(function(player: Player)
			handleNextRoundRequest(player)
		end)

		narutoNextPortalPart = portalPart
		narutoNextPrompt = prompt
	end

	narutoArcState.StageModels[stageId] = built
	narutoArcState.WiredStages[stageId] = true
	buildingArcStages[stageId] = false
	return stageDef, built
end

local function ensureActiveArcStage(): (NarutoArcRegistry.ArcStageDef, Model)
	return ensureArcStage(narutoArcState.StageId)
end

-- Cuando un jefe/minijefe futuro muere y notifica a NarutoArcRegistry, desbloquea el portal de ese escenario.
NarutoArcRegistry.OnBossDefeated(function(stageId: string)
	narutoArcState.BossDefeated[stageId] = true
	local stageDef = NarutoArcRegistry.GetStage(stageId)
	local stageModel = narutoArcState.StageModels[stageId]
	if stageModel and stageModel.Parent then
		stageModel:SetAttribute("ArcBossDefeated", true)
		if stageDef and arePreChambersCleared(stageId) then
			stageDef.SetExitPortalActive(stageModel, true, false)
		end
	end
	if activeUniverse.Id == "Naruto" and runState.Active and narutoArcState.StageId == stageId then
		local nextDef = if stageDef and stageDef.NextStageId then NarutoArcRegistry.GetStage(stageDef.NextStageId) else nil
		local msg = if nextDef
			then string.format("¡%s derrotado! Portal activo hacia %s.", if stageDef then stageDef.BossLabel else "Jefe", nextDef.DisplayName)
			else "¡Madara derrotado! Cruza el portal final para completar el Arco Ninja."
		broadcastState({ BannerMessage = msg })
	end
end)

local function setNextPortalEnabled(enabled: boolean)
	local demoCore = mapRefs.NextRoundPortal:FindFirstChild("PortalCore") :: BasePart?
	if activeUniverse.Id == "Naruto" then
		if demoCore then
			demoCore.Transparency = 1
		end
		mapRefs.NextRoundPrompt.Enabled = false

		-- Cámara 5 usa exclusivamente el portal 3D Hunyuan de cada escenario.
		local allowChamberPortal = enabled and runState.Round < activeUniverse.FinalBossRound
		if narutoNextPortalPart and narutoNextPrompt then
			local exitPos = if runState.ActiveZone then runState.ActiveZone.ExitPos else nil
			if allowChamberPortal and exitPos then
				narutoNextPortalPart.Position = exitPos
				narutoNextPortalPart.Transparency = 0.15
				narutoNextPrompt.Enabled = true
			else
				narutoNextPortalPart.Transparency = 1
				narutoNextPrompt.Enabled = false
			end
		end
		return
	end

	if narutoNextPortalPart and narutoNextPrompt then
		narutoNextPortalPart.Transparency = 1
		narutoNextPrompt.Enabled = false
	end
	if demoCore then
		demoCore.Transparency = enabled and 0.15 or 1
	end
	mapRefs.NextRoundPrompt.Enabled = enabled
end

local function getActiveZoneEntryPos(roundNum: number): Vector3
	if activeUniverse.Id == "Naruto" then
		local stageDef = getActiveArcStageDef()
		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		return stageDef.GetZoneEntryPosition(zoneId)
	end
	return Config.Game.ArenaCenter + Vector3.new(0, 0, 26)
end

local function activateZoneForRound(roundNum: number, teleportAllInRun: boolean)
	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		if roundNum > 1 then
			local prevZoneId = stageDef.GetZoneIdForRound(roundNum - 1)
			stageDef.SetZoneGatesLocked(stageModel, prevZoneId, false, false)
		end

		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		local isBossRoom = roundNum >= activeUniverse.FinalBossRound
		local zoneInfo = stageDef.GetZoneBounds(zoneId, false)
		CombatUtil.SetArenaBounds({
			Shape = zoneInfo.Shape,
			Center = zoneInfo.Center,
			Radius = zoneInfo.Radius,
			HalfSizeX = zoneInfo.HalfSizeX,
			HalfSizeZ = zoneInfo.HalfSizeZ,
		})
		stageDef.SetZoneGatesLocked(stageModel, zoneId, roundNum > 1, not isBossRoom)
		stageDef.ApplyZoneLighting(zoneId)
		-- Garantizar estado del portal 3D en sala 5: sellado si el jefe/minijefe aún no fue derrotado.
		local portalUnlocked = isBossRoom
			and narutoArcState.BossDefeated[stageDef.Id] == true
			and arePreChambersCleared(stageDef.Id)
		stageDef.SetExitPortalActive(stageModel, portalUnlocked, true)

		local stagePrefix = string.format("[%d/%d] %s — ", stageDef.Order, NarutoArcRegistry.GetStageCount(), stageDef.DisplayName)
		runState.ZoneId = zoneId
		runState.ZoneName = stagePrefix .. zoneInfo.Name
		runState.ActiveZone = {
			Id = zoneInfo.Id,
			Name = runState.ZoneName,
			Shape = zoneInfo.Shape,
			Center = zoneInfo.Center,
			Radius = zoneInfo.Radius,
			HalfSizeX = zoneInfo.HalfSizeX,
			HalfSizeZ = zoneInfo.HalfSizeZ,
			ExitPos = zoneInfo.ExitPos,
		}

		if teleportAllInRun then
			local entryPos = getActiveZoneEntryPos(roundNum)
			for _, p in ipairs(Players:GetPlayers()) do
				local pst = playerStates[p]
				if pst and pst.InRun then
					teleportPlayer(p, entryPos)
				end
			end
		end
		return
	end

	CombatUtil.ResetArenaBounds()
	runState.ZoneId = "DemoArena"
	runState.ZoneName = activeUniverse.DisplayName
	runState.ActiveZone = {
		Id = "DemoArena",
		Name = activeUniverse.DisplayName,
		Shape = "Circle",
		Center = Config.Game.ArenaCenter,
		Radius = Config.Game.ArenaRadius,
	}
end

local function getRandomArenaSpawnPos(): Vector3
	local angle = math.random() * math.pi * 2
	local dist = math.random(22, Config.Game.ArenaRadius - 10)
	return Config.Game.ArenaCenter + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
end

local function getEnemySpawnPosForRound(roundNum: number): Vector3
	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		local spawns = stageDef.GetZoneEnemySpawns(stageModel, zoneId)
		local chosen = spawns[math.random(1, #spawns)]
		local jitter = Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))
		return CombatUtil.ClampToArena(chosen + jitter, 5)
	end
	return getRandomArenaSpawnPos()
end

local function chooseMidRankDemon(roundNum: number, isElite: boolean?): (MidRankDemonConfig.Variant, MidRankDemonConfig.Phase, number)
	local scenario = MidRankDemonConfig.GetScenario(roundNum, isElite)
	local scenarioConfig = MidRankDemonConfig.Scenarios[scenario]
	local variant: MidRankDemonConfig.Variant = if math.random() <= scenarioConfig.MeleeChance then "Melee" else "Archer"
	local phase: MidRankDemonConfig.Phase
	if scenario == "Early" then
		phase = 1
	elseif scenario == "Elite" then
		phase = 3
	else
		phase = if math.random() < 0.3 then 2 else 1
	end
	local cycleMultiplier = scenarioConfig.DamageCycleMultiplier * (1 + math.max(0, roundNum - 2) * 0.08)
	return variant, phase, cycleMultiplier
end

local function resetPlayerRunState(player: Player)
	local st = getOrCreateState(player)
	st.InRun = false
	player:SetAttribute("InDungeon", false)
	st.RunGold = 0
	st.DamageMult = 1.0
	st.CooldownMult = 1.0
	st.MaxHPBonus = 0
	st.WalkSpeedBonus = 0
	st.EquippedItems = {}
	CombatService.CleanupPlayer(player)
end

local startRound: (roundNum: number) -> ()

local function endRunDefeat(player: Player, leaving: boolean?)
	local st = getOrCreateState(player)
	local lostGold = st.RunGold
	local reachedRound = runState.Round

	resetPlayerRunState(player)

	-- Verificar si queda algún jugador vivo en la run
	local anyAliveInRun = false
	for _, p in ipairs(Players:GetPlayers()) do
		local pst = playerStates[p]
		if pst and pst.InRun then
			anyAliveInRun = true
			break
		end
	end

	if not anyAliveInRun then
		EnemyService.ClearAll()
		CombatUtil.ResetArenaBounds()
		MapBuilder.SetupLighting()
		resetNarutoArcProgress()
		runState.Active = false
		runState.Phase = "Lobby"
		runState.Round = 0
		runState.ZoneId = ""
		runState.ZoneName = ""
		runState.ActiveZone = nil
		runState.IsFinalBoss = false
		setNextPortalEnabled(false)
	end

	if leaving then return end
	pushState(player, {
		DefeatNotice = {
			Victory = false,
			ReachedRound = reachedRound,
			LostGold = lostGold,
			FragmentsKept = st.Fragments,
		},
	})
end

local function completeRunVictory()
	local finalRound = runState.Round
	EnemyService.ClearAll()
	CombatUtil.ResetArenaBounds()
	MapBuilder.SetupLighting()
	resetNarutoArcProgress()
	runState.Active = false
	runState.Phase = "Lobby"
	runState.Round = 0
	runState.ZoneId = ""
	runState.ZoneName = ""
	runState.ActiveZone = nil
	runState.BossHealth = 0
	runState.IsFinalBoss = false
	setNextPortalEnabled(false)

	for _, player in ipairs(Players:GetPlayers()) do
		local st = getOrCreateState(player)
		if st.InRun then
			st.Fragments += Config.Rounds.BossEnemy.FragmentReward * 2
			if finalRound > st.BestRound then
				st.BestRound = finalRound
			end
			resetPlayerRunState(player)
			applyPlayerCharacterStats(player, true)
			teleportPlayer(player, Config.Game.LobbyPosition + Vector3.new(0, 0, 10))
			pushState(player, {
				DefeatNotice = {
					Victory = true,
					ReachedRound = finalRound,
					LostGold = 0,
					FragmentsKept = st.Fragments,
				},
			})
		end
	end
end

-- Abre la fase de recompensa al despejar una cámara y aplica XP + nivel mínimo garantizado.
-- La puerta ninja permanece sellada hasta que se elija un poder (si hay al menos uno disponible).
local function hasAffordableAugmentInRun(): boolean
	for _, player in ipairs(Players:GetPlayers()) do
		local st = playerStates[player]
		if st and st.InRun then
			local heroState = HeroRuntime.Get(player)
			if heroState then
				for _, aug in ipairs(Augments.GetForCharacter(heroState.CharacterId)) do
					if not HeroRuntime.HasAugment(heroState, aug.Id) then
						return true
					end
				end
			end
		end
	end
	return false
end

local function finishAntechamber(roundNum: number)
	runState.BossHealth = 0
	runState.Phase = "Shop"
	runState.IsFinalBoss = false

	local roomScale = 1 + (roundNum - 1) * Config.Hero.XpRoomScale
	local clearXp = math.floor(Config.Hero.XpPerRoomClear * roomScale)
	local minLevel = if activeUniverse.Id == "Naruto"
		then math.clamp(math.floor(1 + roundNum * 1.1), 1, Config.Hero.MaxLevel)
		else (Config.Hero.MinLevelAfterRoom[roundNum] or roundNum)

	for _, player in ipairs(Players:GetPlayers()) do
		local st = getOrCreateState(player)
		if st.InRun then
			if roundNum > st.BestRound then
				st.BestRound = roundNum
			end
			HeroRuntime.AddXp(player, clearXp)
			HeroRuntime.EnsureMinLevel(player, minLevel)
		end
	end

	local mustPickPower = hasAffordableAugmentInRun()
	runState.PowerPicked = not mustPickPower

	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		local cleared = narutoArcState.ChambersCleared[stageDef.Id]
		if not cleared then
			cleared = {}
			narutoArcState.ChambersCleared[stageDef.Id] = cleared
		end
		cleared[roundNum] = true

		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		-- Mantener la puerta sellada hasta que el jugador elija un poder (si tiene alguno disponible)
		stageDef.SetZoneGatesLocked(stageModel, zoneId, roundNum > 1, mustPickPower)
		local updatedBounds = stageDef.GetZoneBounds(zoneId, not mustPickPower)
		runState.ActiveZone = {
			Id = updatedBounds.Id,
			Name = runState.ZoneName,
			Shape = updatedBounds.Shape,
			Center = updatedBounds.Center,
			Radius = updatedBounds.Radius,
			HalfSizeX = updatedBounds.HalfSizeX,
			HalfSizeZ = updatedBounds.HalfSizeZ,
			ExitPos = updatedBounds.ExitPos,
		}
	end

	setNextPortalEnabled(not mustPickPower)

	local clearedHeader = if activeUniverse.Id == "Naruto"
		then string.format("¡CÁMARA %d DESPEJADA!", roundNum)
		else string.format("¡ANTESALA %d SUPERADA!", roundNum)
	local nextLabel = if mustPickPower
		then "Debes elegir una mejora de poder para abrir la puerta."
		elseif roundNum + 1 >= activeUniverse.FinalBossRound
		then (if activeUniverse.Id == "Naruto"
			then string.format("¡Puerta abierta hacia %s!", getActiveArcStageDef().BossArenaLabel)
			else "¡Puerta abierta hacia la Sala del Jefe Final!")
		else "Sin poderes disponibles por ahora. Puerta abierta para continuar."
	broadcastState({ BannerMessage = clearedHeader .. " " .. nextLabel })
end

local function spawnBossForRound(roundNum: number, isFinal: boolean)
	runState.Phase = "Boss"
	runState.IsFinalBoss = isFinal

	-- Para el Jefe Final usamos un escalado mayor de ronda efectiva para que esté a la altura de un héroe Nivel 15
	local effectiveScaleRound = if isFinal then roundNum + 3 else roundNum
	local bossPos = if activeUniverse.Id == "Naruto"
		then (function()
			local stageDef, stageModel = ensureActiveArcStage()
			return stageDef.GetBossSpawn(stageModel, stageDef.GetZoneIdForRound(roundNum))
		end)()
		else Config.Game.ArenaCenter + Vector3.new(0, 0, -28)
	local useVorakBoss = isFinal and activeUniverse.Id == "JJK"
	local useVaelBoss = isFinal and activeUniverse.Id == "Naruto"

	local bossModel: Model
	if useVorakBoss then
		bossModel = EnemyService.SpawnVorakBoss(
			bossPos,
			function(player: Player, rewards: { Gold: number, Fragments: number, Xp: number })
				local st = getOrCreateState(player)
				if st.InRun then
					st.RunGold += rewards.Gold
					st.Fragments += rewards.Fragments
				end
			end,
			function(_, _)
				if not runState.Active or runState.Round ~= roundNum then
					return
				end
				completeRunVictory()
			end
		)
	elseif useVaelBoss then
		bossModel = EnemyService.SpawnVaelBoss(
			bossPos,
			function(player: Player, rewards: { Gold: number, Fragments: number, Xp: number })
				local st = getOrCreateState(player)
				if st.InRun then
					st.RunGold += rewards.Gold
					st.Fragments += rewards.Fragments
				end
			end,
			function(_, _)
				if not runState.Active or runState.Round ~= roundNum then
					return
				end
				completeRunVictory()
			end
		)
	else
		local demonVariant, demonPhase, demonDamageCycle = chooseMidRankDemon(roundNum, true)
		bossModel = EnemyService.SpawnMidRankDemon(demonVariant, demonPhase, bossPos, demonDamageCycle, function(enemyModel, _)
			if not runState.Active or runState.Round ~= roundNum then
				return
			end

			local roomScale = 1 + (roundNum - 1) * Config.Hero.XpRoomScale
			local bossXp = math.floor(Config.Hero.XpPerBossKill * roomScale)

			for _, player in ipairs(Players:GetPlayers()) do
				local st = getOrCreateState(player)
				if st.InRun then
					local reward = (enemyModel:GetAttribute("GoldReward") :: number?) or Config.Rounds.BossEnemy.GoldReward
					st.RunGold += math.floor(reward * (1 + (roundNum - 1) * 0.35))
					st.Fragments += Config.Rounds.BossEnemy.FragmentReward
					if not isFinal then
						HeroRuntime.AddXp(player, bossXp)
					end
				end
			end

			if isFinal then
				completeRunVictory()
			else
				finishAntechamber(roundNum)
			end
		end, isInRun)
	end

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		local titlePrefix = if isFinal then "JEFE FINAL: " else "MINIJEFE: "
		local displayBossName = if useVorakBoss
			then VorakConfig.Identity.DisplayName
			elseif useVaelBoss then "Pain (Cráter de Konoha)"
			else string.format("Demonio %s — Fase %d", if bossModel:GetAttribute("DemonVariant") == "Archer" then "Arquero" else "Cuerpo a Cuerpo", (bossModel:GetAttribute("DemonPhase") :: number?) or 3)
		runState.BossName = titlePrefix .. displayBossName
		runState.BossMaxHealth = hum.MaxHealth
		runState.BossHealth = hum.Health
		hum.HealthChanged:Connect(function(hp)
			runState.BossHealth = math.max(0, math.floor(hp))
			broadcastState()
		end)
	end

	local msg = if useVorakBoss
		then "¡SALA FINAL — VORAK, EL SOBERANO DE CENIZA HA DESPERTADO!"
		elseif useVaelBoss then "¡PAIN HA DESCENDIDO SOBRE EL CRÁTER!"
		elseif isFinal then "¡SALA FINAL — DERROTA AL JEFE FINAL CON TU KIT AL MÁXIMO!"
		else string.format("¡MINIJEFE DE LA ANTESALA %d!", roundNum)
	broadcastState({ BannerMessage = msg })
end

startRound = function(roundNum: number)
	EnemyService.ClearAll()
	runState.Active = true
	runState.Round = roundNum
	runState.TotalRounds = getTotalRounds()
	runState.EnemiesKilled = 0
	runState.EnemiesSpawned = 0
	runState.BossHealth = 0
	runState.BossMaxHealth = 0
	runState.BossName = ""
	runState.PowerPicked = false

	setNextPortalEnabled(false)
	activateZoneForRound(roundNum, activeUniverse.Id == "Naruto" and roundNum > 1)

	-- Cierre temporal de Black Clover después de Megicula.
	if Config.DungeonPrototype.Enabled and activeUniverse.Id == "BlackClover" and roundNum == 4 then
		runState.Phase = "Boss"
		runState.IsFinalBoss = true
		runState.EnemiesToKill = 1
		runState.BossName = "Jefe del Reloj"
		local floorPosition = Config.Game.ArenaCenter - Vector3.new(0, 6, 12)
		local model = EnemyService.SpawnBossReloj(floorPosition, function()
			if not runState.Active or runState.Round ~= 4 or runState.Phase ~= "Boss" then return end
			for _, member in Players:GetPlayers() do
				if isInRun(member) then
					local state = getOrCreateState(member)
					state.RunGold += Config.Rounds.BossEnemy.GoldReward
					state.Fragments += Config.Rounds.BossEnemy.FragmentReward
				end
			end
			completeRunVictory()
		end, isInRun, function(position)
			for _, member in Players:GetPlayers() do
				if isInRun(member) then
					abilityEffectRemote:FireClient(member, "BossRelojDeath", { Position = position })
				end
			end
		end)
		local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		runState.BossMaxHealth = hum.MaxHealth
		runState.BossHealth = hum.Health
		hum.HealthChanged:Connect(function(hp)
			if not runState.Active or runState.Round ~= 4 then return end
			runState.BossHealth = math.max(0, math.ceil(hp))
			broadcastState()
		end)
		broadcastState({ BannerMessage = "Ronda 4 · Jefe del Reloj" })
		return
	end

	-- Cámaras de eventos de Naruto (si existiera alguna en un mapa futuro): vacías y con puerta abierta
	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		if stageDef.IsEventChamber(zoneId) then
			local cleared = narutoArcState.ChambersCleared[stageDef.Id]
			if not cleared then
				cleared = {}
				narutoArcState.ChambersCleared[stageDef.Id] = cleared
			end
			cleared[roundNum] = true
			stageDef.SetZoneGatesLocked(stageModel, zoneId, roundNum > 1, false)
			runState.Phase = "Event"
			runState.IsFinalBoss = false
			runState.EnemiesToKill = 0
			local updatedBounds = stageDef.GetZoneBounds(zoneId, true)
			runState.ActiveZone = {
				Id = updatedBounds.Id,
				Name = runState.ZoneName,
				Shape = updatedBounds.Shape,
				Center = updatedBounds.Center,
				Radius = updatedBounds.Radius,
				HalfSizeX = updatedBounds.HalfSizeX,
				HalfSizeZ = updatedBounds.HalfSizeZ,
				ExitPos = updatedBounds.ExitPos,
			}
			setNextPortalEnabled(true)
			broadcastState({
				BannerMessage = string.format("%s — Evento vacío por ahora. Cruza la puerta abierta.", runState.ZoneName),
			})
			return
		end
	end

	if activeUniverse.Id ~= "Naruto" and Config.DungeonPrototype.Enabled and roundNum >= Config.DungeonPrototype.MinibossRound then
		if activeUniverse.Id == "BlackClover" and roundNum == 3 then
			local settings = require(script.Parent.Enemies.Megicula.Settings)
			runState.Phase = "Boss"
			runState.IsFinalBoss = false
			runState.EnemiesToKill = 1
			runState.BossName = "Megicula · Reina de las Maldiciones"
			local center = Config.Game.ArenaCenter
			local model = EnemyService.SpawnMegicula(center + Vector3.new(0, 8, -12), center)
			local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			runState.BossMaxHealth = hum.MaxHealth
			runState.BossHealth = hum.Health
			local changed = hum.HealthChanged:Connect(function(hp)
				runState.BossHealth = math.max(0, math.ceil(hp))
				broadcastState()
			end)
			hum.Died:Once(function()
				changed:Disconnect()
				if not runState.Active or runState.Phase ~= "Boss" or runState.Round ~= 3 then return end
				runState.EnemiesKilled = 1
				runState.BossHealth = 0
				for _, member in Players:GetPlayers() do
					if isInRun(member) then
						local state = getOrCreateState(member)
						state.Fragments += settings.Fragments
						state.RunGold += settings.Gold
						state.BestRound = math.max(state.BestRound, 3)
						HeroRuntime.AddXp(member, settings.Xp)
					end
				end
				finishAntechamber(3)
			end)
			broadcastState({ BannerMessage = "Ronda 3 · Megicula" })
			return
		end
		runState.Phase = "AwaitingMiniBoss"
		runState.IsFinalBoss = false
		runState.EnemiesToKill = 0
		broadcastState({ BannerMessage = "Sala del minijefe preparada. Encuentro pendiente de diseño." })
		return
	end

	-- Sala 5 del Arco Ninja: arena de Jefe / Minijefe VACÍA por ahora.
	-- El portal 3D hacia el siguiente mapa permanece sellado hasta derrotar al jefe/minijefe.
	if activeUniverse.Id == "Naruto" and roundNum >= activeUniverse.FinalBossRound then
		local stageDef, stageModel = ensureActiveArcStage()
		local bossDefeated = narutoArcState.BossDefeated[stageDef.Id] == true and arePreChambersCleared(stageDef.Id)
		stageDef.SetExitPortalActive(stageModel, bossDefeated, true)
		runState.Phase = "AwaitingMiniBoss"
		runState.IsFinalBoss = stageDef.BossKind == "Boss"
		runState.EnemiesToKill = 0
		runState.BossName = stageDef.BossLabel
		runState.BossHealth = 0
		runState.BossMaxHealth = 0
		setNextPortalEnabled(false)
		local nextDef = if stageDef.NextStageId then NarutoArcRegistry.GetStage(stageDef.NextStageId) else nil
		local bannerMsg = if bossDefeated and nextDef
			then string.format("%s — ¡Portal activo hacia %s!", stageDef.BossArenaLabel, nextDef.DisplayName)
			elseif bossDefeated
			then string.format("%s — ¡Portal final activo!", stageDef.BossArenaLabel)
			elseif nextDef
			then string.format("%s — Sala vacía. Portal hacia %s sellado hasta derrotar a %s.", stageDef.BossArenaLabel, nextDef.DisplayName, stageDef.BossLabel)
			else string.format("%s — Sala vacía. Portal final sellado hasta derrotar a %s.", stageDef.BossArenaLabel, stageDef.BossLabel)
		broadcastState({ BannerMessage = bannerMsg })
		return
	end

	-- Sala 5 (otros universos): Jefe Final directo; garantiza Nivel 15 para tener todas las habilidades al máximo
	if roundNum >= activeUniverse.FinalBossRound then
		for _, player in ipairs(Players:GetPlayers()) do
			local st = getOrCreateState(player)
			if st.InRun then
				HeroRuntime.EnsureMinLevel(player, Config.Hero.MaxLevel)
			end
		end
		runState.EnemiesToKill = 0
		spawnBossForRound(roundNum, true)
		return
	end

	runState.Phase = "Combat"
	runState.IsFinalBoss = false
	local prototypeWave = if activeUniverse.Id ~= "Naruto" and Config.DungeonPrototype.Enabled
		then Config.DungeonPrototype.Waves[roundNum]
		else nil
	runState.EnemiesToKill = if prototypeWave
		then #prototypeWave
		elseif activeUniverse.Id == "Naruto"
		then math.clamp(3 + math.ceil(roundNum * 0.5) + math.floor((getActiveArcStageDef().Order - 1) * 0.25), 4, 8)
		else Config.Rounds.EnemiesPerRoundBase + (roundNum - 1) * Config.Rounds.EnemiesPerRoundIncrement

	broadcastState({
		BannerMessage = if activeUniverse.Id == "Naruto"
			then string.format(
				"CÁMARA %d — %s (Puerta sellada hasta eliminar enemigos)",
				roundNum,
				if runState.ZoneName ~= "" then runState.ZoneName else "¡Derrota a los enemigos!"
			)
			else string.format(
				"ANTESALA %d / %d — %s",
				roundNum,
				activeUniverse.FinalBossRound - 1,
				if runState.ZoneName ~= "" then runState.ZoneName else "¡Derrota a los enemigos!"
			),
	})

	-- Generador progresivo de enemigos comunes
	task.spawn(function()
		local thisRound = roundNum
		local roomScale = 1 + (thisRound - 1) * Config.Hero.XpRoomScale
		local killXp = math.floor(Config.Hero.XpPerCommonKill * roomScale)

		while runState.Active and runState.Round == thisRound and runState.Phase == "Combat" do
			if
				runState.EnemiesSpawned < runState.EnemiesToKill
				and #EnemyService.GetActiveEnemies() < Config.Rounds.MaxSimultaneousEnemies
			then
				runState.EnemiesSpawned += 1
				local demonVariant, demonPhase, demonDamageCycle = chooseMidRankDemon(thisRound, false)
				if prototypeWave then
					demonVariant = prototypeWave[runState.EnemiesSpawned] :: MidRankDemonConfig.Variant
					demonPhase = 1
					demonDamageCycle = 1
				end
				EnemyService.SpawnMidRankDemon(demonVariant, demonPhase, getEnemySpawnPosForRound(thisRound), demonDamageCycle, function(enemyModel, _)
					if not runState.Active or runState.Round ~= thisRound then
						return
					end
					runState.EnemiesKilled += 1
					local gold = (enemyModel:GetAttribute("GoldReward") :: number?) or Config.Rounds.CommonEnemy.GoldReward
					for _, p in ipairs(Players:GetPlayers()) do
						local pst = getOrCreateState(p)
						if pst.InRun then
							pst.RunGold += gold
							HeroRuntime.AddXp(p, killXp)
						end
					end

					if runState.EnemiesKilled >= runState.EnemiesToKill and runState.Phase == "Combat" then
						if activeUniverse.Id ~= "Naruto" and not Config.DungeonPrototype.Enabled and isMiniBossRound(thisRound) then
							spawnBossForRound(thisRound, false)
						else
							finishAntechamber(thisRound)
						end
					else
						broadcastState()
					end
				end, isInRun)
			end
			task.wait(Config.Rounds.SpawnInterval)
		end
	end)
end

-- Seleccionar personaje en el Lobby antes de entrar a la Grieta
selectCharacterRemote.OnServerEvent:Connect(function(player: Player, rawCharId: unknown)
	if typeof(rawCharId) ~= "string" then
		return
	end
	local charId = rawCharId :: string
	local charDef = Characters[charId]
	if not charDef or not charDef.KitModule then
		return
	end
	local st = getOrCreateState(player)
	if st.InRun then
		return
	end
	st.CharacterId = charId
	syncPlayerSkinAttribute(player, st)
	AppearanceService.ApplyCharacterSkin(player, charDef, getActiveSkin(st))
	applyPlayerCharacterStats(player, true)
	pushState(player, { BannerMessage = "Héroe seleccionado: " .. charDef.Name })
end)

-- Seleccionar skin del personaje actual en el Lobby antes de entrar a la Grieta
selectSkinRemote.OnServerEvent:Connect(function(player: Player, rawSkinId: unknown)
	if typeof(rawSkinId) ~= "string" then
		return
	end
	local st = getOrCreateState(player)
	if st.InRun then
		return
	end
	local charDef = Characters[st.CharacterId]
	if not charDef then
		return
	end

	local skinId = rawSkinId :: string
	local bannerLabel = "Aspecto Base"
	if skinId == "" then
		st.EquippedSkins[st.CharacterId] = nil
	else
		local skinDef = Skins.GetById(skinId)
		if not skinDef or skinDef.CharacterId ~= st.CharacterId then
			return
		end
		st.EquippedSkins[st.CharacterId] = skinDef.Id
		bannerLabel = skinDef.Name
	end

	syncPlayerSkinAttribute(player, st)
	AppearanceService.ApplyCharacterSkin(player, charDef, getActiveSkin(st))
	applyPlayerCharacterStats(player, true)
	pushState(player, { BannerMessage = "Skin equipada: " .. bannerLabel })
end)

-- Seleccionar universo/mapa en el Lobby antes de abrir la Grieta
selectUniverseRemote.OnServerEvent:Connect(function(player: Player, rawUniverseId: unknown)
	if typeof(rawUniverseId) ~= "string" then
		return
	end
	local uid = rawUniverseId :: string
	if not PLAYABLE_UNIVERSES[uid] then
		return
	end
	if runState.Active then
		pushState(player, { BannerMessage = "No puedes cambiar de universo durante una run activa." })
		return
	end
	local st = getOrCreateState(player)
	if st.InRun then
		return
	end
	selectedUniverseId = uid :: Types.UniverseId
	activeUniverse = Universes[selectedUniverseId]
	runState.UniverseId = selectedUniverseId
	runState.TotalRounds = getTotalRounds()
	mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName
	broadcastState({ BannerMessage = "Universo seleccionado: " .. activeUniverse.DisplayName })
end)

-- Entrar a la Grieta desde el Lobby
mapRefs.RiftPrompt.Triggered:Connect(function(player: Player)
	local st = getOrCreateState(player)
	if st.InRun or runState.Phase == "PreviewCleared" then return end
	player:SetAttribute("InDungeon", true)
	st.InRun = true
	if not Characters[st.CharacterId] or not Characters[st.CharacterId].KitModule then
		st.CharacterId = Config.Hero.DefaultCharacterId
	end
	st.RunGold = 0
	st.DamageMult = 1.0
	st.CooldownMult = 1.0
	st.MaxHPBonus = 0
	st.WalkSpeedBonus = 0
	st.EquippedItems = {}

	HeroRuntime.Start(player, st.CharacterId)
	-- Si se une a una run en curso, nivelarlo al piso mínimo correspondiente
	if runState.Active and runState.Round > 1 then
		local prevMin = Config.Hero.MinLevelAfterRoom[runState.Round - 1]
		if prevMin then
			HeroRuntime.EnsureMinLevel(player, prevMin)
		end
	end

	applyPlayerCharacterStats(player, true)

	if activeUniverse.Id == "Naruto" then
		resetNarutoArcProgress()
		local firstDef, firstStage = ensureActiveArcStage()
		firstDef.ApplyLighting()
		firstDef.SetExitPortalActive(firstStage, false, true)
	end

	local targetRound = if runState.Active then runState.Round else 1
	teleportPlayer(player, getActiveZoneEntryPos(targetRound))

	if not runState.Active then
		startRound(1)
	else
		pushState(player)
	end
end)

-- Cruzar el portal 3D de la Cámara 5 hacia el siguiente escenario del arco Naruto.
-- Solo permite avanzar si las 4 cámaras previas están despejadas Y el jefe/minijefe fue derrotado.
handleStageExitPortal = function(player: Player, sourceStageId: string)
	if activeUniverse.Id ~= "Naruto" or not runState.Active then
		return
	end
	local st = getOrCreateState(player)
	if not st.InRun then
		return
	end
	if narutoArcState.StageId ~= sourceStageId or runState.Round < activeUniverse.FinalBossRound then
		return
	end
	if os.clock() - lastStagePortalTime < 0.75 then
		return
	end
	local stageDef = NarutoArcRegistry.GetStage(sourceStageId)
	if not stageDef then
		return
	end
	if not arePreChambersCleared(sourceStageId) then
		pushState(player, { BannerMessage = "Debes despejar las 4 cámaras previas antes de cruzar este portal." })
		return
	end
	if not narutoArcState.BossDefeated[sourceStageId] then
		pushState(player, { BannerMessage = string.format("Portal sellado — Debes derrotar a %s para avanzar.", stageDef.BossLabel) })
		return
	end

	lastStagePortalTime = os.clock()
	local nextStageId = stageDef.NextStageId
	if not nextStageId then
		completeRunVictory()
		return
	end

	local nextDef, nextStageModel = ensureArcStage(nextStageId)
	narutoArcState.StageId = nextStageId
	nextDef.ApplyLighting()
	nextDef.SetExitPortalActive(nextStageModel, false, true)
	broadcastState({ BannerMessage = string.format("Avanzando a [%d/%d] %s...", nextDef.Order, NarutoArcRegistry.GetStageCount(), nextDef.DisplayName) })

	local nextEntry = nextDef.GetZoneEntryPosition(nextDef.GetZoneIdForRound(1))
	for _, p in ipairs(Players:GetPlayers()) do
		local pst = playerStates[p]
		if pst and pst.InRun then
			teleportPlayer(p, nextEntry)
		end
	end
	startRound(1)
end

-- Pasar a la siguiente cámara/sala (exige haber elegido un poder en cámaras de combate)
handleNextRoundRequest = function(player: Player)
	local st = getOrCreateState(player)
	if not st.InRun or (runState.Phase ~= "Shop" and runState.Phase ~= "Event") then
		return
	end
	if runState.Phase == "Shop" and not runState.PowerPicked then
		pushState(player, { BannerMessage = "Debes elegir una mejora de poder antes de pasar a la siguiente cámara." })
		return
	end
	if os.clock() - lastChamberAdvanceTime < 0.75 then
		return
	end
	if runState.Round >= activeUniverse.TotalRounds then
		return
	end
	lastChamberAdvanceTime = os.clock()
	startRound(runState.Round + 1)
end

mapRefs.NextRoundPrompt.Triggered:Connect(handleNextRoundRequest)
nextRoundRemote.OnServerEvent:Connect(handleNextRoundRequest)

leavePreviewRemote.OnServerEvent:Connect(function(player: Player)
	local st = getOrCreateState(player)
	if not Config.DungeonPrototype.Enabled or (runState.Phase ~= "AwaitingMiniBoss" and runState.Phase ~= "PreviewCleared") or not st.InRun then
		return
	end
	resetPlayerRunState(player)
	applyPlayerCharacterStats(player, true)
	teleportPlayer(player, Config.Game.LobbyPosition + Vector3.new(0, 0, -18))
	for _, other in ipairs(Players:GetPlayers()) do
		if isInRun(other) then
			pushState(player)
			return
		end
	end
	EnemyService.ClearAll()
	CombatUtil.ResetArenaBounds()
	MapBuilder.SetupLighting()
	resetNarutoArcProgress()
	runState.Active = false
	runState.Phase = "Lobby"
	runState.Round = 0
	runState.ZoneId = ""
	runState.ZoneName = ""
	runState.ActiveZone = nil
	setNextPortalEnabled(false)
	broadcastState()
end)

-- Elegir poderes (Aumentos del héroe) al abrir la puerta.
-- Los ítems solo se podrán comprar con el evento del Mercader (aún no implementado).
buyShopItemRemote.OnServerEvent:Connect(function(player: Player, rawItemId: unknown)
	if typeof(rawItemId) ~= "string" then
		return
	end
	local itemId = rawItemId :: string
	local st = getOrCreateState(player)
	if not st.InRun or runState.Phase ~= "Shop" then
		return
	end
	local heroState = HeroRuntime.Get(player)

	-- Solo se permiten Aumentos (1 mejora gratis por cámara vencida)
	local augmentDef = Augments.ById[itemId]
	if not augmentDef then
		pushState(player, { BannerMessage = "Los ítems solo se compran con el Mercader (evento pendiente)." })
		return
	end
	if runState.PowerPicked then
		pushState(player, { BannerMessage = "Ya elegiste tu mejora de poder de esta cámara." })
		return
	end
	if not heroState or augmentDef.CharacterId ~= heroState.CharacterId then
		return
	end
	if HeroRuntime.HasAugment(heroState, itemId) then
		return
	end
	HeroRuntime.GrantAugment(player, itemId)

	local wasLocked = not runState.PowerPicked
	runState.PowerPicked = true
	if wasLocked then
		if activeUniverse.Id == "Naruto" then
			local stageDef, stageModel = ensureActiveArcStage()
			local zoneId = stageDef.GetZoneIdForRound(runState.Round)
			stageDef.SetZoneGatesLocked(stageModel, zoneId, runState.Round > 1, false)
			local updatedBounds = stageDef.GetZoneBounds(zoneId, true)
			runState.ActiveZone = {
				Id = updatedBounds.Id,
				Name = runState.ZoneName,
				Shape = updatedBounds.Shape,
				Center = updatedBounds.Center,
				Radius = updatedBounds.Radius,
				HalfSizeX = updatedBounds.HalfSizeX,
				HalfSizeZ = updatedBounds.HalfSizeZ,
				ExitPos = updatedBounds.ExitPos,
			}
		end
		setNextPortalEnabled(true)
	end
	broadcastState({ BannerMessage = "Poder adquirido: " .. augmentDef.Name .. " — ¡Puerta ninja abierta!" })
end)

-- Recepción de intenciones de combate: Habilidades / Ataque Básico / ItemDash
castAbilityRemote.OnServerEvent:Connect(function(player: Player, rawSlot: unknown, rawAim: unknown)
	if rawSlot == "ItemDash" and typeof(rawAim) == "Vector3" then
		local st = getOrCreateState(player)
		if not st.InRun then
			return
		end
		local aimPoint = rawAim :: Vector3
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local flatDir = Vector3.new(aimPoint.X - root.Position.X, 0, aimPoint.Z - root.Position.Z)
		if CombatService.TryExecuteItemDash(player, st.EquippedItems, flatDir) then
			abilityEffectRemote:FireAllClients("Dash", {
				Origin = root.Position,
				Direction = flatDir.Unit,
				Distance = 22,
			})
		end
		return
	end

	CombatService.HandleCast(player, rawSlot, rawAim)
end)

-- Subida de rango de habilidad con puntos estilo Dota (Ctrl + Q/E/R/F o botón '+')
levelUpAbilityRemote.OnServerEvent:Connect(function(player: Player, rawSlot: unknown)
	CombatService.HandleLevelUp(player, rawSlot)
end)

-- Conexión de jugadores y manejo de muerte (incluye jugadores que entraron durante la carga inicial en Studio)
local function onCharacterAdded(player: Player, char: Model)
	task.wait(0.1)
	local st = getOrCreateState(player)
	syncPlayerSkinAttribute(player, st)
	local charDef = Characters[st.CharacterId]
	local expectedKey = getAppearanceKey(st)
	if
		charDef
		and char:GetAttribute("CustomCharacterId") ~= expectedKey
		and char:GetAttribute("AppliedAppearanceId") ~= expectedKey
	then
		task.defer(function()
			if player.Parent and player.Character == char then
				AppearanceService.ApplyCharacterSkin(player, charDef, getActiveSkin(st))
				applyPlayerCharacterStats(player, true)
			end
		end)
	end

	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and not st.InRun then
		-- Si el personaje apareció antes de que MapBuilder creara LobbyFloor/LobbySpawn, colocarlo sobre el spawn
		if root.Position.Y < 1 or root.Position.Y > 40 then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(Config.Game.LobbyPosition + Vector3.new(0, 0, -18))
		end
	end
	applyPlayerCharacterStats(player, true)
	pushState(player)

	-- Modo rápido de prueba desde VorakConfig: salta directo al combate contra Vorak al dar Play
	if VorakConfig.Debug.AutoStartBossFightOnPlay and not st.InRun then
		st.InRun = true
		if not Characters[st.CharacterId] or not Characters[st.CharacterId].KitModule then
			st.CharacterId = Config.Hero.DefaultCharacterId
		end
		HeroRuntime.Start(player, st.CharacterId)
		HeroRuntime.EnsureMinLevel(player, Config.Hero.MaxLevel)
		applyPlayerCharacterStats(player, true)
		teleportPlayer(player, getActiveZoneEntryPos(activeUniverse.FinalBossRound))
		if not runState.Active then
			startRound(activeUniverse.FinalBossRound)
		else
			pushState(player)
		end
	elseif VaelConfig.Debug.AutoStartBossFightOnPlay and not st.InRun then
		selectedUniverseId = "Naruto"
		activeUniverse = Universes.Naruto
		runState.UniverseId = "Naruto"
		runState.TotalRounds = getTotalRounds()
		mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName

		st.InRun = true
		if not Characters[st.CharacterId] or not Characters[st.CharacterId].KitModule then
			st.CharacterId = Config.Hero.DefaultCharacterId
		end
		narutoArcState.StageId = NarutoArcRegistry.PAIN_STAGE_ID
		local painDef = ensureActiveArcStage()
		painDef.ApplyLighting()
		HeroRuntime.Start(player, st.CharacterId)
		HeroRuntime.EnsureMinLevel(player, Config.Hero.MaxLevel)
		applyPlayerCharacterStats(player, true)
		teleportPlayer(player, getActiveZoneEntryPos(activeUniverse.FinalBossRound))
		if not runState.Active then
			startRound(activeUniverse.FinalBossRound)
		else
			pushState(player)
		end
	end

	local hum = char:WaitForChild("Humanoid") :: Humanoid
	hum.Died:Connect(function()
		local cur = getOrCreateState(player)
		if cur.InRun then
			endRunDefeat(player)
		end
	end)
end

local function onPlayerAdded(player: Player)
	getOrCreateState(player)
	player.CharacterAdded:Connect(function(char: Model)
		onCharacterAdded(player, char)
	end)
	if player.Character then
		task.spawn(onCharacterAdded, player, player.Character)
	end
end

Players.PlayerAdded:Connect(onPlayerAdded)
for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(onPlayerAdded, existingPlayer)
end

Players.PlayerRemoving:Connect(function(player: Player)
	if isInRun(player) then
		endRunDefeat(player, true)
	else
		resetPlayerRunState(player)
	end
	playerStates[player] = nil
end)
