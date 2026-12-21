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
local VettoConfig = require(Configs:WaitForChild("VettoConfig"))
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
local NarutoFolder = MapsFolder:WaitForChild("Naruto")
local NarutoLayout = require(NarutoFolder:WaitForChild("NarutoLayout"))
local NarutoStage = require(NarutoFolder:WaitForChild("NarutoStage"))
local BlackCloverArena = require(MapsFolder:WaitForChild("BlackClover"):WaitForChild("BlackCloverArena"))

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
	if activeUniverse.Id == "JJK" then return activeUniverse.TotalRounds end
	if activeUniverse.Id == "BlackClover" then return activeUniverse.TotalRounds end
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

local narutoStageModel: Model? = nil
local narutoNextPortalPart: Part? = nil
local narutoNextPrompt: ProximityPrompt? = nil
local buildingNarutoStage = false

local handleNextRoundRequest: (player: Player) -> ()

local function ensureNarutoStage(): Model
	if narutoStageModel and narutoStageModel.Parent then
		return narutoStageModel
	end
	if buildingNarutoStage then
		while buildingNarutoStage do
			task.wait(0.05)
		end
		if narutoStageModel and narutoStageModel.Parent then
			return narutoStageModel
		end
	end

	buildingNarutoStage = true
	broadcastState({ BannerMessage = "Construyendo Valle del Chakra (Naruto)..." })
	local built = NarutoStage.Build({
		Origin = NarutoLayout.DEFAULT_ORIGIN,
		ApplyLighting = false,
		CreateSpawnLocation = false,
	})

	local portalPart = Instance.new("Part")
	portalPart.Name = "NarutoNextRoundPortal"
	portalPart.Shape = Enum.PartType.Ball
	portalPart.Anchored = true
	portalPart.CanCollide = false
	portalPart.Size = Vector3.new(8, 12, 3)
	portalPart.Color = Color3.fromRGB(70, 255, 175)
	portalPart.Material = Enum.Material.Neon
	portalPart.Transparency = 1
	portalPart.Parent = built

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Siguiente Sala"
	prompt.ObjectText = "Valle del Chakra"
	prompt.HoldDuration = 0.2
	prompt.MaxActivationDistance = 14
	prompt.Enabled = false
	prompt.Parent = portalPart
	prompt.Triggered:Connect(function(player: Player)
		handleNextRoundRequest(player)
	end)

	narutoStageModel = built
	narutoNextPortalPart = portalPart
	narutoNextPrompt = prompt
	buildingNarutoStage = false
	return built
end

local function setNextPortalEnabled(enabled: boolean)
	local demoCore = mapRefs.NextRoundPortal:FindFirstChild("PortalCore") :: BasePart?
	if activeUniverse.Id == "Naruto" then
		if demoCore then
			demoCore.Transparency = 1
		end
		mapRefs.NextRoundPrompt.Enabled = false

		if narutoNextPortalPart and narutoNextPrompt then
			local exitPos = if runState.ActiveZone then runState.ActiveZone.ExitPos else nil
			if enabled and exitPos then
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
		local zoneId = NarutoStage.GetZoneIdForRound(roundNum)
		return NarutoStage.GetZoneEntryPosition(zoneId, NarutoLayout.DEFAULT_ORIGIN)
	end
	return Config.Game.ArenaCenter + Vector3.new(0, 0, 26)
end

local function activateZoneForRound(roundNum: number, teleportAllInRun: boolean)
	if activeUniverse.Id == "Naruto" then
		local stage = ensureNarutoStage()
		if roundNum > 1 then
			local prevZoneId = NarutoStage.GetZoneIdForRound(roundNum - 1)
			NarutoStage.SetZoneGatesLocked(stage, prevZoneId, false, false)
		end

		local zoneId = NarutoStage.GetZoneIdForRound(roundNum)
		local zoneInfo = NarutoStage.GetZoneBounds(zoneId, NarutoLayout.DEFAULT_ORIGIN, false)
		CombatUtil.SetArenaBounds({
			Shape = zoneInfo.Shape,
			Center = zoneInfo.Center,
			Radius = zoneInfo.Radius,
			HalfSizeX = zoneInfo.HalfSizeX,
			HalfSizeZ = zoneInfo.HalfSizeZ,
		})
		NarutoStage.SetZoneGatesLocked(stage, zoneId, roundNum > 1, roundNum < activeUniverse.FinalBossRound)
		runState.ZoneId = zoneId
		runState.ZoneName = zoneInfo.Name
		runState.ActiveZone = zoneInfo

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
		local stage = ensureNarutoStage()
		local zoneId = NarutoStage.GetZoneIdForRound(roundNum)
		local spawns = NarutoStage.GetZoneEnemySpawns(stage, zoneId)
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
		BlackCloverArena.Deactivate()
		MapBuilder.SetupLighting()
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
	BlackCloverArena.Deactivate()
	MapBuilder.SetupLighting()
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

-- Abre la Tienda Entre Salas tras superar una de las 4 Antesalas y aplica XP + nivel mínimo garantizado
local function finishAntechamber(roundNum: number)
	runState.BossHealth = 0
	runState.Phase = "Shop"
	runState.IsFinalBoss = false

	if activeUniverse.Id == "Naruto" then
		local stage = ensureNarutoStage()
		local zoneId = NarutoStage.GetZoneIdForRound(roundNum)
		NarutoStage.SetZoneGatesLocked(stage, zoneId, roundNum > 1, false)
		runState.ActiveZone = NarutoStage.GetZoneBounds(zoneId, NarutoLayout.DEFAULT_ORIGIN, true)
	end

	setNextPortalEnabled(true)

	local roomScale = 1 + (roundNum - 1) * Config.Hero.XpRoomScale
	local clearXp = math.floor(Config.Hero.XpPerRoomClear * roomScale)
	local minLevel = Config.Hero.MinLevelAfterRoom[roundNum] or roundNum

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

	local nextLabel = if roundNum + 1 >= activeUniverse.FinalBossRound
		then "¡Prepárate para el JEFE FINAL (Nivel 15)!"
		else string.format("Compra mejoras/aumentos para la Antesala %d.", roundNum + 1)
	broadcastState({ BannerMessage = string.format("¡ANTESALA %d SUPERADA! %s", roundNum, nextLabel) })
end

local function spawnBossForRound(roundNum: number, isFinal: boolean)
	runState.Phase = "Boss"
	runState.IsFinalBoss = isFinal

	-- Para el Jefe Final usamos un escalado mayor de ronda efectiva para que esté a la altura de un héroe Nivel 15
	local effectiveScaleRound = if isFinal then roundNum + 3 else roundNum
	local bossPos = if activeUniverse.Id == "Naruto"
		then NarutoStage.GetBossSpawn(ensureNarutoStage(), NarutoStage.GetZoneIdForRound(roundNum), NarutoLayout.DEFAULT_ORIGIN)
		else Config.Game.ArenaCenter + Vector3.new(0, 0, -28)
	local useVorakBoss = isFinal and activeUniverse.Id == "JJK"
	local useVaelBoss = isFinal and activeUniverse.Id == "Naruto"
	local useVettoMiniBoss = (not isFinal) and activeUniverse.Id == "BlackClover" and roundNum == 3

	local bossModel: Model
	if useVettoMiniBoss then
		bossModel = EnemyService.SpawnVettoMiniBoss(bossPos, isInRun, function(_, _)
			if not runState.Active or runState.Round ~= roundNum then
				return
			end
			for _, player in ipairs(Players:GetPlayers()) do
				local st = getOrCreateState(player)
				if st.InRun then
					st.RunGold += VettoConfig.Rewards.Gold
					st.Fragments += VettoConfig.Rewards.Fragments
					HeroRuntime.AddXp(player, VettoConfig.Rewards.Xp)
				end
			end
			finishAntechamber(roundNum)
		end)
	elseif useVorakBoss then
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
			elseif useVaelBoss then VaelConfig.BossName
			elseif useVettoMiniBoss then VettoConfig.ShortName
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
		elseif useVaelBoss then "¡SALA FINAL — VAEL, EL SOBERANO DEL ABISMO HA DESPERTADO!"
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

	setNextPortalEnabled(false)
	activateZoneForRound(roundNum, activeUniverse.Id == "Naruto" and roundNum > 1)
	if activeUniverse.Id == "BlackClover" then
		BlackCloverArena.Activate()
	else
		BlackCloverArena.Deactivate()
	end

	-- Tras dos oleadas del Dominio Maldito aparece Sukuna.
	if activeUniverse.Id == "JJK" and roundNum == 3 then
		runState.Phase = "Boss"
		runState.IsFinalBoss = true
		runState.EnemiesToKill = 1
		runState.BossName = "Sukuna · Rey de las Maldiciones"
		for _, member in Players:GetPlayers() do
			if isInRun(member) then HeroRuntime.EnsureMinLevel(member, Config.Hero.MaxLevel) end
		end
		local model = EnemyService.SpawnSukuna(Config.Game.ArenaCenter + Vector3.new(0, 0, -28), function()
			if not runState.Active or runState.Round ~= 3 or runState.Phase ~= "Boss" then return end
			for _, member in Players:GetPlayers() do
				if isInRun(member) then
					local state = getOrCreateState(member)
					state.RunGold += 250
					state.Fragments += Config.Rounds.BossEnemy.FragmentReward
				end
			end
			completeRunVictory()
		end)
		require(script.Parent.Enemies.Sukuna.SukunaService).Start(model, isInRun)
		local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		runState.BossMaxHealth = hum.MaxHealth
		runState.BossHealth = hum.Health
		hum.HealthChanged:Connect(function(hp)
			if not runState.Active or runState.Round ~= 3 then return end
			runState.BossHealth = math.max(0, math.ceil(hp))
			broadcastState()
		end)
		broadcastState({ BannerMessage = "¡Sukuna, Rey de las Maldiciones, ha aparecido!" })
		return
	end

	-- Demonio blanco cierra Black Clover después de Vetto y Megicula.
	if Config.DungeonPrototype.Enabled and activeUniverse.Id == "BlackClover" and roundNum == 5 then
		runState.Phase = "Boss"
		runState.IsFinalBoss = true
		runState.EnemiesToKill = 1
		runState.BossName = "Demonio blanco"
		local floorPosition = Config.Game.ArenaCenter - Vector3.new(0, 6, 12)
		local model = EnemyService.SpawnDemonioBlanco(floorPosition, function()
			if not runState.Active or runState.Round ~= 5 or runState.Phase ~= "Boss" then return end
			for _, member in Players:GetPlayers() do
				if isInRun(member) then
					local state = getOrCreateState(member)
					state.RunGold += Config.Rounds.BossEnemy.GoldReward
					state.Fragments += Config.Rounds.BossEnemy.FragmentReward
				end
			end
			completeRunVictory()
		end)
		local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		runState.BossMaxHealth = hum.MaxHealth
		runState.BossHealth = hum.Health
		hum.HealthChanged:Connect(function(hp)
			if not runState.Active or runState.Round ~= 5 then return end
			runState.BossHealth = math.max(0, math.ceil(hp))
			broadcastState()
		end)
		broadcastState({ BannerMessage = "Ronda 5 · Demonio blanco" })
		return
	end

	if Config.DungeonPrototype.Enabled and roundNum >= Config.DungeonPrototype.MinibossRound then
		if activeUniverse.Id == "BlackClover" and roundNum == 3 then
			runState.Phase = "Boss"
			runState.IsFinalBoss = false
			runState.EnemiesToKill = 1
			runState.BossName = VettoConfig.DisplayName
			local spawnPos = Config.Game.ArenaCenter + Vector3.new(0, 0, -24)
			local model = EnemyService.SpawnVettoMiniBoss(spawnPos, isInRun, function(_, _)
				if not runState.Active or runState.Phase ~= "Boss" or runState.Round ~= 3 then return end
				runState.EnemiesKilled = 1
				runState.BossHealth = 0
				for _, member in Players:GetPlayers() do
					if isInRun(member) then
						local state = getOrCreateState(member)
						state.Fragments += VettoConfig.Rewards.Fragments
						state.RunGold += VettoConfig.Rewards.Gold
						state.BestRound = math.max(state.BestRound, 3)
						HeroRuntime.AddXp(member, VettoConfig.Rewards.Xp)
					end
				end
				finishAntechamber(3)
			end)
			local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
			runState.BossMaxHealth = hum.MaxHealth
			runState.BossHealth = hum.Health
			local changed = hum.HealthChanged:Connect(function(hp)
				if not runState.Active or runState.Round ~= 3 then return end
				runState.BossHealth = math.max(0, math.ceil(hp))
				broadcastState()
			end)
			hum.Died:Once(function()
				changed:Disconnect()
			end)
			broadcastState({ BannerMessage = "Ronda 3 · ¡Vetto, La Desesperación ha aparecido!" })
			return
		end
		if activeUniverse.Id == "BlackClover" and roundNum == 4 then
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
				if not runState.Active or runState.Phase ~= "Boss" or runState.Round ~= 4 then return end
				runState.EnemiesKilled = 1
				runState.BossHealth = 0
				for _, member in Players:GetPlayers() do
					if isInRun(member) then
						local state = getOrCreateState(member)
						state.Fragments += settings.Fragments
						state.RunGold += settings.Gold
						state.BestRound = math.max(state.BestRound, 4)
						HeroRuntime.AddXp(member, settings.Xp)
					end
				end
				finishAntechamber(4)
			end)
			broadcastState({ BannerMessage = "Ronda 4 · Megicula" })
			return
		end
		runState.Phase = "AwaitingMiniBoss"
		runState.IsFinalBoss = false
		runState.EnemiesToKill = 0
		broadcastState({ BannerMessage = "Sala del minijefe preparada. Encuentro pendiente de diseño." })
		return
	end

	-- Sala 5: Jefe Final directo; garantiza Nivel 15 para tener todas las habilidades al máximo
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
	local prototypeWave = if Config.DungeonPrototype.Enabled then Config.DungeonPrototype.Waves[roundNum] else nil
	runState.EnemiesToKill = if prototypeWave then #prototypeWave else Config.Rounds.EnemiesPerRoundBase
		+ (roundNum - 1) * Config.Rounds.EnemiesPerRoundIncrement

	broadcastState({
		BannerMessage = string.format(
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
				local function onEnemyDied(enemyModel: Model, _: boolean)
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
						if activeUniverse.Id ~= "JJK" and not Config.DungeonPrototype.Enabled and isMiniBossRound(thisRound) then
							spawnBossForRound(thisRound, false)
						else
							finishAntechamber(thisRound)
						end
					else
						broadcastState()
					end
				end
				if activeUniverse.Id == "JJK" then
					EnemyService.SpawnByArchetype("JJK_CursedSpirit_Common", thisRound, getEnemySpawnPosForRound(thisRound), onEnemyDied)
				else
					EnemyService.SpawnMidRankDemon(demonVariant, demonPhase, getEnemySpawnPosForRound(thisRound), demonDamageCycle, onEnemyDied, isInRun)
				end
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
		ensureNarutoStage()
		NarutoStage.ApplyLighting()
	end

	local targetRound = if runState.Active then runState.Round else 1
	teleportPlayer(player, getActiveZoneEntryPos(targetRound))

	if not runState.Active then
		startRound(1)
	else
		pushState(player)
	end
end)

-- Portal directo del Lobby hacia Vetto (Minijefe de Mazmorra de Maná · Black Clover)
mapRefs.VettoPrompt.Triggered:Connect(function(player: Player)
	local st = getOrCreateState(player)
	if st.InRun then return end
	if runState.Active and (activeUniverse.Id ~= "BlackClover" or runState.Round ~= 3) then
		pushState(player, { BannerMessage = "Ya hay otra run activa en curso." })
		return
	end

	selectedUniverseId = "BlackClover"
	activeUniverse = Universes.BlackClover
	runState.UniverseId = "BlackClover"
	runState.TotalRounds = getTotalRounds()
	mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName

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
	HeroRuntime.EnsureMinLevel(player, VettoConfig.DirectChallengeHeroLevel)
	applyPlayerCharacterStats(player, true)
	BlackCloverArena.Activate()
	teleportPlayer(player, getActiveZoneEntryPos(3))

	if not runState.Active then
		startRound(3)
	else
		pushState(player)
	end
end)

-- Pasar a la siguiente sala (desde portal o botón en tienda)
handleNextRoundRequest = function(player: Player)
	local st = getOrCreateState(player)
	if not st.InRun or runState.Phase ~= "Shop" then
		return
	end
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
	BlackCloverArena.Deactivate()
	MapBuilder.SetupLighting()
	runState.Active = false
	runState.Phase = "Lobby"
	runState.Round = 0
	runState.ZoneId = ""
	runState.ZoneName = ""
	runState.ActiveZone = nil
	setNextPortalEnabled(false)
	broadcastState()
end)

-- Comprar en la Tienda Entre Salas: Aumentos del héroe, Ítems Anime o mejoras rápidas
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

	-- 1. Aumentos exclusivos del héroe (estilo Dota 2, compra única por run)
	local augmentDef = Augments.ById[itemId]
	if augmentDef then
		if not heroState or augmentDef.CharacterId ~= heroState.CharacterId then
			return
		end
		if HeroRuntime.HasAugment(heroState, itemId) or st.RunGold < augmentDef.ShopCostGold then
			return
		end
		st.RunGold -= augmentDef.ShopCostGold
		HeroRuntime.GrantAugment(player, itemId)
		pushState(player, { BannerMessage = "Aumento adquirido: " .. augmentDef.Name })
		return
	end

	-- 2. Ítems universales de temática anime (Definitions/Items.luau)
	local animeItem = Items[itemId]
	if animeItem then
		if st.RunGold < animeItem.ShopCostGold then
			return
		end
		-- Evitar comprar dos veces el mismo ítem con habilidad activa (Dash)
		if animeItem.StatModifiers and animeItem.StatModifiers.GrantsDash and table.find(st.EquippedItems, itemId) then
			return
		end
		st.RunGold -= animeItem.ShopCostGold
		table.insert(st.EquippedItems, itemId)
		local mods = animeItem.StatModifiers
		if mods then
			if mods.DamageMult then
				st.DamageMult += mods.DamageMult
			end
			if mods.CooldownReduction then
				st.CooldownMult = math.max(0.35, st.CooldownMult * (1 - mods.CooldownReduction))
			end
			if mods.WalkSpeedBonus then
				st.WalkSpeedBonus += mods.WalkSpeedBonus
			end
			if mods.MaxHPBonus then
				st.MaxHPBonus += mods.MaxHPBonus
				applyPlayerCharacterStats(player, true)
			else
				applyPlayerCharacterStats(player, false)
			end
		end
		pushState(player, { BannerMessage = "Ítem equipado: " .. animeItem.Name })
		return
	end

	-- 3. Mejoras generales de Config.ShopItems
	local chosenItem = nil
	for _, item in ipairs(Config.ShopItems) do
		if item.Id == itemId then
			chosenItem = item
			break
		end
	end
	if not chosenItem or st.RunGold < chosenItem.Cost then
		return
	end

	st.RunGold -= chosenItem.Cost
	if chosenItem.Type == "DamageMult" then
		st.DamageMult += chosenItem.Value
	elseif chosenItem.Type == "CooldownMult" then
		st.CooldownMult = math.max(0.35, st.CooldownMult * (1 - chosenItem.Value))
	elseif chosenItem.Type == "HealAndMaxHP" then
		st.MaxHPBonus += chosenItem.Value
		applyPlayerCharacterStats(player, true)
	end

	pushState(player, { BannerMessage = "Comprado: " .. chosenItem.Name })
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
		ensureNarutoStage()
		NarutoStage.ApplyLighting()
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
