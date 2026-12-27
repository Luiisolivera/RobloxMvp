--!strict
-- Servidor principal: controla la Grieta, el core loop oficial de 10 Salas (4 Combate, 3 Tiendas,
-- 2 Minijefes y 1 Jefe Final), Arcos por universo, Dificultades, Dominio (C/B/A/S), Misiones Secundarias
-- y delega el combate de héroes a CombatService / HeroRuntime.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local Config = require(Shared:WaitForChild("Config"))
local Configs = Shared:WaitForChild("Configs")
local RoguelikeConfig = require(Configs:WaitForChild("RoguelikeConfig"))
local VorakConfig = require(Configs:WaitForChild("VorakConfig"))
local VaelConfig = require(Configs:WaitForChild("VaelConfig"))
local VettoConfig = require(Configs:WaitForChild("VettoConfig"))
local ZabuzaConfig = require(Configs:WaitForChild("ZabuzaConfig"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Skins = require(Shared:WaitForChild("Definitions"):WaitForChild("Skins"))
local Items = require(Shared:WaitForChild("Definitions"):WaitForChild("Items"))
local Augments = require(Shared:WaitForChild("Definitions"):WaitForChild("Augments"))
local Universes = require(Shared:WaitForChild("Definitions"):WaitForChild("Universes"))
local Enemies = require(Shared:WaitForChild("Definitions"):WaitForChild("Enemies"))
local MidRankDemonConfig = require(Configs:WaitForChild("MidRankDemonConfig"))

local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local EnemyService = require(script.Parent:WaitForChild("EnemyService"))
local Services = script.Parent:WaitForChild("Services")
local AppearanceService = require(Services:WaitForChild("AppearanceService"))
local CombatService = require(Services:WaitForChild("CombatService"))
local CombatUtil = require(Services:WaitForChild("Combat"):WaitForChild("CombatUtil"))
local HeroRuntime = require(Services:WaitForChild("Combat"):WaitForChild("HeroRuntime"))
local ShopNpcService = require(Services:WaitForChild("ShopNpcService"))
local MissionService = require(Services:WaitForChild("MissionService"))
local PartyService = require(Services:WaitForChild("PartyService"))
local ProgressionService = require(Services:WaitForChild("ProgressionService"))
local MapsFolder = script.Parent:WaitForChild("Maps")
local NarutoArcRegistry = require(MapsFolder:WaitForChild("NarutoArcRegistry"))
local BlackCloverArena = require(MapsFolder:WaitForChild("BlackClover"):WaitForChild("BlackCloverArena"))

-- Inicializar carpetas de assets predefinidos sin sobrescribir modelos existentes en Studio
AssetRegistry.EnsureAssetFolders()
task.spawn(AppearanceService.PrewarmCharacterTemplate, "JJK_Vessel")
task.spawn(AppearanceService.PrewarmCharacterTemplate, "BC_AntiMagic")
task.spawn(AppearanceService.PrewarmCharacterTemplate, "BC_WindSpirit")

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

local enemyAttackVFXRemote = Instance.new("UnreliableRemoteEvent")
enemyAttackVFXRemote.Name = "EnemyAttackVFX"
enemyAttackVFXRemote.Parent = remotes

local buyShopItemRemote = Instance.new("RemoteEvent")
buyShopItemRemote.Name = "BuyShopItem"
buyShopItemRemote.Parent = remotes

local rerollShopRemote = Instance.new("RemoteEvent")
rerollShopRemote.Name = "RerollShop"
rerollShopRemote.Parent = remotes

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

local openRiftSelectorRemote = Instance.new("RemoteEvent")
openRiftSelectorRemote.Name = "OpenRiftSelector"
openRiftSelectorRemote.Parent = remotes

local openMerchantShopRemote = Instance.new("RemoteEvent")
openMerchantShopRemote.Name = "OpenMerchantShop"
openMerchantShopRemote.Parent = remotes

local confirmRiftEntryRemote = Instance.new("RemoteEvent")
confirmRiftEntryRemote.Name = "ConfirmRiftEntry"
confirmRiftEntryRemote.Parent = remotes

local debugSwitchArcStageRemote = Instance.new("RemoteEvent")
debugSwitchArcStageRemote.Name = "DebugSwitchArcStage"
debugSwitchArcStageRemote.Parent = remotes

local cachedArcStageList: { { Id: string, Order: number, DisplayName: string, BossLabel: string, BossKind: string } } = {}
for _, stageId in ipairs(NarutoArcRegistry.STAGE_ORDER) do
	local def = NarutoArcRegistry.GetStage(stageId)
	if def then
		table.insert(cachedArcStageList, {
			Id = def.Id,
			Order = def.Order,
			DisplayName = def.DisplayName,
			BossLabel = def.BossLabel,
			BossKind = def.BossKind,
		})
	end
end

local stateUpdateRemote = Instance.new("RemoteEvent")
stateUpdateRemote.Name = "GameStateUpdate"
stateUpdateRemote.Parent = remotes

local partyActionRemote = Instance.new("RemoteEvent")
partyActionRemote.Name = "PartyAction"
partyActionRemote.Parent = remotes

local lobbyStoreActionRemote = Instance.new("RemoteEvent")
lobbyStoreActionRemote.Name = "LobbyStoreAction"
lobbyStoreActionRemote.Parent = remotes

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
mapRefs.RiftPrompt.ObjectText = "Grieta Dimensional"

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
	PhysicalDamageMult: number,
	SpecialDamageMult: number,
	AttackSpeedBonus: number,
	MaxManaBonus: number,
	ManaRegenBonus: number,
	PhysicalDefenseBonus: number,
	SpecialDefenseBonus: number,
	RoomShieldPercent: number,
	DodgeChanceBonus: number,
	HealthRegenFlat: number,
	CritChance: number,
	CritDamageBonus: number,
	LifestealPercent: number,
	ExplosiveProcChance: number,
	ExplosiveRadius: number,
	ExplosiveDamageRatio: number,
	OnHitSlowPercent: number,
	OnHitSlowDuration: number,
	DashDistanceBonusMult: number,
	GoldRewardMult: number,
	XpRewardMult: number,
	ExtraLives: number,
	ExtraLivesBoughtRun: number,
	PendingRoomDamageBonus: number,
	PendingRoomAttackSpeedBonus: number,
	ActiveRoomDamageBonus: number,
	ActiveRoomAttackSpeedBonus: number,
	EquippedItems: { string },
	BestRound: number,
	Downed: boolean,
	CurseMaxHpMult: number,
	CurseDamageMult: number,
	EquippedPetId: string?,
	RunFragmentsEarned: number,
}

local playerStates: { [Player]: PlayerState } = {}
local pendingRiftPlayers: { [Player]: boolean } = {}
local activeRunPartyId: string? = nil

-- Devuelve true si el jugador está activo y vivo en la run (excluye espectadores Downed)
local function isInRun(player: Player): boolean
	local state = playerStates[player]
	return state ~= nil and state.InRun and not state.Downed
end

local function countDownedAllies(excludePlayer: Player?): number
	local count = 0
	for p, pst in pairs(playerStates) do
		if p ~= excludePlayer and pst.InRun and pst.Downed then
			count += 1
		end
	end
	return count
end

local narutoArcState = {
	StageId = NarutoArcRegistry.FIRST_STAGE_ID,
	StageModels = {} :: { [string]: Model },
	WiredStages = {} :: { [string]: boolean },
	BossDefeated = {} :: { [string]: boolean },
	ChambersCleared = {} :: { [string]: { [number]: boolean } },
	VisitedTemplates = {} :: { [string]: boolean },
	CurrentTemplateId = "",
	CurrentDoorOffers = {} :: { any },
	DoorTransitionLock = false,
}

local function getTotalRounds(): number
	if activeUniverse.Id == "Naruto" then
		local def = NarutoArcRegistry.GetStage(narutoArcState.StageId)
		if def and def.TotalRounds then
			return def.TotalRounds
		end
		return activeUniverse.TotalRounds
	end
	return activeUniverse.TotalRounds or RoguelikeConfig.TotalRooms
end

-- Mapeo de cada etapa del arco de Naruto hacia su arquetipo de minijefe/jefe en Definitions/Enemies
local NARUTO_STAGE_BOSSES: { [string]: string } = {
	Zabuza = ZabuzaConfig.Model,
	Kimimaro = "Naruto_Kimimaro_MiniBoss",
	Gaara = "Naruto_Gaara_Boss",
	Deidara = "Naruto_Deidara_MiniBoss",
	HidanKakuzu = "Naruto_HidanKakuzu_MiniBoss",
	Naruto = "Naruto_Pain_Boss",
	Kabuto = "Naruto_Kabuto_MiniBoss",
	Obito = "Naruto_Obito_MiniBoss",
	Madara = "Naruto_Madara_Boss",
}

-- Selección de enemigos comunes temáticos según la etapa del arco de Naruto
local function chooseNarutoCommonArchetype(stageOrder: number, isElite: boolean): string
	if isElite then
		return if stageOrder >= 6 then "Naruto_WhiteZetsu_Common" else "Naruto_SoundNinja_Common"
	end
	if stageOrder <= 3 then
		return if math.random() < 0.7 then "Naruto_RogueShinobi_Common" else "Naruto_SoundNinja_Common"
	elseif stageOrder <= 6 then
		local r = math.random()
		if r < 0.4 then
			return "Naruto_RogueShinobi_Common"
		elseif r < 0.8 then
			return "Naruto_SoundNinja_Common"
		end
		return "Naruto_WhiteZetsu_Common"
	else
		return if math.random() < 0.6 then "Naruto_WhiteZetsu_Common" else "Naruto_SoundNinja_Common"
	end
end

local function getDefaultArc(universeDef: Types.UniverseThemeDef): Types.ArcDef?
	if universeDef.Arcs and #universeDef.Arcs > 0 then
		return universeDef.Arcs[1]
	end
	return nil
end

local function resolveArc(universeDef: Types.UniverseThemeDef, arcId: string?): Types.ArcDef?
	if universeDef.Arcs and #universeDef.Arcs > 0 then
		if arcId and arcId ~= "" then
			for _, arc in ipairs(universeDef.Arcs) do
				if arc.Id == arcId then
					return arc
				end
			end
		end
		return universeDef.Arcs[1]
	end
	return nil
end

local function resolveDifficultyId(rawDiff: unknown): RoguelikeConfig.DifficultyId
	if typeof(rawDiff) == "string" and RoguelikeConfig.Difficulties[rawDiff :: RoguelikeConfig.DifficultyId] then
		return rawDiff :: RoguelikeConfig.DifficultyId
	end
	return "Normal"
end

type ActiveMissionSnapshot = {
	Id: string,
	Title: string,
	Description: string,
	Type: string,
	Progress: number,
	Target: number,
	Completed: boolean,
	GoldReward: number,
	FragmentReward: number,
}

type MasterySnapshot = {
	Room: number,
	Rank: string,
	Points: number,
	TargetPoints: number,
	GoldBonus: number,
	FragmentBonus: number,
}

local defaultArc = getDefaultArc(activeUniverse)

-- Estado global de la incursión
local runState = {
	Active = false,
	Phase = "Lobby", -- "Lobby" | "Combat" | "Boss" | "Shop" | "RoomCleared" | "AwaitingMiniBoss"
	Round = 0,
	TotalRounds = getTotalRounds(),
	UniverseId = selectedUniverseId :: Types.UniverseId,
	ArcId = if defaultArc then defaultArc.Id else "",
	ArcDisplayName = if defaultArc then defaultArc.DisplayName else "",
	DifficultyId = "Normal" :: RoguelikeConfig.DifficultyId,
	DifficultyDisplayName = RoguelikeConfig.GetDifficulty("Normal").DisplayName,
	RoomType = "Combat" :: RoguelikeConfig.RoomType,
	RoomName = "",
	RoomTimeRemaining = 0,
	RoomTimeLimit = 0,
	TimedOut = false,
	LivesLostInRoom = 0,
	UsedBossIds = {} :: { [string]: boolean },
	ActiveMission = nil :: ActiveMissionSnapshot?,
	LastMastery = nil :: MasterySnapshot?,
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

local function zeroRunItemStats(st: PlayerState)
	st.RunGold = 0
	st.DamageMult = 1.0
	st.CooldownMult = 1.0
	st.MaxHPBonus = 0
	st.WalkSpeedBonus = 0
	st.PhysicalDamageMult = 1.0
	st.SpecialDamageMult = 1.0
	st.AttackSpeedBonus = 0
	st.MaxManaBonus = 0
	st.ManaRegenBonus = 0
	st.PhysicalDefenseBonus = 0
	st.SpecialDefenseBonus = 0
	st.RoomShieldPercent = 0
	st.DodgeChanceBonus = 0
	st.HealthRegenFlat = 0
	st.CritChance = 0
	st.CritDamageBonus = 0
	st.LifestealPercent = 0
	st.ExplosiveProcChance = 0
	st.ExplosiveRadius = 0
	st.ExplosiveDamageRatio = 0
	st.OnHitSlowPercent = 0
	st.OnHitSlowDuration = 0
	st.DashDistanceBonusMult = 0
	st.GoldRewardMult = 1.0
	st.XpRewardMult = 1.0
	st.ExtraLives = 0
	st.ExtraLivesBoughtRun = 0
	st.PendingRoomDamageBonus = 0
	st.PendingRoomAttackSpeedBonus = 0
	st.ActiveRoomDamageBonus = 0
	st.ActiveRoomAttackSpeedBonus = 0
	st.EquippedItems = {}
	st.Downed = false
	st.CurseMaxHpMult = 0
	st.CurseDamageMult = 0
	st.RunFragmentsEarned = 0
end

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
			PhysicalDamageMult = 1.0,
			SpecialDamageMult = 1.0,
			AttackSpeedBonus = 0,
			MaxManaBonus = 0,
			ManaRegenBonus = 0,
			PhysicalDefenseBonus = 0,
			SpecialDefenseBonus = 0,
			RoomShieldPercent = 0,
			DodgeChanceBonus = 0,
			HealthRegenFlat = 0,
			CritChance = 0,
			CritDamageBonus = 0,
			LifestealPercent = 0,
			ExplosiveProcChance = 0,
			ExplosiveRadius = 0,
			ExplosiveDamageRatio = 0,
			OnHitSlowPercent = 0,
			OnHitSlowDuration = 0,
			DashDistanceBonusMult = 0,
			GoldRewardMult = 1.0,
			XpRewardMult = 1.0,
			ExtraLives = 0,
			ExtraLivesBoughtRun = 0,
			PendingRoomDamageBonus = 0,
			PendingRoomAttackSpeedBonus = 0,
			ActiveRoomDamageBonus = 0,
			ActiveRoomAttackSpeedBonus = 0,
			EquippedItems = {},
			BestRound = 0,
			Downed = false,
			CurseMaxHpMult = 0,
			CurseDamageMult = 0,
			EquippedPetId = nil,
			RunFragmentsEarned = 0,
		}
		playerStates[player] = st
	end
	return st
end

local function awardFragments(player: Player, amount: number)
	if amount <= 0 then
		return
	end
	local st = getOrCreateState(player)
	local rounded = math.floor(amount + 0.5)
	if rounded <= 0 then
		return
	end
	st.RunFragmentsEarned += rounded
	st.Fragments = ProgressionService.AddFragments(player, rounded)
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
	local currentOffer: Types.ShopOfferState? = nil
	if st.InRun and runState.Phase == "Shop" then
		local heroState = HeroRuntime.Get(player)
		local ownedAugs = if heroState then heroState.Augments else {}
		currentOffer = ShopNpcService.GetOrCreateOffer(
			player,
			st.CharacterId,
			st.EquippedItems,
			ownedAugs,
			st.ExtraLives,
			st.ExtraLivesBoughtRun,
			countDownedAllies(player)
		)
	end
	local playerParty = PartyService.GetPlayerParty(player)
	local payload: { [string]: any } = {
		InRun = st.InRun,
		Downed = st.Downed,
		DownedAlliesCount = countDownedAllies(player),
		CharacterId = st.CharacterId,
		SkinId = if activeSkin then activeSkin.Id else "",
		RunGold = st.RunGold,
		Fragments = st.Fragments,
		DamageMult = math.max(0.4, st.DamageMult + st.ActiveRoomDamageBonus + st.CurseDamageMult),
		CooldownMult = st.CooldownMult,
		ExtraLives = st.ExtraLives,
		ShopOffer = currentOffer,
		EquippedItems = st.EquippedItems,
		BestRound = st.BestRound,
		Profile = ProgressionService.GetPublicSnapshot(player),
		Party = if playerParty then PartyService.SerializeParty(playerParty) else nil,
		PublicParties = if not st.InRun then PartyService.GetPublicPartySnapshots() else nil,
		Phase = runState.Phase,
		Round = runState.Round,
		TotalRounds = runState.TotalRounds,
		DungeonPrototype = Config.DungeonPrototype.Enabled,
		UniverseId = activeUniverse.Id,
		UniverseDisplayName = activeUniverse.DisplayName,
		ArcId = runState.ArcId,
		ArcDisplayName = runState.ArcDisplayName,
		DifficultyId = runState.DifficultyId,
		DifficultyDisplayName = runState.DifficultyDisplayName,
		RoomType = runState.RoomType,
		RoomName = runState.RoomName,
		RoomTimeRemaining = runState.RoomTimeRemaining,
		RoomTimeLimit = runState.RoomTimeLimit,
		TimedOut = runState.TimedOut,
		ActiveMission = runState.ActiveMission,
		LastMastery = runState.LastMastery,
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
		ArcStageId = if activeUniverse.Id == "Naruto" then narutoArcState.StageId else "",
		ArcStages = if Config.Debug.EnableStageSwitcher then cachedArcStageList else nil,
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
	if heroState and HeroRuntime.HasAugment(heroState, "Vessel_Endurance") then
		newMax = math.floor(newMax * 1.15 + 0.5)
	end
	-- El nivel y los objetos modifican la vida real incluso durante Posesión.
	newMax *= (hum:GetAttribute("MaxHealthScale") :: number?) or 1
	if st.CurseMaxHpMult ~= 0 then
		newMax = math.max(40, math.floor(newMax * math.max(0.45, 1 + st.CurseMaxHpMult) + 0.5))
	end
	hum.MaxHealth = newMax
	hum:SetAttribute("MoveBonus", st.WalkSpeedBonus)
	hum:SetAttribute("ExtraLives", st.ExtraLives)
	char:SetAttribute("ItemDodgeChance", math.min(0.50, st.DodgeChanceBonus))
	player:SetAttribute("EquippedPetId", st.EquippedPetId or "")
	player:SetAttribute("ItemMaxManaBonus", st.MaxManaBonus)
	player:SetAttribute("ItemManaRegenBonus", st.ManaRegenBonus)
	player:SetAttribute("ItemHealthRegenFlat", st.HealthRegenFlat)
	if charDef then
		local attrs = AbilityMath.GetCharacterAttributes(charDef, level)
		hum:SetAttribute("PhysicalDefense", attrs.Defense + st.PhysicalDefenseBonus)
		hum:SetAttribute("SpecialDefense", attrs.SpecialDefense + st.SpecialDefenseBonus)
		hum:SetAttribute("MoveSpeedMult", 1 + math.max(0, attrs.MoveSpeedBonusPercent) / 100)
	else
		hum:SetAttribute("PhysicalDefense", st.PhysicalDefenseBonus)
		hum:SetAttribute("SpecialDefense", st.SpecialDefenseBonus)
		hum:SetAttribute("MoveSpeedMult", 1)
	end
	if heroState then
		HeroRuntime.SyncManaAttributes(player)
	end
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
		BannerMessage = if charDef and charDef.Innate and charDef.Innate.MaxStacks then
			string.format("¡NIVEL %d! +1 punto de habilidad", newLevel)
			else string.format("¡NIVEL %d! +1 Punto de Habilidad (%s mejorada)", newLevel, innateName),
	})
end)

CombatUtil.SetLethalReviveHandler(function(hum: Humanoid): boolean
	local char = hum.Parent
	if not char or not char:IsA("Model") then
		return false
	end
	local player = Players:GetPlayerFromCharacter(char)
	if not player then
		return false
	end
	local st = playerStates[player]
	if not st or not st.InRun or st.ExtraLives <= 0 then
		return false
	end
	st.ExtraLives -= 1
	runState.LivesLostInRoom += 1
	hum:SetAttribute("ExtraLives", st.ExtraLives)
	local respawnRatio = RoguelikeConfig.Lives.RespawnHealthRatio
	local invulnSeconds = RoguelikeConfig.Lives.RespawnInvulnerabilitySeconds
	hum.Health = math.max(1, math.floor(hum.MaxHealth * respawnRatio + 0.5))
	char:SetAttribute("InvulnerableUntil", os.clock() + invulnSeconds)
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		abilityEffectRemote:FireAllClients("ExtraLifeRevive", {
			Position = root.Position,
			UserId = player.UserId,
		})
	end
	pushState(player, {
		BannerMessage = string.format("¡VIDA EXTRA ACTIVADA! Te quedan %d.", st.ExtraLives),
	})
	return true
end)

CombatService.Init(abilityEffectRemote, function(player: Player): CombatService.RunContext?
	local st = playerStates[player]
	if not st then
		return nil
	end
	return {
		InRun = st.InRun and not st.Downed,
		CombatOpen = (runState.Phase == "Combat" or runState.Phase == "Boss") and not st.Downed,
		DamageMult = math.max(0.4, st.DamageMult + st.ActiveRoomDamageBonus + st.CurseDamageMult),
		CooldownMult = st.CooldownMult,
		PhysicalDamageMult = st.PhysicalDamageMult,
		SpecialDamageMult = st.SpecialDamageMult,
		AttackSpeedBonus = st.AttackSpeedBonus + st.ActiveRoomAttackSpeedBonus,
		CritChance = st.CritChance,
		CritDamageBonus = st.CritDamageBonus,
		LifestealPercent = st.LifestealPercent,
		ExplosiveProcChance = st.ExplosiveProcChance,
		ExplosiveRadius = st.ExplosiveRadius,
		ExplosiveDamageRatio = st.ExplosiveDamageRatio,
		OnHitSlowPercent = st.OnHitSlowPercent,
		OnHitSlowDuration = st.OnHitSlowDuration,
		DashDistanceBonusMult = st.DashDistanceBonusMult,
	}
end, function(): { Model }
	return EnemyService.GetActiveEnemies()
end)

-- Helpers para aplicar multiplicadores de Oro y XP de ítems (Radar del Dragón / Banda de Entrenamiento)
local function grantRunGold(player: Player, baseGold: number)
	local st = getOrCreateState(player)
	if not st.InRun or baseGold <= 0 then
		return
	end
	local gained = math.floor(baseGold * math.max(0.1, st.GoldRewardMult) + 0.5)
	st.RunGold += gained
end

local function grantRunXp(player: Player, baseXp: number)
	local st = getOrCreateState(player)
	if not st.InRun or baseXp <= 0 then
		return
	end
	local gained = math.floor(baseXp * math.max(0.1, st.XpRewardMult) + 0.5)
	HeroRuntime.AddXp(player, gained)
end

local function teleportPlayer(player: Player, pos: Vector3)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not char or not root then
		return
	end
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local targetXZ = pos + Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = { char }
	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if enemiesFolder then
		table.insert(exclude, enemiesFolder)
	end
	rayParams.FilterDescendantsInstances = exclude
	local hit = workspace:Raycast(Vector3.new(targetXZ.X, pos.Y + 12, targetXZ.Z), Vector3.new(0, -40, 0), rayParams)
	local hum = char:FindFirstChildOfClass("Humanoid")
	local footOffset = (if hum and hum.HipHeight > 0 then hum.HipHeight else 2.0) + root.Size.Y * 0.5 + 0.1
	local finalY = if hit then hit.Position.Y + footOffset else pos.Y + 0.5
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	char:PivotTo(CFrame.new(targetXZ.X, finalY, targetXZ.Z))
end

local function setLoadingOverlay(players: { Player }, active: boolean, title: string?, subtitle: string?)
	local payload = {
		Active = active,
		Title = title,
		Subtitle = subtitle,
	}
	for _, p in ipairs(players) do
		if p.Parent then
			pushState(p, { Loading = payload })
		end
	end
end

local function anchorPlayersAtTarget(players: { Player }, targetPos: Vector3?)
	for _, p in ipairs(players) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.Anchored = true
			if targetPos then
				root.CFrame = CFrame.new(targetPos + Vector3.new(math.random(-4, 4), 3, math.random(-4, 4)))
			end
		end
	end
end

local function releasePlayersAnchor(players: { Player })
	for _, p in ipairs(players) do
		local char = p.Character
		local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			root.AssemblyLinearVelocity = Vector3.zero
			root.AssemblyAngularVelocity = Vector3.zero
			root.Anchored = false
		end
	end
end

-- Teletransporte seguro con pantalla de carga: ancla al jugador, pide streaming del Terrain/piezas
-- con RequestStreamAroundAsync y verifica que haya suelo sólido debajo antes de soltarlo.
local function safeTeleportPlayers(players: { Player }, targetPos: Vector3, title: string?, subtitle: string?, keepOverlayIfNil: boolean?)
	if #players == 0 then
		return
	end
	if title then
		setLoadingOverlay(players, true, title, subtitle)
	end
	anchorPlayersAtTarget(players, targetPos)

	local remaining = #players
	local done = false
	for _, p in ipairs(players) do
		task.spawn(function()
			if p.Parent then
				pcall(function()
					p:RequestStreamAroundAsync(targetPos, 10)
				end)
			end
			remaining -= 1
			if remaining <= 0 then
				done = true
			end
		end)
	end

	local deadline = os.clock() + 12
	while not done and os.clock() < deadline do
		task.wait(0.05)
	end

	-- Confirmar que el terreno/piso sólido exista en la posición de llegada antes de desanclar
	local rayParams = RaycastParams.new()
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	local exclude: { Instance } = {}
	for _, p in ipairs(players) do
		if p.Character then
			table.insert(exclude, p.Character)
		end
	end
	rayParams.FilterDescendantsInstances = exclude

	local groundCheckDeadline = os.clock() + 1.5
	while os.clock() < groundCheckDeadline do
		local hit = workspace:Raycast(targetPos + Vector3.new(0, 12, 0), Vector3.new(0, -32, 0), rayParams)
		if hit then
			break
		end
		task.wait(0.08)
	end

	task.wait(0.2)
	releasePlayersAnchor(players)
	if title and not keepOverlayIfNil then
		setLoadingOverlay(players, false)
	end
end

local wiredExitPortals: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local buildingArcStages: { [string]: boolean } = {}
local narutoNextPortalPart: Part? = nil
local narutoNextPrompt: ProximityPrompt? = nil
local lastChamberAdvanceTime = 0
local lastStagePortalTime = 0
local debugSwitchLock = false

local handleNextRoundRequest: (player: Player) -> ()
local handleStageExitPortal: (player: Player, sourceStageId: string) -> ()
local handleChooseBranchDoor: (player: Player, sourceStageId: string, offer: any) -> ()

local function getActiveArcStageDef(): NarutoArcRegistry.ArcStageDef
	local def = NarutoArcRegistry.GetStage(narutoArcState.StageId)
	if def then
		return def
	end
	narutoArcState.StageId = NarutoArcRegistry.FIRST_STAGE_ID
	return NarutoArcRegistry.Stages[NarutoArcRegistry.FIRST_STAGE_ID]
end

local function getActiveFinalBossRound(): number
	if activeUniverse.Id == "Naruto" then
		local def = getActiveArcStageDef()
		if def.FinalBossRound then
			return def.FinalBossRound
		end
	end
	return activeUniverse.FinalBossRound
end

local function isActiveArcNonLinear(): boolean
	if activeUniverse.Id ~= "Naruto" then
		return false
	end
	local def = getActiveArcStageDef()
	return def.IsNonLinear == true
end

local function arePreChambersCleared(stageId: string): boolean
	local cleared = narutoArcState.ChambersCleared[stageId]
	if not cleared then
		return false
	end
	local def = NarutoArcRegistry.GetStage(stageId)
	local bossRound = (def and def.FinalBossRound) or activeUniverse.FinalBossRound
	local preCount = math.max(1, bossRound - 1)
	for chamberNum = 1, preCount do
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
	narutoArcState.VisitedTemplates = {}
	narutoArcState.CurrentTemplateId = ""
	narutoArcState.CurrentDoorOffers = {}
	narutoArcState.DoorTransitionLock = false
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

-- Conecta el portal 3D de la sala de jefe/minijefe (puede cargarse dinámicamente en Zabuza)
local function wireStageExitPortal(stageDef: NarutoArcRegistry.ArcStageDef, stageModel: Model)
	local portal = stageDef.GetExitPortal(stageModel)
	if not portal or wiredExitPortals[portal] then
		return
	end
	wiredExitPortals[portal] = true

	local portalTrigger = stageDef.GetExitPortalTrigger(stageModel)
	if portalTrigger then
		portalTrigger.Touched:Connect(function(hit: BasePart)
			local char = hit.Parent
			local player = if char then Players:GetPlayerFromCharacter(char) else nil
			if player and isInRun(player) then
				handleStageExitPortal(player, stageDef.Id)
			end
		end)
	end

	local portalPrompt = stageDef.GetExitPortalPrompt(stageModel)
	if portalPrompt then
		portalPrompt.Triggered:Connect(function(player: Player)
			handleStageExitPortal(player, stageDef.Id)
		end)
	end
end

-- Conecta los triggers y ProximityPrompts de las 1, 2 o 3 puertas bifurcadas activas
local function wireActiveBranchDoors(stageDef: NarutoArcRegistry.ArcStageDef, stageModel: Model)
	if not stageDef.GetDoorTriggers then
		return
	end
	local handles = stageDef.GetDoorTriggers(stageModel)
	for _, h in ipairs(handles) do
		local offer = h.Offer
		local trig = h.Trigger :: BasePart
		trig.Touched:Connect(function(hit: BasePart)
			local char = hit.Parent
			local player = if char then Players:GetPlayerFromCharacter(char) else nil
			if player and isInRun(player) then
				handleChooseBranchDoor(player, stageDef.Id, offer)
			end
		end)
		if h.Prompt then
			h.Prompt.Triggered:Connect(function(player: Player)
				handleChooseBranchDoor(player, stageDef.Id, offer)
			end)
		end
	end
end

-- Construye los candidatos de habilidad a mejorar en los carteles de las puertas
local SLOT_FALLBACK_LABELS: { [Types.UpgradableSlot]: string } = {
	Passive = "Pasiva (F)",
	Skill1 = "Habilidad 1 (Q)",
	Skill2 = "Habilidad 2 (E)",
	Ultimate = "Definitiva (R)",
}

local function buildCandidateSlotsForRun(): { { Slot: Types.UpgradableSlot, Label: string, SubLabel: string, IsMaxed: boolean } }
	local inRunHeroes: { HeroRuntime.HeroState } = {}
	local uniqueCharId: string? = nil
	local sameHero = true

	for _, p in ipairs(Players:GetPlayers()) do
		local st = playerStates[p]
		if st and st.InRun then
			local hs = HeroRuntime.Get(p)
			if hs then
				table.insert(inRunHeroes, hs)
				if uniqueCharId == nil then
					uniqueCharId = hs.CharacterId
				elseif uniqueCharId ~= hs.CharacterId then
					sameHero = false
				end
			end
		end
	end

	local sharedCharDef = if sameHero and uniqueCharId then Characters[uniqueCharId] else nil
	local candidates: { { Slot: Types.UpgradableSlot, Label: string, SubLabel: string, IsMaxed: boolean } } = {}

	for _, slot in ipairs(AbilityMath.UPGRADABLE_SLOTS) do
		local anyCanUpgrade = (#inRunHeroes == 0)
		for _, hs in ipairs(inRunHeroes) do
			local ability = AbilityMath.GetAbility(hs.CharDef, slot)
			local current = hs.Ranks[slot] or 0
			if current < AbilityMath.GetMaxRank(ability) then
				anyCanUpgrade = true
				break
			end
		end

		local label = SLOT_FALLBACK_LABELS[slot]
		if sharedCharDef then
			local ab = AbilityMath.GetAbility(sharedCharDef, slot)
			local prefix = if slot == "Passive"
				then "Pasiva"
				elseif slot == "Skill1" then "Habilidad 1"
				elseif slot == "Skill2" then "Habilidad 2"
				else "Definitiva"
			label = string.format("%s: %s", prefix, ab.Name)
		end

		table.insert(candidates, {
			Slot = slot,
			Label = label,
			SubLabel = if anyCanUpgrade then "Al pasar esta puerta: +1 Nivel" else "Al pasar: +1 Punto de Habilidad",
			IsMaxed = not anyCanUpgrade,
		})
	end

	return candidates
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

	-- Conectar avance físico al cruzar la puerta ninja abierta de cada cámara lineal (1..4)
	if not stageDef.IsNonLinear then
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
	end

	-- Conectar el portal 3D de salida de la sala del jefe/minijefe hacia el siguiente mapa del arco
	wireStageExitPortal(stageDef, built)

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

		-- En mapas NO LINEALES (Zabuza) y en la sala de jefe, se usan exclusivamente las puertas/portal 3D.
		local allowChamberPortal = enabled and not isActiveArcNonLinear() and runState.Round < getActiveFinalBossRound()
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
		local stageDef, stageModel = ensureActiveArcStage()
		if stageDef.IsNonLinear and stageDef.GetActiveEntryPosition then
			return stageDef.GetActiveEntryPosition(stageModel)
		end
		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		return stageDef.GetZoneEntryPosition(zoneId)
	end
	return Config.Game.ArenaCenter + Vector3.new(0, 0, 26)
end

local function activateZoneForRound(roundNum: number, teleportAllInRun: boolean)
	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		local bossRound = getActiveFinalBossRound()
		local isBossRoom = roundNum >= bossRound

		-- Flujo NO LINEAL (Zabuza): 7 antesalas con 1..3 puertas aleatorias + Cámara 8 (Zabuza)
		if stageDef.IsNonLinear and stageDef.LoadChamber and stageDef.GetActiveZoneBounds and stageDef.GetActiveTemplateId then
			if roundNum == 1 and narutoArcState.CurrentTemplateId == "" then
				local initId = if stageDef.PickInitialTemplateId then stageDef.PickInitialTemplateId() else "Combat_MuelleBastion"
				stageDef.LoadChamber(stageModel, initId, 1)
				narutoArcState.CurrentTemplateId = initId
				narutoArcState.VisitedTemplates[initId] = true
			elseif isBossRoom then
				wireStageExitPortal(stageDef, stageModel)
			end

			local templateId = stageDef.GetActiveTemplateId(stageModel)
			local isEventRoom = if stageDef.IsActiveEventChamber then stageDef.IsActiveEventChamber(stageModel) else false
			local zoneInfo = stageDef.GetActiveZoneBounds(stageModel, isEventRoom)
			CombatUtil.SetArenaBounds({
				Shape = zoneInfo.Shape,
				Center = zoneInfo.Center,
				Radius = zoneInfo.Radius,
				HalfSizeX = zoneInfo.HalfSizeX,
				HalfSizeZ = zoneInfo.HalfSizeZ,
			})
			stageDef.ApplyZoneLighting(templateId)

			if not isBossRoom and stageDef.PickBranchOffers and stageDef.SetupBranchDoors then
				local isBeforeBoss = (roundNum >= bossRound - 1)
				local offers = stageDef.PickBranchOffers(
					roundNum,
					narutoArcState.VisitedTemplates,
					buildCandidateSlotsForRun(),
					isBeforeBoss
				)
				narutoArcState.CurrentDoorOffers = offers
				-- En combate las puertas aparecen ya con carteles pero SELLADAS hasta despejar; en evento vacío nacen ABIERTAS.
				stageDef.SetupBranchDoors(stageModel, offers, not isEventRoom, true)
				wireActiveBranchDoors(stageDef, stageModel)
			else
				narutoArcState.CurrentDoorOffers = {}
				local portalUnlocked = isBossRoom
					and narutoArcState.BossDefeated[stageDef.Id] == true
					and arePreChambersCleared(stageDef.Id)
				stageDef.SetExitPortalActive(stageModel, portalUnlocked, true)
				wireStageExitPortal(stageDef, stageModel)
			end

			local stagePrefix = string.format("[%d/%d] %s — ", stageDef.Order, NarutoArcRegistry.GetStageCount(), stageDef.DisplayName)
			local stepText = if isBossRoom
				then zoneInfo.Name
				else string.format("Antesala %d/%d · %s", roundNum, bossRound - 1, zoneInfo.Name)
			runState.ZoneId = templateId
			runState.ZoneName = stagePrefix .. stepText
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

		if roundNum > 1 then
			local prevZoneId = stageDef.GetZoneIdForRound(roundNum - 1)
			stageDef.SetZoneGatesLocked(stageModel, prevZoneId, false, false)
		end

		local zoneId = stageDef.GetZoneIdForRound(roundNum)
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

local MIN_ENEMY_SAFE_SPAWN_DIST = 30

local function isFarEnoughFromPlayersAndEntry(pos: Vector3, entryPos: Vector3, minDist: number): boolean
	local dEntry = Vector3.new(pos.X - entryPos.X, 0, pos.Z - entryPos.Z).Magnitude
	if dEntry < minDist then
		return false
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local st = playerStates[p]
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if st and st.InRun and root then
			local dPlayer = Vector3.new(pos.X - root.Position.X, 0, pos.Z - root.Position.Z).Magnitude
			if dPlayer < minDist then
				return false
			end
		end
	end
	return true
end

local function getEnemySpawnPosForRound(roundNum: number): Vector3
	local entryPos = getActiveZoneEntryPos(roundNum)
	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		local spawns = stageDef.GetZoneEnemySpawns(stageModel, zoneId)
		local safeSpawns: { Vector3 } = {}
		local farthestSpawn: Vector3? = nil
		local farthestDist = -1

		for _, s in ipairs(spawns) do
			local d = Vector3.new(s.X - entryPos.X, 0, s.Z - entryPos.Z).Magnitude
			if d > farthestDist then
				farthestDist = d
				farthestSpawn = s
			end
			if isFarEnoughFromPlayersAndEntry(s, entryPos, MIN_ENEMY_SAFE_SPAWN_DIST) then
				table.insert(safeSpawns, s)
			end
		end

		local pool = if #safeSpawns > 0 then safeSpawns else spawns
		local chosen = if #safeSpawns > 0 then pool[math.random(1, #pool)] else (farthestSpawn or pool[1])
		local jitter = Vector3.new(math.random(-3, 3), 0, math.random(-3, 3))
		local clamped = CombatUtil.ClampToArena(chosen + jitter, 5)
		-- Si la sala es pequeña y sigue demasiado cerca, empujar el spawn lejos de la entrada
		local flat = Vector3.new(clamped.X - entryPos.X, 0, clamped.Z - entryPos.Z)
		if flat.Magnitude < MIN_ENEMY_SAFE_SPAWN_DIST and flat.Magnitude > 0.01 then
			local pushed = entryPos + flat.Unit * MIN_ENEMY_SAFE_SPAWN_DIST
			clamped = CombatUtil.ClampToArena(Vector3.new(pushed.X, clamped.Y, pushed.Z), 5)
		end
		return clamped
	end

	for _ = 1, 14 do
		local candidate = getRandomArenaSpawnPos()
		if isFarEnoughFromPlayersAndEntry(candidate, entryPos, MIN_ENEMY_SAFE_SPAWN_DIST) then
			return candidate
		end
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
	player:SetAttribute("ItemMaxManaBonus", nil)
	player:SetAttribute("ItemManaRegenBonus", nil)
	player:SetAttribute("ItemHealthRegenFlat", nil)
	zeroRunItemStats(st)
	ShopNpcService.ClearPlayer(player)
	local char = player.Character
	if char then
		char:SetAttribute("ItemDodgeChance", nil)
		char:SetAttribute("InvulnerableUntil", nil)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:SetAttribute("ExtraLives", 0)
			hum:SetAttribute("ShieldHP", 0)
			hum:SetAttribute("MaxShieldHP", 0)
		end
	end
	CombatService.CleanupPlayer(player)
end

local startRound: (roundNum: number, directBoss: (boolean | string)?) -> ()

local function resetRunGlobalState()
	EnemyService.ClearAll()
	ShopNpcService.Despawn()
	CombatUtil.ResetArenaBounds()
	BlackCloverArena.Deactivate()
	MapBuilder.SetupLighting()
	resetNarutoArcProgress()
	runState.Active = false
	runState.Phase = "Lobby"
	runState.Round = 0
	runState.ZoneId = ""
	runState.ZoneName = ""
	runState.RoomName = ""
	runState.RoomTimeRemaining = 0
	runState.RoomTimeLimit = 0
	runState.TimedOut = false
	runState.LivesLostInRoom = 0
	runState.ActiveMission = nil
	runState.LastMastery = nil
	table.clear(runState.UsedBossIds)
	runState.ActiveZone = nil
	runState.BossHealth = 0
	runState.BossMaxHealth = 0
	runState.BossName = ""
	runState.IsFinalBoss = false
	if activeRunPartyId then
		PartyService.SetPartyInRun(activeRunPartyId, false)
		activeRunPartyId = nil
	end
	setNextPortalEnabled(false)
	mapRefs.RiftPrompt.ObjectText = "Grieta Dimensional"
end

local function reviveDownedPlayer(target: Player, message: string)
	local pst = playerStates[target]
	if not pst or not pst.InRun or not pst.Downed then
		return
	end
	pst.Downed = false
	pst.ExtraLives = 0
	target:SetAttribute("IsDowned", false)
	applyPlayerCharacterStats(target, false)
	local char = target.Character
	if char then
		char:SetAttribute("InvulnerableUntil", os.clock() + RoguelikeConfig.Lives.RespawnInvulnerabilitySeconds)
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum:SetAttribute("ExtraLives", 0)
			hum.Health = math.max(1, math.floor(hum.MaxHealth * RoguelikeConfig.Lives.RespawnHealthRatio + 0.5))
		end
	end
	teleportPlayer(target, getActiveZoneEntryPos(math.max(1, runState.Round)))
	pushState(target, { BannerMessage = message })
end

local function endRunDefeat(player: Player, leaving: boolean?)
	local st = getOrCreateState(player)
	local lostGold = st.RunGold
	local reachedRound = runState.Round
	local arcLabel = runState.ArcDisplayName
	local diffLabel = runState.DifficultyDisplayName
	local totalRounds = runState.TotalRounds

	-- Verificar si queda algún OTRO jugador vivo en la run (modo espectador / rescate co-op)
	local anyOtherAlive = false
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player then
			local pst = playerStates[p]
			if pst and pst.InRun and not pst.Downed then
				anyOtherAlive = true
				break
			end
		end
	end

	if not leaving and anyOtherAlive then
		st.Downed = true
		player:SetAttribute("IsDowned", true)
		CombatService.CleanupPlayer(player)
		pushState(player, {
			BannerMessage = "Caíste sin vidas. Esperando rescate en Tienda o victoria contra Minijefe.",
		})
		broadcastState()
		return
	end

	if not leaving then
		if reachedRound > st.BestRound then
			st.BestRound = reachedRound
			ProgressionService.UpdateBestRound(player, reachedRound)
		end
		ProgressionService.SaveProfile(player)
	end

	local earned = st.RunFragmentsEarned
	resetPlayerRunState(player)
	player:SetAttribute("IsDowned", false)

	if not anyOtherAlive then
		-- Limpiar también a los aliados que seguían esperando rescate en modo espectador
		for _, other in ipairs(Players:GetPlayers()) do
			local ost = playerStates[other]
			if other ~= player and ost and ost.InRun then
				local oLostGold = ost.RunGold
				local oEarned = ost.RunFragmentsEarned
				if reachedRound > ost.BestRound then
					ost.BestRound = reachedRound
					ProgressionService.UpdateBestRound(other, reachedRound)
				end
				ProgressionService.SaveProfile(other)
				resetPlayerRunState(other)
				other:SetAttribute("IsDowned", false)
				applyPlayerCharacterStats(other, true)
				teleportPlayer(other, Config.Game.LobbyPosition + Vector3.new(0, 0, 10))
				pushState(other, {
					DefeatNotice = {
						Victory = false,
						ReachedRound = reachedRound,
						TotalRounds = totalRounds,
						LostGold = oLostGold,
						FragmentsEarned = oEarned,
						FragmentsKept = ost.Fragments,
						BestRound = ost.BestRound,
						ArcDisplayName = arcLabel,
						DifficultyDisplayName = diffLabel,
					},
				})
			end
		end
		resetRunGlobalState()
	end

	if leaving then return end
	pushState(player, {
		DefeatNotice = {
			Victory = false,
			ReachedRound = reachedRound,
			TotalRounds = totalRounds,
			LostGold = lostGold,
			FragmentsEarned = earned,
			FragmentsKept = st.Fragments,
			BestRound = st.BestRound,
			ArcDisplayName = arcLabel,
			DifficultyDisplayName = diffLabel,
		},
	})
end

local function completeRunVictory()
	local finalRound = runState.Round
	local totalRounds = runState.TotalRounds
	local arcLabel = runState.ArcDisplayName
	local diffLabel = runState.DifficultyDisplayName
	local diff = RoguelikeConfig.GetDifficulty(runState.DifficultyId)
	local victoryFragments = math.floor(Config.Rounds.BossEnemy.FragmentReward * 2 * diff.FragmentRewardMult + 0.5)
	resetRunGlobalState()

	for _, player in ipairs(Players:GetPlayers()) do
		local st = getOrCreateState(player)
		if st.InRun then
			awardFragments(player, victoryFragments)
			if finalRound > st.BestRound then
				st.BestRound = finalRound
				ProgressionService.UpdateBestRound(player, finalRound)
			end
			local earned = st.RunFragmentsEarned
			ProgressionService.SaveProfile(player)
			resetPlayerRunState(player)
			player:SetAttribute("IsDowned", false)
			applyPlayerCharacterStats(player, true)
			teleportPlayer(player, Config.Game.LobbyPosition + Vector3.new(0, 0, 10))
			pushState(player, {
				DefeatNotice = {
					Victory = true,
					ReachedRound = finalRound,
					TotalRounds = totalRounds,
					LostGold = 0,
					FragmentsEarned = earned,
					FragmentsKept = st.Fragments,
					BestRound = st.BestRound,
					ArcDisplayName = arcLabel,
					DifficultyDisplayName = diffLabel,
				},
			})
		end
	end
end

local function countActiveRunPlayers(): number
	local count = 0
	for _, p in ipairs(Players:GetPlayers()) do
		if isInRun(p) then
			count += 1
		end
	end
	return math.max(1, count)
end

-- Calcula el rango de Dominio (C/B/A/S), evalúa la misión secundaria y entrega recompensas
local function computeAndGrantRoomMastery(roundNum: number, wasBoss: boolean): MasterySnapshot
	local roomDef = RoguelikeConfig.GetRoom(roundNum)
	local diff = RoguelikeConfig.GetDifficulty(runState.DifficultyId)
	local timeRemaining = math.max(0, runState.RoomTimeRemaining)
	local elapsed = math.max(0, runState.RoomTimeLimit - timeRemaining)

	local missionCompleted = false
	local missionGold = 0
	local missionFragments = 0
	if runState.ActiveMission then
		local m = runState.ActiveMission
		if m.Type == "SpeedClear" then
			if elapsed <= m.Target then
				m.Progress = math.floor(elapsed)
				m.Completed = true
			end
		elseif m.Type == "EliminateElites" then
			if m.Progress >= m.Target then
				m.Completed = true
			end
		end
		if m.Completed then
			missionCompleted = true
			missionGold = m.GoldReward
			missionFragments = m.FragmentReward
		end
	end

	local points = 0
	local targetPoints = if roomDef then roomDef.TargetMasteryPoints else 1000
	if wasBoss then
		local bs = RoguelikeConfig.Mastery.BossScoring
		points = bs.ClearRoomPoints + math.floor(timeRemaining * bs.PointsPerRemainingSecond)
		if runState.LivesLostInRoom == 0 then
			points += bs.NoDeathBonus
		else
			points -= runState.LivesLostInRoom * bs.LifeLostPenalty
		end
		if elapsed <= 90 then
			points += bs.FastPhaseBreakBonus
		end
	else
		local cs = RoguelikeConfig.Mastery.CombatScoring
		points = cs.ClearRoomPoints + math.floor(timeRemaining * cs.PointsPerRemainingSecond)
		if runState.LivesLostInRoom == 0 then
			points += cs.NoDeathBonus
		else
			points -= runState.LivesLostInRoom * cs.LifeLostPenalty
		end
		if missionCompleted then
			points += cs.SideMissionBonus
		end
	end
	points = math.max(0, points)

	local capAtB = runState.TimedOut and diff.TimeoutPenalty == "FrenzyNoHighRank"
	local rank = RoguelikeConfig.CalculateMasteryRank(points, targetPoints, capAtB)
	local goldReward = RoguelikeConfig.CalculateRoomGoldReward(roundNum, rank, missionCompleted) + missionGold
	local baseFragBonus = RoguelikeConfig.Mastery.FragmentBonusByRank[rank] or 0
	local fragReward = math.floor((baseFragBonus + missionFragments) * diff.FragmentRewardMult + 0.5)

	local isNonLinear = isActiveArcNonLinear()
	local bossRound = getActiveFinalBossRound()

	local roomScale = 1 + (roundNum - 1) * Config.Hero.XpRoomScale
	local clearXp = math.floor(Config.Hero.XpPerRoomClear * roomScale)
	local minLevel = if isNonLinear
		then math.clamp(math.floor(1 + roundNum * 1.15), 1, Config.Hero.MaxLevel)
		elseif activeUniverse.Id == "Naruto"
		then math.clamp(math.floor(1 + roundNum * 1.1), 1, Config.Hero.MaxLevel)
		else Config.Hero.MinLevelAfterRoom[roundNum]

	for _, player in ipairs(Players:GetPlayers()) do
		local st = getOrCreateState(player)
		if st.InRun then
			if roundNum > st.BestRound then
				st.BestRound = roundNum
				ProgressionService.UpdateBestRound(player, roundNum)
			end
			if goldReward > 0 and not st.Downed then
				grantRunGold(player, goldReward)
			end
			if fragReward > 0 then
				awardFragments(player, fragReward)
			end
			st.ActiveRoomDamageBonus = 0
			st.ActiveRoomAttackSpeedBonus = 0
			if not st.Downed then
				local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
				if hum then
					hum:SetAttribute("ShieldHP", 0)
					hum:SetAttribute("MaxShieldHP", 0)
				end
				CombatService.ResetKit(player, false)
				grantRunXp(player, clearXp)
				if minLevel then
					HeroRuntime.EnsureMinLevel(player, minLevel)
				end
			end
		end
	end

	local snapshot: MasterySnapshot = {
		Room = roundNum,
		Rank = rank,
		Points = points,
		TargetPoints = targetPoints,
		GoldBonus = goldReward,
		FragmentBonus = fragReward,
	}
	runState.LastMastery = snapshot
	return snapshot
end

-- Cierra una sala de combate o minijefe y abre el portal de salida hacia la siguiente sala
local function completeCombatOrBossRoom(roundNum: number, wasBoss: boolean)
	if not runState.Active or runState.Round ~= roundNum then
		return
	end
	if runState.Phase == "RoomCleared" then
		return
	end
	runState.BossHealth = 0
	runState.Phase = "RoomCleared"
	runState.IsFinalBoss = false

	local isNonLinear = isActiveArcNonLinear()
	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		local cleared = narutoArcState.ChambersCleared[stageDef.Id]
		if not cleared then
			cleared = {}
			narutoArcState.ChambersCleared[stageDef.Id] = cleared
		end
		if isNonLinear then
			cleared[roundNum] = true
			if stageDef.SetBranchDoorsLocked then
				stageDef.SetBranchDoorsLocked(stageModel, false, false)
			end
			if stageDef.GetActiveZoneBounds then
				local updatedBounds = stageDef.GetActiveZoneBounds(stageModel, true)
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
		else
			local zoneId = stageDef.GetZoneIdForRound(roundNum)
			stageDef.SetZoneGatesLocked(stageModel, zoneId, roundNum > 1, false)
			runState.ActiveZone = stageDef.GetZoneBounds(zoneId, true)
			if roundNum < activeUniverse.FinalBossRound then
				cleared[roundNum] = true
			end
		end
	end

	local mastery = computeAndGrantRoomMastery(roundNum, wasBoss)
	if wasBoss and RoguelikeConfig.Lives.CoopAutoReviveOnMiniBossClear then
		for _, p in ipairs(Players:GetPlayers()) do
			local pst = playerStates[p]
			if pst and pst.InRun and pst.Downed then
				reviveDownedPlayer(p, "¡Fuiste revivido al derrotar al Minijefe!")
			end
		end
	end
	setNextPortalEnabled(not isNonLinear)

	local nextRoomDef = RoguelikeConfig.GetRoom(roundNum + 1)
	local nextHint = if nextRoomDef then nextRoomDef.Name else string.format("Sala %d", roundNum + 1)
	local missionSuffix = if runState.ActiveMission and runState.ActiveMission.Completed
		then " · ¡Misión cumplida!"
		else ""
	local actionHint = if isNonLinear
		then "Elige una puerta abierta para mejorar tu habilidad"
		else ("Cruza el portal → " .. nextHint)
	broadcastState({
		BannerMessage = string.format(
			"¡SALA %d SUPERADA! Rango %s (+%d Oro, +%d Frag.)%s · %s",
			roundNum,
			mastery.Rank,
			mastery.GoldBonus,
			mastery.FragmentBonus,
			missionSuffix,
			actionHint
		),
	})
end

-- Despliega el NPC Mercader Dimensional en una sala de tienda (Salas 3, 6 y 9)
local function enterShopRoom(roundNum: number, roomDef: RoguelikeConfig.RoomDef)
	runState.Phase = "Shop"
	runState.RoomType = "Shop"
	runState.RoomName = roomDef.Name
	runState.IsFinalBoss = false
	runState.BossHealth = 0
	runState.BossMaxHealth = 0
	runState.EnemiesToKill = 0
	runState.EnemiesKilled = 0

	if activeUniverse.Id == "Naruto" then
		local stageDef, stageModel = ensureActiveArcStage()
		local zoneId = stageDef.GetZoneIdForRound(roundNum)
		stageDef.SetZoneGatesLocked(stageModel, zoneId, roundNum > 1, false)
		runState.ActiveZone = stageDef.GetZoneBounds(zoneId, true)
		if roundNum < activeUniverse.FinalBossRound then
			local cleared = narutoArcState.ChambersCleared[stageDef.Id]
			if not cleared then
				cleared = {}
				narutoArcState.ChambersCleared[stageDef.Id] = cleared
			end
			cleared[roundNum] = true
		end
	end

	setNextPortalEnabled(true)
	local shopTier = roomDef.ShopTier or 1
	ShopNpcService.BeginPhase(roundNum, shopTier)

	local merchantPos: Vector3
	local lookPos: Vector3
	if activeUniverse.Id == "Naruto" and runState.ActiveZone then
		lookPos = runState.ActiveZone.Center
		merchantPos = CombatUtil.ClampToArena(lookPos + Vector3.new(10, 0, 0), 8)
	else
		lookPos = Config.Game.ArenaCenter + Vector3.new(0, -6, 0)
		merchantPos = Config.Game.ArenaCenter + Vector3.new(14, -6, -18)
	end

	ShopNpcService.Spawn(merchantPos, lookPos, function(interactingPlayer: Player)
		local pst = getOrCreateState(interactingPlayer)
		if not pst.InRun or runState.Phase ~= "Shop" then
			return
		end
		local heroState = HeroRuntime.Get(interactingPlayer)
		local ownedAugs = if heroState then heroState.Augments else {}
		local offer = ShopNpcService.GetOrCreateOffer(
			interactingPlayer,
			pst.CharacterId,
			pst.EquippedItems,
			ownedAugs,
			pst.ExtraLives,
			pst.ExtraLivesBoughtRun,
			countDownedAllies(interactingPlayer)
		)
		pushState(interactingPlayer)
		openMerchantShopRemote:FireClient(interactingPlayer, offer)
	end)

	local nextRoomDef = RoguelikeConfig.GetRoom(roundNum + 1)
	local nextHint = if nextRoomDef then nextRoomDef.Name else "siguiente sala"
	broadcastState({
		BannerMessage = string.format("%s — Habla con el Mercader [E] o cruza el portal → %s", roomDef.Name, nextHint),
	})
end

-- Temporizador por sala de combate/jefe con penalización de dificultad al llegar a 0
local function startRoomTimer(roundNum: number)
	local diff = RoguelikeConfig.GetDifficulty(runState.DifficultyId)
	task.spawn(function()
		while runState.Active and runState.Round == roundNum and (runState.Phase == "Combat" or runState.Phase == "Boss") do
			task.wait(1)
			if not runState.Active or runState.Round ~= roundNum or (runState.Phase ~= "Combat" and runState.Phase ~= "Boss") then
				break
			end
			if runState.RoomTimeRemaining > 0 then
				runState.RoomTimeRemaining = math.max(0, runState.RoomTimeRemaining - 1)
				if runState.RoomTimeRemaining == 0 and not runState.TimedOut then
					runState.TimedOut = true
					for _, enemy in ipairs(EnemyService.GetActiveEnemies()) do
						enemy:SetAttribute("TimedOutFrenzy", diff.TimeoutFrenzyMult)
					end
					if diff.TimeoutPenalty == "LoseLifeAndDrain" then
						for _, player in ipairs(Players:GetPlayers()) do
							if isInRun(player) and player.Character then
								local hum = player.Character:FindFirstChildOfClass("Humanoid")
								if hum and hum.Health > 0 then
									CombatUtil.ApplyEnemyDamage(hum, hum.MaxHealth + 10, "Special")
								end
							end
						end
					end
					broadcastState({ BannerMessage = "¡TIEMPO AGOTADO! Penalización dimensional activa." })
				elseif runState.RoomTimeRemaining % 5 == 0 or runState.RoomTimeRemaining <= 15 then
					broadcastState()
				end
			elseif runState.TimedOut and diff.TimeoutDrainPercentPerSec > 0 then
				for _, player in ipairs(Players:GetPlayers()) do
					if isInRun(player) and player.Character then
						local hum = player.Character:FindFirstChildOfClass("Humanoid")
						if hum and hum.Health > 0 then
							CombatUtil.ApplyEnemyDamage(hum, hum.MaxHealth * diff.TimeoutDrainPercentPerSec, "Special")
						end
					end
				end
			end
		end
	end)
end

-- Pool aleatorio de jefes del arco (evita repetir jefes dentro de la misma run y valida assets)
local function pickRandomBossId(): string
	local arcDef = resolveArc(activeUniverse, runState.ArcId)
	local rawPool: { string } = if arcDef and arcDef.BossPool and #arcDef.BossPool > 0
		then arcDef.BossPool
		else { "Megicula", "BossReloj", "Vorak", "Vael" }

	local validPool: { string } = {}
	for _, id in ipairs(rawPool) do
		if id == "BossReloj" and not ServerStorage:FindFirstChild("BossRelojAsset") then
			continue
		end
		table.insert(validPool, id)
	end
	if #validPool == 0 then
		return "Megicula"
	end

	local unused: { string } = {}
	for _, id in ipairs(validPool) do
		if not runState.UsedBossIds[id] then
			table.insert(unused, id)
		end
	end
	if #unused == 0 then
		table.clear(runState.UsedBossIds)
		unused = validPool
	end

	local picked = unused[math.random(1, #unused)]
	runState.UsedBossIds[picked] = true
	return picked
end

local function scaleBossHealth(model: Model, mult: number)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not hum or mult <= 0 then
		return
	end
	local newMax = math.max(100, math.floor(hum.MaxHealth * mult + 0.5))
	hum.MaxHealth = newMax
	hum.Health = newMax
end

local function spawnBossById(bossId: string, roundNum: number, isFinal: boolean)
	runState.Phase = "Boss"
	runState.RoomType = if isFinal then "FinalBoss" else "MiniBoss"
	runState.IsFinalBoss = isFinal
	runState.EnemiesToKill = 1
	runState.EnemiesKilled = 0

	local diff = RoguelikeConfig.GetDifficulty(runState.DifficultyId)
	local roleScale = if isFinal then 1.35 elseif roundNum >= 8 then 1.0 else 0.75
	local healthMult = diff.EnemyHealthMult * roleScale

	local bossPos = if activeUniverse.Id == "Naruto"
		then (function()
			local stageDef, stageModel = ensureActiveArcStage()
			return stageDef.GetBossSpawn(stageModel, stageDef.GetZoneIdForRound(roundNum))
		end)()
		else Config.Game.ArenaCenter + Vector3.new(0, 0, -24)
	local centerPos = Config.Game.ArenaCenter

	local function handleBossDefeated(goldReward: number, fragmentReward: number, xpReward: number?)
		if not runState.Active or runState.Round ~= roundNum or runState.Phase ~= "Boss" then
			return
		end
		runState.EnemiesKilled = 1
		runState.BossHealth = 0
		if activeUniverse.Id == "Naruto" then
			local stageDef = getActiveArcStageDef()
			narutoArcState.BossDefeated[stageDef.Id] = true
			if stageDef.NextStageId == nil then
				computeAndGrantRoomMastery(roundNum, true)
				completeRunVictory()
			else
				local roomScale = 1 + (roundNum - 1) * Config.Hero.XpRoomScale
				local bossXp = xpReward or math.floor(Config.Hero.XpPerBossKill * roomScale)
				for _, p in ipairs(Players:GetPlayers()) do
					if isInRun(p) then
						if goldReward > 0 then
							grantRunGold(p, goldReward)
						end
						if fragmentReward > 0 then
							awardFragments(p, math.floor(fragmentReward * diff.FragmentRewardMult + 0.5))
						end
						grantRunXp(p, bossXp)
					end
				end
				NarutoArcRegistry.NotifyBossDefeated(stageDef.Id)
				completeCombatOrBossRoom(roundNum, true)
				local nextDef = NarutoArcRegistry.GetStage(stageDef.NextStageId)
				local nextName = if nextDef then nextDef.DisplayName else "siguiente escenario"
				broadcastState({
					BannerMessage = string.format("¡%s derrotado! Portal abierto hacia %s.", stageDef.BossLabel, nextName),
				})
			end
			return
		end
		if isFinal then
			computeAndGrantRoomMastery(roundNum, true)
			completeRunVictory()
		else
			local roomScale = 1 + (roundNum - 1) * Config.Hero.XpRoomScale
			local bossXp = xpReward or math.floor(Config.Hero.XpPerBossKill * roomScale)
			for _, p in ipairs(Players:GetPlayers()) do
				if isInRun(p) then
					local st = getOrCreateState(p)
					if goldReward > 0 then
						grantRunGold(p, goldReward)
					end
					if fragmentReward > 0 then
						awardFragments(p, math.floor(fragmentReward * diff.FragmentRewardMult + 0.5))
					end
					grantRunXp(p, bossXp)
				end
			end
			completeCombatOrBossRoom(roundNum, true)
		end
	end

	local bossModel: Model
	local displayName = bossId

	if bossId == ZabuzaConfig.Model then
		displayName = ZabuzaConfig.DisplayName
		bossModel = assert(EnemyService.SpawnByArchetype(ZabuzaConfig.Id, roundNum, bossPos, function()
			handleBossDefeated(ZabuzaConfig.GoldReward, ZabuzaConfig.FragmentReward)
		end))
		local phaseConn: RBXScriptConnection? = nil
		phaseConn = bossModel:GetAttributeChangedSignal("ZabuzaPhase2"):Connect(function()
			if bossModel:GetAttribute("ZabuzaPhase2") == true then
				broadcastState({
					BannerMessage = "¡FASE 2! Zabuza desata la Niebla Oculta (Kirigakure no Jutsu)",
				})
				if phaseConn then
					phaseConn:Disconnect()
					phaseConn = nil
				end
			end
		end)
		local zHum = bossModel:FindFirstChildOfClass("Humanoid")
		if zHum then
			zHum.Died:Connect(function()
				if phaseConn then
					phaseConn:Disconnect()
					phaseConn = nil
				end
			end)
		end
	elseif bossId == "Vetto" then
		displayName = VettoConfig.DisplayName
		bossModel = EnemyService.SpawnVettoMiniBoss(bossPos, isInRun, function()
			local rewards = VettoConfig.Rewards
			handleBossDefeated(rewards.Gold, rewards.Fragments, rewards.Xp)
		end)
	elseif bossId == "Sukuna" then
		displayName = "Sukuna · Rey de las Maldiciones"
		bossModel = EnemyService.SpawnSukuna(bossPos, function()
			handleBossDefeated(250, Config.Rounds.BossEnemy.FragmentReward)
		end)
		require(script.Parent.Enemies.Sukuna.SukunaService).Start(bossModel, isInRun)
	elseif bossId == "DemonioBlanco" then
		displayName = "Demonio blanco"
		bossModel = EnemyService.SpawnDemonioBlanco(centerPos - Vector3.new(0, 6, 12), function()
			handleBossDefeated(Config.Rounds.BossEnemy.GoldReward, Config.Rounds.BossEnemy.FragmentReward)
		end)
	elseif bossId == "Vorak" then
		displayName = VorakConfig.Identity.DisplayName
		bossModel = EnemyService.SpawnVorakBoss(
			bossPos,
			function(player: Player, rewards: { Gold: number, Fragments: number, Xp: number })
				local st = getOrCreateState(player)
				if st.InRun then
					grantRunGold(player, rewards.Gold)
					awardFragments(player, math.floor(rewards.Fragments * diff.FragmentRewardMult + 0.5))
				end
			end,
			function(_, _)
				handleBossDefeated(Config.Rounds.BossEnemy.GoldReward, Config.Rounds.BossEnemy.FragmentReward)
			end
		)
	elseif bossId == "Vael" then
		displayName = VaelConfig.BossName
		bossModel = EnemyService.SpawnVaelBoss(
			bossPos,
			function(player: Player, rewards: { Gold: number, Fragments: number, Xp: number })
				local st = getOrCreateState(player)
				if st.InRun then
					grantRunGold(player, rewards.Gold)
					awardFragments(player, math.floor(rewards.Fragments * diff.FragmentRewardMult + 0.5))
				end
			end,
			function(_, _)
				handleBossDefeated(Config.Rounds.BossEnemy.GoldReward, Config.Rounds.BossEnemy.FragmentReward)
			end
		)
	elseif bossId == "BossReloj" then
		displayName = "Jefe del Reloj"
		local floorPosition = Config.Game.ArenaCenter - Vector3.new(0, 6, 12)
		bossModel = EnemyService.SpawnBossReloj(floorPosition, function()
			handleBossDefeated(Config.Rounds.BossEnemy.GoldReward, Config.Rounds.BossEnemy.FragmentReward)
		end, isInRun, function(position)
			for _, member in ipairs(Players:GetPlayers()) do
				if isInRun(member) then
					abilityEffectRemote:FireClient(member, "BossRelojDeath", { Position = position })
				end
			end
		end)
	elseif bossId == "Megicula" then
		local settings = require(script.Parent.Enemies.Megicula.Settings)
		displayName = "Megicula · Reina de las Maldiciones"
		bossModel = EnemyService.SpawnMegicula(centerPos + Vector3.new(0, 8, -12), centerPos)
		local megHum = bossModel:FindFirstChildOfClass("Humanoid")
		if megHum then
			megHum.Died:Once(function()
				handleBossDefeated(settings.Gold, settings.Fragments)
			end)
		end
	elseif Enemies[bossId] then
		local archDef = Enemies[bossId]
		displayName = archDef.Name
		local spawned = EnemyService.SpawnByArchetype(bossId, roundNum, bossPos, function(_, _)
			handleBossDefeated(archDef.GoldReward, archDef.FragmentReward)
		end)
		if not spawned then
			warn("[GameServer] No se pudo spawnear el jefe de arquetipo: " .. tostring(bossId))
			return
		end
		bossModel = spawned
	else
		local demonVariant, demonPhase, demonDamageCycle = chooseMidRankDemon(roundNum, true)
		displayName = string.format("Demonio %s — Fase %d", if demonVariant == "Archer" then "Arquero" else "Cuerpo a Cuerpo", demonPhase)
		bossModel = EnemyService.SpawnMidRankDemon(demonVariant, demonPhase, bossPos, demonDamageCycle, function(enemyModel, _)
			local reward = (enemyModel:GetAttribute("GoldReward") :: number?) or Config.Rounds.BossEnemy.GoldReward
			handleBossDefeated(reward, Config.Rounds.BossEnemy.FragmentReward)
		end, isInRun)
	end

	scaleBossHealth(bossModel, healthMult)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		local prefix = if isFinal then "JEFE FINAL: " else string.format("MINIJEFE (Sala %d): ", roundNum)
		runState.BossName = prefix .. displayName
		runState.BossMaxHealth = hum.MaxHealth
		runState.BossHealth = hum.Health
		local changed = hum.HealthChanged:Connect(function(hp)
			if not runState.Active or runState.Round ~= roundNum then
				return
			end
			runState.BossHealth = math.max(0, math.ceil(hp))
			broadcastState()
		end)
		hum.Died:Once(function()
			changed:Disconnect()
		end)
	end

	local arcSuffix = if runState.ArcDisplayName ~= "" then (" · " .. runState.ArcDisplayName) else ""
	broadcastState({
		BannerMessage = if isFinal
			then string.format("¡SALA %d — JEFE FINAL%s! %s", roundNum, arcSuffix, displayName)
			else string.format("¡SALA %d — MINIJEFE%s! %s", roundNum, arcSuffix, displayName),
	})
end

-- Construye la definición de sala dependiendo del universo activo (BlackClover=10, JJK/DB=5, Naruto=5 cámaras x 9 etapas)
local function getRoomDefinitionForUniverse(roundNum: number): RoguelikeConfig.RoomDef?
	local total = getTotalRounds()
	if total == RoguelikeConfig.TotalRooms then
		return RoguelikeConfig.GetRoom(roundNum) or RoguelikeConfig.GetRoom(1)
	end
	if activeUniverse.Id == "Naruto" then
		local stageDef = getActiveArcStageDef()
		if roundNum >= activeUniverse.FinalBossRound then
			local isStageMainBoss = stageDef.BossKind == "Boss"
			return {
				Index = roundNum,
				Type = if isStageMainBoss then "FinalBoss" else "MiniBoss",
				Name = stageDef.BossArenaLabel,
				ShopTier = nil,
				GuaranteedElites = 0,
				SideMissionEligible = false,
				TimeLimitSeconds = 180,
				TargetMasteryPoints = 1400 + stageDef.Order * 100,
			}
		end
		return {
			Index = roundNum,
			Type = "Combat",
			Name = string.format("%s · Cámara %d", stageDef.DisplayName, roundNum),
			ShopTier = nil,
			GuaranteedElites = if roundNum >= 3 then math.min(2, 1 + math.floor(stageDef.Order / 4)) else 0,
			SideMissionEligible = (roundNum >= 2),
			TimeLimitSeconds = 110,
			TargetMasteryPoints = 900 + stageDef.Order * 80,
		}
	end
	if roundNum >= activeUniverse.FinalBossRound then
		return {
			Index = roundNum,
			Type = "FinalBoss",
			Name = string.format("%s — Jefe Final", activeUniverse.DisplayName),
			ShopTier = nil,
			GuaranteedElites = 0,
			SideMissionEligible = false,
			TimeLimitSeconds = 180,
			TargetMasteryPoints = 1600,
		}
	end
	if isMiniBossRound(roundNum) then
		return {
			Index = roundNum,
			Type = "MiniBoss",
			Name = string.format("%s — Minijefe (Sala %d)", activeUniverse.DisplayName, roundNum),
			ShopTier = nil,
			GuaranteedElites = 0,
			SideMissionEligible = false,
			TimeLimitSeconds = 160,
			TargetMasteryPoints = 1300,
		}
	end
	return {
		Index = roundNum,
		Type = "Combat",
		Name = string.format("%s — Sala %d", activeUniverse.DisplayName, roundNum),
		ShopTier = nil,
		GuaranteedElites = if roundNum >= 3 then 1 else 0,
		SideMissionEligible = (roundNum >= 2),
		TimeLimitSeconds = 110,
		TargetMasteryPoints = 1000,
	}
end

startRound = function(roundNum: number, directBoss: (boolean | string)?)
	EnemyService.ClearAll()
	ShopNpcService.Despawn()
	local scriptedBoss: string? = if directBoss == true then "Vetto" elseif typeof(directBoss) == "string" then directBoss else nil
	local scriptedFinal = false
	if Config.DungeonPrototype.Enabled then
		if activeUniverse.Id == "JJK" and roundNum == 3 then
			scriptedBoss = "Sukuna"
			scriptedFinal = true
		elseif activeUniverse.Id == "BlackClover" then
			scriptedBoss = if roundNum == 3 then "Vetto" elseif roundNum == 4 then "Megicula" elseif roundNum == 5 then "DemonioBlanco" else nil
			scriptedFinal = roundNum == 5
		end
	end
	local roomDef = if scriptedBoss
		then (RoguelikeConfig.GetRoom(if scriptedFinal then RoguelikeConfig.TotalRooms else 4) or RoguelikeConfig.GetRoom(1))
		else getRoomDefinitionForUniverse(roundNum)
	if not roomDef then
		return
	end
	local diff = RoguelikeConfig.GetDifficulty(runState.DifficultyId)

	runState.Active = true
	runState.Round = roundNum
	runState.TotalRounds = getTotalRounds()
	runState.RoomType = roomDef.Type
	runState.RoomName = roomDef.Name
	runState.RoomTimeLimit = roomDef.TimeLimitSeconds
	runState.RoomTimeRemaining = roomDef.TimeLimitSeconds
	runState.TimedOut = false
	runState.LivesLostInRoom = 0
	runState.ActiveMission = nil
	runState.EnemiesKilled = 0
	runState.EnemiesSpawned = 0
	runState.BossHealth = 0
	runState.BossMaxHealth = 0
	runState.BossName = ""
	runState.PowerPicked = false

	-- Activar consumibles de siguiente sala (Píldora de Soldado) y escudos de inicio de sala
	for _, player in ipairs(Players:GetPlayers()) do
		local pst = playerStates[player]
		if pst and pst.InRun then
			pst.ActiveRoomDamageBonus = pst.PendingRoomDamageBonus
			pst.ActiveRoomAttackSpeedBonus = pst.PendingRoomAttackSpeedBonus
			pst.PendingRoomDamageBonus = 0
			pst.PendingRoomAttackSpeedBonus = 0
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				if pst.RoomShieldPercent > 0 then
					local shieldVal = math.floor(hum.MaxHealth * math.min(0.60, pst.RoomShieldPercent) + 0.5)
					hum:SetAttribute("MaxShieldHP", shieldVal)
					hum:SetAttribute("ShieldHP", shieldVal)
				else
					hum:SetAttribute("MaxShieldHP", 0)
					hum:SetAttribute("ShieldHP", 0)
				end
			end
		end
	end

	setNextPortalEnabled(false)
	activateZoneForRound(roundNum, activeUniverse.Id == "Naruto" and roundNum > 1)
	if activeUniverse.Id == "BlackClover" then
		BlackCloverArena.Activate()
	else
		BlackCloverArena.Deactivate()
	end

	-- 1. Salas de Tienda (3, 6 y 9)
	if roomDef.Type == "Shop" then
		enterShopRoom(roundNum, roomDef)
		return
	end

	-- 2. Salas de Minijefe (4 y 8) y Jefe Final (10)
	if roomDef.Type == "MiniBoss" or roomDef.Type == "FinalBoss" then
		local isFinal = roomDef.Type == "FinalBoss"
		if isFinal then
			for _, player in ipairs(Players:GetPlayers()) do
				local st = getOrCreateState(player)
				if st.InRun then
					HeroRuntime.EnsureMinLevel(player, Config.Hero.MaxLevel)
				end
			end
		end
		local bossId = scriptedBoss
		if not bossId then
			if activeUniverse.Id == "Naruto" then
				local stageDef = getActiveArcStageDef()
				bossId = NARUTO_STAGE_BOSSES[stageDef.Id] or "Naruto_Pain_Boss"
			elseif isFinal and activeUniverse.Id == "JJK" then
				bossId = "Sukuna"
			elseif activeUniverse.Id == "BlackClover" and roundNum == 4 then
				bossId = "Vetto"
			elseif isFinal and activeUniverse.Id == "BlackClover" then
				bossId = "DemonioBlanco"
			else
				bossId = pickRandomBossId()
			end
		end
		runState.UsedBossIds[bossId] = true
		spawnBossById(bossId, roundNum, isFinal)
		startRoomTimer(roundNum)
		return
	end

	-- 3. Salas de Combate Normal (1, 2, 5 y 7)
	runState.Phase = "Combat"
	runState.IsFinalBoss = false

	local activePlayers = countActiveRunPlayers()
	local scaled = RoguelikeConfig.GetScaledEnemyCounts(roundNum, activePlayers)
	runState.EnemiesToKill = if scaled then scaled.TotalPerPlayer else (Config.Rounds.EnemiesPerRoundBase + (roundNum - 1) * Config.Rounds.EnemiesPerRoundIncrement)

	-- Rollear misión secundaria opcional si la sala es elegible
	local eliteQuota = roomDef.GuaranteedElites
	if roomDef.SideMissionEligible and math.random() < diff.SideMissionChanceEarly then
		local rolled = MissionService.TryRollMissionForRound(roundNum, false)
		if rolled then
			runState.ActiveMission = {
				Id = rolled.MissionType,
				Title = rolled.Title,
				Description = rolled.Description,
				Type = rolled.MissionType,
				Progress = 0,
				Target = rolled.TargetProgress,
				Completed = false,
				GoldReward = rolled.RewardGold,
				FragmentReward = rolled.RewardFragments,
			}
			if rolled.MissionType == "EliminateElites" then
				eliteQuota = math.max(eliteQuota, rolled.TargetProgress)
			end
		end
	end

	local arcSuffix = if runState.ArcDisplayName ~= "" then (" · " .. runState.ArcDisplayName) else ""
	broadcastState({
		BannerMessage = string.format(
			"%s%s [%s] — ¡Derrota a %d enemigos!",
			roomDef.Name,
			arcSuffix,
			diff.DisplayName,
			runState.EnemiesToKill
		),
	})

	startRoomTimer(roundNum)

	-- Generador progresivo de enemigos comunes y élites
	task.spawn(function()
		local thisRound = roundNum
		local roomScale = 1 + (thisRound - 1) * Config.Hero.XpRoomScale
		local killXp = math.floor(Config.Hero.XpPerCommonKill * roomScale)
		local elitesSpawned = 0

		while runState.Active and runState.Round == thisRound and runState.Phase == "Combat" do
			if
				runState.EnemiesSpawned < runState.EnemiesToKill
				and #EnemyService.GetActiveEnemies() < RoguelikeConfig.MaxSimultaneousEnemies
			then
				runState.EnemiesSpawned += 1
				local spawnAsElite = elitesSpawned < eliteQuota
				if spawnAsElite then
					elitesSpawned += 1
				end
				local demonVariant, demonPhase, demonDamageCycle = chooseMidRankDemon(thisRound, spawnAsElite)
				local function onEnemyDied(deadModel: Model, _: boolean)
					if not runState.Active or runState.Round ~= thisRound then
						return
					end
					runState.EnemiesKilled += 1
					local isEliteDead = deadModel:GetAttribute("IsElite") == true
					if isEliteDead and runState.ActiveMission and runState.ActiveMission.Type == "EliminateElites" then
						runState.ActiveMission.Progress += 1
						if runState.ActiveMission.Progress >= runState.ActiveMission.Target then
							runState.ActiveMission.Completed = true
						end
					end
					local playerCount = math.max(1, countActiveRunPlayers())
					local rawGold = (deadModel:GetAttribute("GoldReward") :: number?) or Config.Rounds.CommonEnemy.GoldReward
					if isEliteDead then
						rawGold = math.floor(rawGold * 2)
					end
					local sharedGold = math.max(2, math.floor(rawGold / playerCount + 0.5))
					local sharedKillXp = math.max(6, math.floor(killXp / playerCount + 0.5))
					for _, p in ipairs(Players:GetPlayers()) do
						local pst = getOrCreateState(p)
						if pst.InRun then
							grantRunGold(p, sharedGold)
							grantRunXp(p, sharedKillXp)
						end
					end

					if runState.EnemiesKilled >= runState.EnemiesToKill and runState.Phase == "Combat" then
						completeCombatOrBossRoom(thisRound, false)
					else
						broadcastState()
					end
				end
				local spawnPosition = getEnemySpawnPosForRound(thisRound)
				local enemyModel: Model?
				if activeUniverse.Id == "Naruto" then
					local stageDef = getActiveArcStageDef()
					local effectiveRound = math.max(thisRound, stageDef.Order + (thisRound - 1))
					local archetypeId = chooseNarutoCommonArchetype(stageDef.Order, spawnAsElite)
					enemyModel = EnemyService.SpawnByArchetype(archetypeId, effectiveRound, spawnPosition, onEnemyDied)
				elseif activeUniverse.Id == "JJK" then
					enemyModel = EnemyService.SpawnByArchetype("JJK_CursedSpirit_Common", thisRound, spawnPosition, onEnemyDied)
				else
					enemyModel = EnemyService.SpawnMidRankDemon(demonVariant, demonPhase, spawnPosition, demonDamageCycle * diff.EnemyDamageMult, onEnemyDied, isInRun)
				end
				if not enemyModel then
					runState.EnemiesSpawned -= 1
					if spawnAsElite then
						elitesSpawned -= 1
					end
					task.wait(Config.Rounds.SpawnInterval)
					continue
				end
				if spawnAsElite then
					enemyModel:SetAttribute("IsElite", true)
				end
				local eHum = enemyModel:FindFirstChildOfClass("Humanoid")
				if eHum then
					local hpMult = diff.EnemyHealthMult * (if spawnAsElite then 1.6 else 1.0)
					local newMax = math.max(20, math.floor(eHum.MaxHealth * hpMult + 0.5))
					eHum.MaxHealth = newMax
					eHum.Health = newMax
				end
				if spawnAsElite then
					pcall(function()
						enemyModel:ScaleTo(1.18)
					end)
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
	ProgressionService.SetEquippedCharacter(player, charId)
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
		if not ProgressionService.IsSkinUnlocked(player, skinDef.Id) then
			pushState(player, { BannerMessage = "Desbloquea esta skin en la Tienda del Lobby con Fragmentos." })
			return
		end
		st.EquippedSkins[st.CharacterId] = skinDef.Id
		ProgressionService.EquipSkin(player, st.CharacterId, skinDef.Id)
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
	mapRefs.RiftPrompt.ObjectText = "Grieta Dimensional"
	broadcastState({ BannerMessage = "Universo seleccionado: " .. activeUniverse.DisplayName })
end)

-- Abrir selector en 2 pasos al interactuar con la Grieta desde el Lobby
mapRefs.RiftPrompt.Triggered:Connect(function(player: Player)
	local st = getOrCreateState(player)
	if st.InRun or runState.Phase == "PreviewCleared" then
		return
	end
	pendingRiftPlayers[player] = true
	openRiftSelectorRemote:FireClient(player, {
		RunActive = runState.Active,
		ActiveUniverseId = activeUniverse.Id,
	})
end)

-- Ingresa a un jugador individual al estado de run activa
local function enterPlayerIntoRun(member: Player, targetRound: number)
	local mst = getOrCreateState(member)
	if mst.InRun then
		return
	end
	if not Characters[mst.CharacterId] or not Characters[mst.CharacterId].KitModule then
		mst.CharacterId = Config.Hero.DefaultCharacterId
	end
	member:SetAttribute("InDungeon", true)
	member:SetAttribute("IsDowned", false)
	mst.InRun = true
	zeroRunItemStats(mst)
	local startDiff = RoguelikeConfig.GetDifficulty(runState.DifficultyId)
	mst.ExtraLives = math.max(0, startDiff.StartingLives - 1)
	ShopNpcService.ClearPlayer(member)

	syncPlayerSkinAttribute(member, mst)
	local charDef = Characters[mst.CharacterId]
	local currentChar = member.Character
	local expectedKey = getAppearanceKey(mst)
	if
		charDef
		and (
			not currentChar
			or (currentChar:GetAttribute("CustomCharacterId") ~= expectedKey
				and currentChar:GetAttribute("AppliedAppearanceId") ~= expectedKey)
		)
	then
		AppearanceService.ApplyCharacterSkin(member, charDef, getActiveSkin(mst))
	end

	HeroRuntime.Start(member, mst.CharacterId)
	if runState.Active and targetRound > 1 then
		local prevMin = Config.Hero.MinLevelAfterRoom[targetRound - 1]
		if prevMin then
			HeroRuntime.EnsureMinLevel(member, prevMin)
		end
	end
	applyPlayerCharacterStats(member, true)
	if activeUniverse.Id == "Naruto" then
		ensureActiveArcStage()
	end
	teleportPlayer(member, getActiveZoneEntryPos(targetRound))
end

-- Confirmar mapa, arco, dificultad, héroe y skin desde el modal de la Grieta para iniciar o unirse a la run
confirmRiftEntryRemote.OnServerEvent:Connect(function(
	player: Player,
	rawUniverseId: unknown,
	rawCharId: unknown,
	rawSkinId: unknown,
	rawArcId: unknown,
	rawDifficultyId: unknown
)
	if not pendingRiftPlayers[player] then
		return
	end
	local st = getOrCreateState(player)
	if st.InRun or runState.Phase == "PreviewCleared" then
		pendingRiftPlayers[player] = nil
		return
	end

	local wasRunActive = runState.Active
	-- Solo permite elegir mapa, arco y dificultad si no hay una run ya activa
	if not wasRunActive then
		if typeof(rawUniverseId) ~= "string" then
			return
		end
		local uid = rawUniverseId :: string
		if not PLAYABLE_UNIVERSES[uid] then
			return
		end
		selectedUniverseId = uid :: Types.UniverseId
		activeUniverse = Universes[selectedUniverseId]
		runState.UniverseId = selectedUniverseId
		runState.TotalRounds = getTotalRounds()

		local arcDef = resolveArc(activeUniverse, if typeof(rawArcId) == "string" then (rawArcId :: string) else nil)
		runState.ArcId = if arcDef then arcDef.Id else ""
		runState.ArcDisplayName = if arcDef then arcDef.DisplayName else ""

		local diffId = resolveDifficultyId(rawDifficultyId)
		local diffDef = RoguelikeConfig.GetDifficulty(diffId)
		runState.DifficultyId = diffDef.Id
		runState.DifficultyDisplayName = diffDef.DisplayName
		table.clear(runState.UsedBossIds)
	end

	-- Validar selección de héroe
	if typeof(rawCharId) == "string" then
		local charId = rawCharId :: string
		local requestedDef = Characters[charId]
		if requestedDef and requestedDef.KitModule then
			st.CharacterId = charId
			ProgressionService.SetEquippedCharacter(player, charId)
		end
	end
	if not Characters[st.CharacterId] or not Characters[st.CharacterId].KitModule then
		st.CharacterId = Config.Hero.DefaultCharacterId
	end

	-- Validar selección de skin desbloqueada para el héroe elegido
	if typeof(rawSkinId) == "string" then
		local skinId = rawSkinId :: string
		if skinId == "" then
			st.EquippedSkins[st.CharacterId] = nil
		else
			local skinDef = Skins.GetById(skinId)
			if skinDef and skinDef.CharacterId == st.CharacterId and ProgressionService.IsSkinUnlocked(player, skinDef.Id) then
				st.EquippedSkins[st.CharacterId] = skinDef.Id
			end
		end
	end

	pendingRiftPlayers[player] = nil

	if activeUniverse.Id == "Naruto" then
		resetNarutoArcProgress()
		local firstDef = getActiveArcStageDef()
		setLoadingOverlay({ player }, true, firstDef.DisplayName, "Invocando escenario y cargando terreno...")
		anchorPlayersAtTarget({ player }, nil)

		local builtDef, firstStage = ensureActiveArcStage()
		if builtDef.IsNonLinear and builtDef.LoadChamber and builtDef.PickInitialTemplateId then
			local initId = builtDef.PickInitialTemplateId()
			builtDef.LoadChamber(firstStage, initId, 1)
			narutoArcState.CurrentTemplateId = initId
			narutoArcState.VisitedTemplates[initId] = true
		end
		builtDef.ApplyLighting()
		builtDef.SetExitPortalActive(firstStage, false, true)

		local targetRound = if runState.Active then runState.Round else 1
		local entryPos = getActiveZoneEntryPos(targetRound)
		safeTeleportPlayers({ player }, entryPos, builtDef.DisplayName, "Alineando sellos, iluminación y terreno...", true)

		if not runState.Active then
			startRound(1)
		else
			pushState(player)
		end
		-- Mantener pantalla de carga un momento mientras replican iluminación, cielo y assets de la ronda 1
		task.wait(1.2)
		setLoadingOverlay({ player }, false)
		return
	end
	mapRefs.RiftPrompt.ObjectText = "En curso: " .. activeUniverse.DisplayName

	local targetRound = if wasRunActive then runState.Round else 1
	enterPlayerIntoRun(player, targetRound)

	-- Si inicia una run nueva y pertenece a una party, arrastrar a sus compañeros del Lobby
	if not wasRunActive then
		local party = PartyService.GetPlayerParty(player)
		if party then
			activeRunPartyId = party.PartyId
			PartyService.SetPartyInRun(party.PartyId, true)
			for _, member in ipairs(PartyService.GetPartyMembers(party.PartyId)) do
				if member ~= player then
					local mst = getOrCreateState(member)
					if not mst.InRun then
						pendingRiftPlayers[member] = nil
						enterPlayerIntoRun(member, 1)
					end
				end
			end
		end
		startRound(1)
	else
		pushState(player)
	end
end)

-- Cruzar una de las 1, 2 o 3 puertas bifurcadas en Zabuza: mejora +1 nivel la habilidad del cartel
-- y carga dinámicamente el escenario asignado a esa puerta.
handleChooseBranchDoor = function(player: Player, sourceStageId: string, offer: any)
	if activeUniverse.Id ~= "Naruto" or not runState.Active then
		return
	end
	local st = getOrCreateState(player)
	if not st.InRun or narutoArcState.StageId ~= sourceStageId then
		return
	end
	if narutoArcState.DoorTransitionLock then
		return
	end
	if runState.Phase ~= "Event" and runState.Phase ~= "Shop" then
		return
	end
	local stageDef = NarutoArcRegistry.GetStage(sourceStageId)
	local stageModel = narutoArcState.StageModels[sourceStageId]
	if not stageDef or not stageModel or not stageDef.LoadChamber then
		return
	end
	local bossRound = getActiveFinalBossRound()
	if runState.Round >= bossRound then
		return
	end

	narutoArcState.DoorTransitionLock = true

	-- Aplicar mejora de +1 nivel a la habilidad anunciada en el cartel a todos los jugadores en run
	local slot = offer.Slot :: Types.UpgradableSlot
	local upgradeMessages: { [Player]: string } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local pst = playerStates[p]
		if pst and pst.InRun then
			local ok, newRank = HeroRuntime.GrantAbilityLevelBonus(p, slot)
			if ok then
				upgradeMessages[p] = string.format("⬆ %s subió a Nivel %d → %s", offer.Title, newRank, offer.TargetDisplayName)
			else
				HeroRuntime.GrantSkillPoint(p, 1)
				upgradeMessages[p] = string.format("%s ya estaba al máximo: +1 Punto de Habilidad → %s", offer.Title, offer.TargetDisplayName)
			end
		end
	end

	local nextRound = runState.Round + 1
	local targetTemplateId = offer.TargetTemplateId :: string
	local okLoad, loadErr = pcall(function()
		stageDef.LoadChamber(stageModel, targetTemplateId, nextRound)
	end)
	if not okLoad then
		warn("[GameServer] Error cargando cámara " .. tostring(targetTemplateId) .. ": " .. tostring(loadErr))
		narutoArcState.DoorTransitionLock = false
		pushState(player, { BannerMessage = "Error al cargar la siguiente sala. Intenta otra puerta." })
		return
	end
	narutoArcState.CurrentTemplateId = targetTemplateId
	narutoArcState.VisitedTemplates[targetTemplateId] = true
	if offer.TargetCategory == "Boss" then
		wireStageExitPortal(stageDef, stageModel)
	end

	-- Mover a todo el grupo a la entrada del nuevo escenario antes de iniciar la ronda
	local nextEntry = if stageDef.GetActiveEntryPosition then stageDef.GetActiveEntryPosition(stageModel) else getActiveZoneEntryPos(nextRound)
	for _, p in ipairs(Players:GetPlayers()) do
		local pst = playerStates[p]
		if pst and pst.InRun then
			teleportPlayer(p, nextEntry)
		end
	end

	startRound(nextRound)
	for p, msg in pairs(upgradeMessages) do
		if p.Parent then
			pushState(p, { BannerMessage = msg })
		end
	end

	task.delay(0.55, function()
		narutoArcState.DoorTransitionLock = false
	end)
end

-- [Provisional] Cambio rápido entre mapas de minijefes/jefes del arco Naruto.
-- Se desactiva con Config.Debug.EnableStageSwitcher = false antes de publicar.
debugSwitchArcStageRemote.OnServerEvent:Connect(function(player: Player, rawStageId: unknown, rawGoToBoss: unknown)
	if not Config.Debug.EnableStageSwitcher then
		return
	end
	if typeof(rawStageId) ~= "string" then
		return
	end
	local targetStageId = rawStageId :: string
	local targetDef = NarutoArcRegistry.GetStage(targetStageId)
	if not targetDef then
		return
	end
	if debugSwitchLock or narutoArcState.DoorTransitionLock then
		return
	end
	local goToBoss = (rawGoToBoss == true)

	debugSwitchLock = true
	narutoArcState.DoorTransitionLock = true

	local partyPlayers: { Player } = {}
	local seenPlayers: { [Player]: boolean } = {}
	local callerState = getOrCreateState(player)
	if not callerState.InRun then
		callerState.InRun = true
		player:SetAttribute("InDungeon", true)
		if not Characters[callerState.CharacterId] or not Characters[callerState.CharacterId].KitModule then
			callerState.CharacterId = Config.Hero.DefaultCharacterId
		end
		callerState.RunGold = 0
		callerState.DamageMult = 1.0
		callerState.CooldownMult = 1.0
		callerState.MaxHPBonus = 0
		callerState.WalkSpeedBonus = 0
		callerState.EquippedItems = {}
		HeroRuntime.Start(player, callerState.CharacterId)
		applyPlayerCharacterStats(player, true)
	end
	for _, p in ipairs(Players:GetPlayers()) do
		local pst = playerStates[p]
		if pst and pst.InRun and not seenPlayers[p] then
			seenPlayers[p] = true
			table.insert(partyPlayers, p)
		end
	end

	local prevStageId = narutoArcState.StageId
	local prevDef = NarutoArcRegistry.GetStage(prevStageId)
	local bossRound = targetDef.FinalBossRound or Universes.Naruto.FinalBossRound
	local targetRound = if goToBoss then bossRound else 1
	local modeLabel = if goToBoss then targetDef.BossArenaLabel else "Cámara 1"

	setLoadingOverlay(partyPlayers, true, targetDef.DisplayName, string.format("[Temp] Cargando %s...", modeLabel))
	anchorPlayersAtTarget(partyPlayers, nil)

	local okSwitch, switchErr = pcall(function()
		EnemyService.ClearAll()
		selectedUniverseId = "Naruto"
		activeUniverse = Universes.Naruto
		runState.UniverseId = "Naruto"
		mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName

		local builtDef, targetStageModel = ensureArcStage(targetStageId)
		narutoArcState.StageId = targetStageId
		narutoArcState.VisitedTemplates = {}
		narutoArcState.CurrentTemplateId = ""
		narutoArcState.CurrentDoorOffers = {}
		narutoArcState.BossDefeated[targetStageId] = false
		targetStageModel:SetAttribute("ArcBossDefeated", false)

		if goToBoss then
			local cleared: { [number]: boolean } = {}
			for i = 1, math.max(1, bossRound - 1) do
				cleared[i] = true
			end
			narutoArcState.ChambersCleared[targetStageId] = cleared
		else
			narutoArcState.ChambersCleared[targetStageId] = {}
		end

		if builtDef.IsNonLinear and builtDef.LoadChamber then
			local prevTemplateId = narutoArcState.CurrentTemplateId
			local templateId = if goToBoss and builtDef.BossTemplateId
				then builtDef.BossTemplateId
				elseif builtDef.PickInitialTemplateId then builtDef.PickInitialTemplateId()
				else ""
			if not goToBoss and builtDef.PickInitialTemplateId and templateId == prevTemplateId then
				for _ = 1, 4 do
					local candidate = builtDef.PickInitialTemplateId()
					if candidate ~= prevTemplateId then
						templateId = candidate
						break
					end
				end
			end
			if templateId ~= "" then
				builtDef.LoadChamber(targetStageModel, templateId, targetRound)
				narutoArcState.CurrentTemplateId = templateId
				narutoArcState.VisitedTemplates[templateId] = true
			end
			if goToBoss then
				wireStageExitPortal(builtDef, targetStageModel)
			end
		end

		builtDef.ApplyLighting()
		builtDef.SetExitPortalActive(targetStageModel, false, true)
		runState.TotalRounds = getTotalRounds()

		local entryPos = if builtDef.IsNonLinear and builtDef.GetActiveEntryPosition
			then builtDef.GetActiveEntryPosition(targetStageModel)
			else builtDef.GetZoneEntryPosition(builtDef.GetZoneIdForRound(targetRound))
		safeTeleportPlayers(partyPlayers, entryPos, builtDef.DisplayName, "Alineando terreno e iluminación...", true)

		if prevStageId ~= targetStageId then
			local prevStageModel = narutoArcState.StageModels[prevStageId]
			narutoArcState.StageModels[prevStageId] = nil
			narutoArcState.WiredStages[prevStageId] = nil
			if prevStageModel then
				if prevStageModel.Parent then
					prevStageModel:Destroy()
				end
				if prevDef and prevDef.Clear then
					task.spawn(prevDef.Clear)
				end
			end
		end

		startRound(targetRound)
		broadcastState({
			BannerMessage = string.format("[Temp] Mapa cambiado a %s (%s)", builtDef.DisplayName, modeLabel),
		})
	end)

	if not okSwitch then
		warn("[GameServer] Error en cambio provisional de mapa: " .. tostring(switchErr))
		releasePlayersAnchor(partyPlayers)
		pushState(player, { BannerMessage = "Error al cambiar de mapa. Revisa Output." })
	end

	task.wait(0.8)
	setLoadingOverlay(partyPlayers, false)
	debugSwitchLock = false
	narutoArcState.DoorTransitionLock = false
end)

-- Cruzar el portal 3D de la sala del jefe/minijefe hacia el siguiente escenario del arco Naruto.
-- Solo permite avanzar si todas las antesalas previas están despejadas Y el jefe/minijefe fue derrotado.
handleStageExitPortal = function(player: Player, sourceStageId: string)
	if activeUniverse.Id ~= "Naruto" or not runState.Active then
		return
	end
	local st = getOrCreateState(player)
	if not st.InRun then
		return
	end
	local bossRound = getActiveFinalBossRound()
	if narutoArcState.StageId ~= sourceStageId or runState.Round < bossRound then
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
		pushState(player, { BannerMessage = string.format("Debes despejar las %d antesalas previas antes de cruzar este portal.", bossRound - 1) })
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

	local partyPlayers: { Player } = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local pst = playerStates[p]
		if pst and pst.InRun then
			table.insert(partyPlayers, p)
		end
	end

	local nextDefPreview = NarutoArcRegistry.GetStage(nextStageId)
	local loadingTitle = if nextDefPreview then nextDefPreview.DisplayName else "Siguiente escenario"
	setLoadingOverlay(partyPlayers, true, loadingTitle, "Cruzando portal dimensional y preparando terreno...")
	anchorPlayersAtTarget(partyPlayers, nil)

	local nextDef, nextStageModel = ensureArcStage(nextStageId)
	narutoArcState.StageId = nextStageId
	narutoArcState.VisitedTemplates = {}
	narutoArcState.CurrentDoorOffers = {}
	if nextDef.IsNonLinear and nextDef.GetActiveTemplateId then
		local curId = nextDef.GetActiveTemplateId(nextStageModel)
		narutoArcState.CurrentTemplateId = curId
		narutoArcState.VisitedTemplates[curId] = true
	else
		narutoArcState.CurrentTemplateId = ""
	end
	nextDef.ApplyLighting()
	nextDef.SetExitPortalActive(nextStageModel, false, true)
	broadcastState({ BannerMessage = string.format("Avanzando a [%d/%d] %s...", nextDef.Order, NarutoArcRegistry.GetStageCount(), nextDef.DisplayName) })

	local nextEntry = if nextDef.IsNonLinear and nextDef.GetActiveEntryPosition
		then nextDef.GetActiveEntryPosition(nextStageModel)
		else nextDef.GetZoneEntryPosition(nextDef.GetZoneIdForRound(1))
	safeTeleportPlayers(partyPlayers, nextEntry, nextDef.DisplayName, "Esperando terreno, iluminación y colisiones...", true)

	-- Destruir el escenario anterior y limpiar su Terrain en segundo plano (docs/OPTIMIZACION_MAPAS.md)
	local prevStageModel = narutoArcState.StageModels[sourceStageId]
	narutoArcState.StageModels[sourceStageId] = nil
	narutoArcState.WiredStages[sourceStageId] = nil
	if prevStageModel and prevStageModel.Parent then
		prevStageModel:Destroy()
	end
	if stageDef.Clear then
		task.spawn(stageDef.Clear)
	end

	startRound(1)
	task.wait(1.2)
	setLoadingOverlay(partyPlayers, false)
end

local bossPortalBusy = false

-- Ingresa a un jugador a una sala directa de desafío de minijefe (Vetto / Zabuza)
local function enterPlayerIntoBossChallenge(member: Player, minLevel: number, entryPos: Vector3)
	local mst = getOrCreateState(member)
	if mst.InRun then
		return
	end
	if not Characters[mst.CharacterId] or not Characters[mst.CharacterId].KitModule then
		mst.CharacterId = Config.Hero.DefaultCharacterId
	end
	member:SetAttribute("InDungeon", true)
	member:SetAttribute("IsDowned", false)
	mst.InRun = true
	pendingRiftPlayers[member] = nil
	zeroRunItemStats(mst)
	local diff = RoguelikeConfig.GetDifficulty(runState.DifficultyId)
	mst.ExtraLives = math.max(0, diff.StartingLives - 1)
	ShopNpcService.ClearPlayer(member)

	syncPlayerSkinAttribute(member, mst)
	local charDef = Characters[mst.CharacterId]
	local currentChar = member.Character
	local expectedKey = getAppearanceKey(mst)
	if
		charDef
		and (
			not currentChar
			or (currentChar:GetAttribute("CustomCharacterId") ~= expectedKey
				and currentChar:GetAttribute("AppliedAppearanceId") ~= expectedKey)
		)
	then
		AppearanceService.ApplyCharacterSkin(member, charDef, getActiveSkin(mst))
	end

	HeroRuntime.Start(member, mst.CharacterId)
	HeroRuntime.EnsureMinLevel(member, minLevel)
	applyPlayerCharacterStats(member, true)
	teleportPlayer(member, entryPos)
end

-- Arrastra a los compañeros de la party del Lobby cuando el líder abre un desafío directo
local function pullLobbyPartyIntoBossChallenge(leader: Player, minLevel: number, entryPos: Vector3)
	local party = PartyService.GetPlayerParty(leader)
	if not party then
		return
	end
	activeRunPartyId = party.PartyId
	PartyService.SetPartyInRun(party.PartyId, true)
	for _, member in ipairs(PartyService.GetPartyMembers(party.PartyId)) do
		if member ~= leader then
			local mst = getOrCreateState(member)
			if not mst.InRun then
				enterPlayerIntoBossChallenge(member, minLevel, entryPos)
			end
		end
	end
end

-- Portal directo del Lobby hacia Vetto (Minijefe de Mazmorra de Maná · Black Clover)
mapRefs.VettoPrompt.Triggered:Connect(function(player: Player)
	if bossPortalBusy then
		return
	end
	local st = getOrCreateState(player)
	if st.InRun then
		return
	end
	if runState.Active and countActiveRunPlayers() == 0 then
		resetRunGlobalState()
	end
	if runState.Active and (activeUniverse.Id ~= "BlackClover" or runState.Round ~= 3 or runState.Phase ~= "Boss") then
		pushState(player, { BannerMessage = "Ya hay otra run activa en curso." })
		return
	end

	bossPortalBusy = true
	local ok, err = pcall(function()
		local wasRunActive = runState.Active
		if not wasRunActive then
			selectedUniverseId = "BlackClover"
			activeUniverse = Universes.BlackClover
			runState.UniverseId = "BlackClover"
			runState.TotalRounds = getTotalRounds()
			local diff = RoguelikeConfig.GetDifficulty("Normal")
			runState.DifficultyId = diff.Id
			runState.DifficultyDisplayName = diff.DisplayName
			runState.ArcId = ""
			runState.ArcDisplayName = ""
			mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName
		end

		BlackCloverArena.Activate()
		local entryPos = getActiveZoneEntryPos(3)
		enterPlayerIntoBossChallenge(player, VettoConfig.DirectChallengeHeroLevel, entryPos)

		if not wasRunActive then
			pullLobbyPartyIntoBossChallenge(player, VettoConfig.DirectChallengeHeroLevel, entryPos)
			startRound(3, true)
		else
			pushState(player)
		end
	end)
	bossPortalBusy = false
	if not ok then
		warn("[GameServer] Error en portal directo de Vetto: " .. tostring(err))
		resetPlayerRunState(player)
		pushState(player, { BannerMessage = "No se pudo abrir la mazmorra de Vetto. Intenta de nuevo." })
	end
end)

-- Portal directo del Lobby hacia Zabuza (Minijefe en Altar de la Niebla · Naruto)
mapRefs.ZabuzaPrompt.Triggered:Connect(function(player: Player)
	if bossPortalBusy then
		return
	end
	local st = getOrCreateState(player)
	if st.InRun then
		return
	end
	if runState.Active and countActiveRunPlayers() == 0 then
		resetRunGlobalState()
	end

	local zabuzaStageId = NarutoArcRegistry.FIRST_STAGE_ID
	local zabuzaRound = Universes.Naruto.FinalBossRound
	if
		runState.Active
		and (
			activeUniverse.Id ~= "Naruto"
			or narutoArcState.StageId ~= zabuzaStageId
			or runState.Round ~= zabuzaRound
			or runState.Phase ~= "Boss"
		)
	then
		pushState(player, { BannerMessage = "Ya hay otra run activa en curso." })
		return
	end

	bossPortalBusy = true
	local ok, err = pcall(function()
		local wasRunActive = runState.Active
		if not wasRunActive then
			selectedUniverseId = "Naruto"
			activeUniverse = Universes.Naruto
			runState.UniverseId = "Naruto"
			runState.TotalRounds = getTotalRounds()
			local diff = RoguelikeConfig.GetDifficulty("Normal")
			runState.DifficultyId = diff.Id
			runState.DifficultyDisplayName = diff.DisplayName
			runState.ArcId = ""
			runState.ArcDisplayName = ""
			narutoArcState.StageId = zabuzaStageId
			mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName
		end

		-- Construir el escenario del Puente de la Niebla (ZabuzaStage) antes de marcar InRun
		local stageDef, stageModel = ensureArcStage(zabuzaStageId)
		if not player.Parent then
			return
		end
		stageDef.ApplyLighting()
		stageDef.SetExitPortalActive(stageModel, false, true)
		BlackCloverArena.Deactivate()

		local zoneId = stageDef.GetZoneIdForRound(zabuzaRound)
		local entryPos = stageDef.GetZoneEntryPosition(zoneId)
		enterPlayerIntoBossChallenge(player, ZabuzaConfig.DirectChallengeHeroLevel, entryPos)

		if not wasRunActive then
			pullLobbyPartyIntoBossChallenge(player, ZabuzaConfig.DirectChallengeHeroLevel, entryPos)
			startRound(zabuzaRound, ZabuzaConfig.Model)
		else
			pushState(player)
		end
	end)
	bossPortalBusy = false
	if not ok then
		warn("[GameServer] Error en portal directo de Zabuza: " .. tostring(err))
		resetPlayerRunState(player)
		pushState(player, { BannerMessage = "No se pudo abrir la mazmorra de Zabuza. Intenta de nuevo." })
	end
end)

-- Pasar a la siguiente sala (desde portal o botón; en modo no lineal dirige a elegir una puerta física)
handleNextRoundRequest = function(player: Player)
	local st = getOrCreateState(player)
	if not st.InRun or (runState.Phase ~= "Shop" and runState.Phase ~= "RoomCleared") then
		return
	end
	if isActiveArcNonLinear() then
		if #narutoArcState.CurrentDoorOffers == 1 then
			handleChooseBranchDoor(player, narutoArcState.StageId, narutoArcState.CurrentDoorOffers[1])
		else
			pushState(player, { BannerMessage = "Elige una de las puertas abiertas en el escenario para mejorar tu habilidad y avanzar." })
		end
		return
	end
	local nextRoom = runState.Round + 1
	if nextRoom > getTotalRounds() then
		if activeUniverse.Id == "Naruto" then
			local stageDef = getActiveArcStageDef()
			if narutoArcState.BossDefeated[stageDef.Id] then
				handleStageExitPortal(player, stageDef.Id)
				return
			end
		end
		completeRunVictory()
		return
	end
	startRound(nextRoom)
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
	ShopNpcService.Despawn()
	CombatUtil.ResetArenaBounds()
	BlackCloverArena.Deactivate()
	MapBuilder.SetupLighting()
	resetNarutoArcProgress()
	runState.Active = false
	runState.Phase = "Lobby"
	runState.Round = 0
	runState.ZoneId = ""
	runState.ZoneName = ""
	runState.ActiveZone = nil
	setNextPortalEnabled(false)
	mapRefs.RiftPrompt.ObjectText = "Grieta Dimensional"
	broadcastState()
end)

-- Renovar los 4 ítems aleatorios del Mercader Dimensional usando Oro (Reroll)
rerollShopRemote.OnServerEvent:Connect(function(player: Player)
	local st = getOrCreateState(player)
	if not st.InRun or runState.Phase ~= "Shop" then
		return
	end
	local heroState = HeroRuntime.Get(player)
	local ownedAugs = if heroState then heroState.Augments else {}
	local offer = ShopNpcService.GetOrCreateOffer(
		player,
		st.CharacterId,
		st.EquippedItems,
		ownedAugs,
		st.ExtraLives,
		st.ExtraLivesBoughtRun
	)
	local cost = offer.RerollCost or 35
	if (offer.RerollsRemaining or 0) <= 0 then
		pushState(player, { BannerMessage = "No te quedan rerolls en esta tienda." })
		return
	end
	if st.RunGold < cost then
		pushState(player, { BannerMessage = "Oro insuficiente para hacer reroll." })
		return
	end
	local ok, newOffer, errMsg = ShopNpcService.RerollOffer(
		player,
		st.CharacterId,
		st.EquippedItems,
		ownedAugs,
		st.ExtraLives,
		st.ExtraLivesBoughtRun
	)
	if not ok then
		if errMsg then
			pushState(player, { BannerMessage = errMsg })
		end
		return
	end
	st.RunGold -= cost
	pushState(player, { BannerMessage = "¡Stock del mercader renovado!" })
	if newOffer then
		openMerchantShopRemote:FireClient(player, newOffer)
	end
end)

-- Comprar al Mercader Dimensional: Vida Extra, Aumento aleatorio del héroe o Ítems Anime sorteados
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
	local ownedAugs = if heroState then heroState.Augments else {}
	local downedCount = countDownedAllies(player)
	local offer = ShopNpcService.GetOrCreateOffer(
		player,
		st.CharacterId,
		st.EquippedItems,
		ownedAugs,
		st.ExtraLives,
		st.ExtraLivesBoughtRun,
		downedCount
	)

	local canBuy, denyReason = ShopNpcService.CanBuy(player, itemId, st.ExtraLives, downedCount)
	if not canBuy then
		if denyReason then
			pushState(player, { BannerMessage = denyReason })
		end
		return
	end

	-- 0. Compra de Vida Extra (acumulable hasta MAX_EXTRA_LIVES)
	if itemId == ShopNpcService.EXTRA_LIFE_ITEM_ID then
		if st.RunGold < offer.ExtraLifeCost then
			pushState(player, { BannerMessage = "Oro insuficiente para Vida Extra." })
			return
		end
		st.RunGold -= offer.ExtraLifeCost
		st.ExtraLives += 1
		st.ExtraLivesBoughtRun += 1
		ShopNpcService.MarkPurchased(player, itemId, st.ExtraLives, st.ExtraLivesBoughtRun)
		applyPlayerCharacterStats(player, false)
		pushState(player, { BannerMessage = string.format("¡Vida Extra comprada! Total: %d.", st.ExtraLives) })
		return
	end

	-- 0B. Pacto de Sangre (+1 Vida a cambio de una maldición de run)
	if itemId == ShopNpcService.BLOOD_PACT_ITEM_ID then
		local pactCost = offer.BloodPactCost or 75
		if st.RunGold < pactCost then
			pushState(player, { BannerMessage = "Oro insuficiente para el Pacto de Sangre." })
			return
		end
		st.RunGold -= pactCost
		st.ExtraLives += 1
		st.ExtraLivesBoughtRun += 1
		local curses = RoguelikeConfig.Lives.BloodPactCurses
		local picked = curses[math.random(1, #curses)]
		if picked.MaxHpMult then
			st.CurseMaxHpMult += picked.MaxHpMult
		end
		if picked.DamageMult then
			st.CurseDamageMult += picked.DamageMult
		end
		ShopNpcService.MarkPurchased(player, itemId, st.ExtraLives, st.ExtraLivesBoughtRun)
		applyPlayerCharacterStats(player, false)
		pushState(player, { BannerMessage = string.format("¡Pacto de Sangre! +1 Vida · %s", picked.Description) })
		return
	end

	-- 0C. Sello de Rescate Co-op (revive a un aliado en estado Downed)
	if itemId == ShopNpcService.COOP_RESCUE_ITEM_ID then
		local rescueCost = offer.CoopRescueCost or 140
		if st.RunGold < rescueCost then
			pushState(player, { BannerMessage = "Oro insuficiente para el Sello de Rescate." })
			return
		end
		local rescued: Player? = nil
		for _, other in ipairs(Players:GetPlayers()) do
			local ost = playerStates[other]
			if other ~= player and ost and ost.InRun and ost.Downed then
				rescued = other
				break
			end
		end
		if not rescued then
			pushState(player, { BannerMessage = "No hay aliados caídos para rescatar." })
			return
		end
		st.RunGold -= rescueCost
		ShopNpcService.MarkPurchased(player, itemId, st.ExtraLives, st.ExtraLivesBoughtRun)
		reviveDownedPlayer(rescued, string.format("¡%s te ha rescatado con un Sello de Rescate!", player.DisplayName))
		broadcastState({ BannerMessage = string.format("¡%s rescató a %s!", player.DisplayName, rescued.DisplayName) })
		return
	end

	-- 1. Aumento aleatorio exclusivo del héroe (estilo Dota 2, compra única por run)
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
		ShopNpcService.MarkPurchased(player, itemId, st.ExtraLives, st.ExtraLivesBoughtRun)
		if itemId == "Vessel_Endurance" then
			applyPlayerCharacterStats(player, false)
		end
		pushState(player, { BannerMessage = "Aumento adquirido: " .. augmentDef.Name })
		return
	end

	-- 2. Ítems universales de temática anime (Definitions/Items.luau)
	local animeItem = Items[itemId]
	if animeItem then
		if st.RunGold < animeItem.ShopCostGold then
			return
		end
		if animeItem.UniquePerRun and table.find(st.EquippedItems, itemId) then
			return
		end
		st.RunGold -= animeItem.ShopCostGold
		if not animeItem.IsConsumable or animeItem.UniquePerRun then
			table.insert(st.EquippedItems, itemId)
		end

		local mods = animeItem.StatModifiers
		local charDef = Characters[st.CharacterId]
		local usesMana = charDef ~= nil and AbilityMath.UsesMana(charDef)
		local healPct = 0
		local manaPct = 0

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
			end
			if mods.PhysicalDamageMult then
				st.PhysicalDamageMult += mods.PhysicalDamageMult
			end
			if mods.SpecialDamageMult then
				st.SpecialDamageMult += mods.SpecialDamageMult
			end
			if mods.AttackSpeedBonus then
				st.AttackSpeedBonus += mods.AttackSpeedBonus
			end
			if mods.MaxManaBonus and usesMana then
				st.MaxManaBonus += mods.MaxManaBonus
			end
			if mods.ManaRegenBonus and usesMana then
				st.ManaRegenBonus += mods.ManaRegenBonus
			end
			if mods.NoManaCooldownFallback and not usesMana then
				st.CooldownMult = math.max(0.35, st.CooldownMult * (1 - mods.NoManaCooldownFallback))
			end
			if mods.PhysicalDefenseBonus then
				st.PhysicalDefenseBonus += mods.PhysicalDefenseBonus
			end
			if mods.SpecialDefenseBonus then
				st.SpecialDefenseBonus += mods.SpecialDefenseBonus
			end
			if mods.RoomShieldPercent then
				st.RoomShieldPercent = math.min(0.60, st.RoomShieldPercent + mods.RoomShieldPercent)
			end
			if mods.DodgeChanceBonus then
				st.DodgeChanceBonus = math.min(0.50, st.DodgeChanceBonus + mods.DodgeChanceBonus)
			end
			if mods.HealthRegenFlat then
				st.HealthRegenFlat += mods.HealthRegenFlat
			end
			if mods.CritChance then
				st.CritChance = math.min(0.75, st.CritChance + mods.CritChance)
			end
			if mods.CritDamageBonus then
				st.CritDamageBonus += mods.CritDamageBonus
			end
			if mods.LifestealPercent then
				st.LifestealPercent = math.min(0.35, st.LifestealPercent + mods.LifestealPercent)
			end
			if mods.ExplosiveProcChance then
				st.ExplosiveProcChance = math.min(0.60, st.ExplosiveProcChance + mods.ExplosiveProcChance)
			end
			if mods.ExplosiveRadius then
				st.ExplosiveRadius = math.max(st.ExplosiveRadius, mods.ExplosiveRadius)
			end
			if mods.ExplosiveDamageRatio then
				st.ExplosiveDamageRatio = math.max(st.ExplosiveDamageRatio, mods.ExplosiveDamageRatio)
			end
			if mods.OnHitSlowPercent then
				st.OnHitSlowPercent = math.max(st.OnHitSlowPercent, mods.OnHitSlowPercent)
			end
			if mods.OnHitSlowDuration then
				st.OnHitSlowDuration = math.max(st.OnHitSlowDuration, mods.OnHitSlowDuration)
			end
			if mods.DashDistanceBonusMult then
				st.DashDistanceBonusMult += mods.DashDistanceBonusMult
			end
			if mods.GoldRewardMult then
				st.GoldRewardMult += mods.GoldRewardMult
			end
			if mods.XpRewardMult then
				st.XpRewardMult += mods.XpRewardMult
			end
			if mods.ExtraLives then
				st.ExtraLives = math.min(ShopNpcService.MAX_EXTRA_LIVES, st.ExtraLives + mods.ExtraLives)
			end
			if mods.NextRoomDamageBonus then
				st.PendingRoomDamageBonus += mods.NextRoomDamageBonus
			end
			if mods.NextRoomAttackSpeedBonus then
				st.PendingRoomAttackSpeedBonus += mods.NextRoomAttackSpeedBonus
			end
			if mods.InstantHealPercent then
				healPct = mods.InstantHealPercent
			end
			if mods.InstantManaPercent then
				manaPct = mods.InstantManaPercent
			end
		end

		ShopNpcService.MarkPurchased(player, itemId, st.ExtraLives, st.ExtraLivesBoughtRun)
		applyPlayerCharacterStats(player, healPct >= 1.0)

		if healPct > 0 and healPct < 1.0 then
			local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * healPct)
			end
		end
		if manaPct > 0 and heroState and usesMana then
			HeroRuntime.RestoreMana(heroState, HeroRuntime.GetMaxMana(heroState) * manaPct)
		end

		pushState(player, { BannerMessage = "Comprado: " .. animeItem.Name })
		return
	end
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
		local didDash, dashDist = CombatService.TryExecuteItemDash(player, st.EquippedItems, flatDir)
		if didDash then
			abilityEffectRemote:FireAllClients("Dash", {
				Origin = root.Position,
				Direction = flatDir.Unit,
				Distance = dashDist,
			})
		end
		return
	end

	CombatService.HandleCast(player, rawSlot, rawAim)
end)

-- Acciones de Salas / Party (pública, privada con código, matchmaking de 4 jugadores)
partyActionRemote.OnServerEvent:Connect(function(player: Player, rawAction: unknown, rawArg1: unknown)
	if typeof(rawAction) ~= "string" then
		return
	end
	local action = rawAction :: string
	local arg1 = if typeof(rawArg1) == "string" then (rawArg1 :: string) else ""
	local st = getOrCreateState(player)
	if st.InRun and action ~= "Leave" then
		pushState(player, { BannerMessage = "No puedes gestionar salas durante una run." })
		return
	end

	if action == "CreatePublic" then
		PartyService.CreateParty(player, "Public", selectedUniverseId)
		broadcastState({ BannerMessage = "Sala pública creada (" .. player.DisplayName .. ")." })
	elseif action == "CreatePrivate" then
		local party = PartyService.CreateParty(player, "Private", selectedUniverseId)
		pushState(player, { BannerMessage = "Sala privada creada. Código: " .. tostring(party.InviteCode or "") })
		broadcastState()
	elseif action == "QuickMatchmake" then
		local party = PartyService.QuickMatchmake(player, selectedUniverseId)
		broadcastState({ BannerMessage = string.format("Emparejado en sala (%d/%d).", #party.MemberUserIds, party.MaxPlayers) })
	elseif action == "JoinByCode" then
		local ok, msg = PartyService.JoinByCode(player, arg1)
		pushState(player, { BannerMessage = msg })
		if ok then
			broadcastState()
		end
	elseif action == "JoinPublic" then
		local ok, msg = PartyService.JoinPartyById(player, arg1)
		pushState(player, { BannerMessage = msg })
		if ok then
			broadcastState()
		end
	elseif action == "Leave" then
		PartyService.LeaveParty(player)
		broadcastState({ BannerMessage = "Saliste de la sala." })
	elseif action == "ListPublic" then
		pushState(player)
	end
end)

-- Tienda permanente del Lobby: Gacha de personajes, Skins y Mascotas con Fragmentos
lobbyStoreActionRemote.OnServerEvent:Connect(function(player: Player, rawAction: unknown, rawArg1: unknown, rawArg2: unknown)
	if typeof(rawAction) ~= "string" then
		return
	end
	local action = rawAction :: string
	local arg1 = if typeof(rawArg1) == "string" then (rawArg1 :: string) else ""
	local arg2 = if typeof(rawArg2) == "string" then (rawArg2 :: string) else ""
	local st = getOrCreateState(player)
	if st.InRun then
		pushState(player, { BannerMessage = "La tienda del Lobby solo está disponible fuera de combate." })
		return
	end

	if action == "RollGacha" then
		local ok, msg, rolledId = ProgressionService.RollCharacterGacha(player)
		local profile = ProgressionService.GetProfile(player)
		st.Fragments = profile.Fragments
		pushState(player, {
			BannerMessage = msg,
			LobbyStoreNotice = { Kind = "Gacha", Ok = ok, Message = msg, RolledId = rolledId },
		})
	elseif action == "BuySkin" then
		local ok, msg = ProgressionService.BuySkin(player, arg1)
		local profile = ProgressionService.GetProfile(player)
		st.Fragments = profile.Fragments
		st.EquippedSkins = table.clone(profile.EquippedSkins)
		if ok then
			local skinDef = Skins.GetById(arg1)
			if skinDef and skinDef.CharacterId == st.CharacterId then
				syncPlayerSkinAttribute(player, st)
				local cDef = Characters[st.CharacterId]
				if cDef then
					AppearanceService.ApplyCharacterSkin(player, cDef, getActiveSkin(st))
				end
			end
		end
		pushState(player, {
			BannerMessage = msg,
			LobbyStoreNotice = { Kind = "Skin", Ok = ok, Message = msg },
		})
	elseif action == "EquipSkin" then
		local ok, msg = ProgressionService.EquipSkin(player, arg1, arg2)
		local profile = ProgressionService.GetProfile(player)
		st.EquippedSkins = table.clone(profile.EquippedSkins)
		if ok and arg1 == st.CharacterId then
			syncPlayerSkinAttribute(player, st)
			local cDef = Characters[st.CharacterId]
			if cDef then
				AppearanceService.ApplyCharacterSkin(player, cDef, getActiveSkin(st))
			end
		end
		pushState(player, {
			BannerMessage = msg,
			LobbyStoreNotice = { Kind = "Skin", Ok = ok, Message = msg },
		})
	elseif action == "BuyPet" then
		local ok, msg = ProgressionService.BuyPet(player, arg1)
		local profile = ProgressionService.GetProfile(player)
		st.Fragments = profile.Fragments
		st.EquippedPetId = profile.EquippedPetId
		player:SetAttribute("EquippedPetId", st.EquippedPetId or "")
		pushState(player, {
			BannerMessage = msg,
			LobbyStoreNotice = { Kind = "Pet", Ok = ok, Message = msg },
		})
	elseif action == "EquipPet" then
		local ok, msg = ProgressionService.EquipPet(player, if arg1 == "" then nil else arg1)
		local profile = ProgressionService.GetProfile(player)
		st.EquippedPetId = profile.EquippedPetId
		player:SetAttribute("EquippedPetId", st.EquippedPetId or "")
		pushState(player, {
			BannerMessage = msg,
			LobbyStoreNotice = { Kind = "Pet", Ok = ok, Message = msg },
		})
	elseif action == "SyncProfile" then
		pushState(player)
	end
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

	local lobbySpawnSurface = Vector3.new(
		Config.Game.LobbyPosition.X,
		Config.Game.LobbyPosition.Y - 5,
		Config.Game.LobbyPosition.Z - 18
	)
	local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and st.InRun and st.Downed then
		-- Mantener al jugador caído en modo espectador seguro hasta ser rescatado
		char:SetAttribute("InvulnerableUntil", math.huge)
		teleportPlayer(player, lobbySpawnSurface)
	elseif root and not st.InRun then
		-- Aterrizar sobre LobbySpawn si el personaje apareció en el aire o lejos del Lobby antes de aplicar la skin
		if
			root.Position.Y < 0.5
			or root.Position.Y > 10
			or math.abs(root.Position.X - Config.Game.LobbyPosition.X) > 36
			or math.abs(root.Position.Z - Config.Game.LobbyPosition.Z) > 36
		then
			teleportPlayer(player, lobbySpawnSurface)
		end
	end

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
		narutoArcState.StageId = NarutoArcRegistry.PAIN_STAGE_ID
		runState.UniverseId = "Naruto"
		runState.TotalRounds = getTotalRounds()
		mapRefs.RiftPrompt.ObjectText = activeUniverse.DisplayName

		st.InRun = true
		if not Characters[st.CharacterId] or not Characters[st.CharacterId].KitModule then
			st.CharacterId = Config.Hero.DefaultCharacterId
		end
		local painDef, painStageModel = ensureActiveArcStage()
		if painDef.IsNonLinear and painDef.LoadChamber and painDef.BossTemplateId then
			painDef.LoadChamber(painStageModel, painDef.BossTemplateId, getActiveFinalBossRound())
			narutoArcState.CurrentTemplateId = painDef.BossTemplateId
			narutoArcState.VisitedTemplates[painDef.BossTemplateId] = true
		end
		painDef.ApplyLighting()
		HeroRuntime.Start(player, st.CharacterId)
		HeroRuntime.EnsureMinLevel(player, Config.Hero.MaxLevel)
		applyPlayerCharacterStats(player, true)
		local bossRound = getActiveFinalBossRound()
		teleportPlayer(player, getActiveZoneEntryPos(bossRound))
		if not runState.Active then
			startRound(bossRound)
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
	local profile = ProgressionService.LoadProfile(player)
	local st = getOrCreateState(player)
	st.Fragments = profile.Fragments
	st.BestRound = profile.BestRound
	st.EquippedSkins = table.clone(profile.EquippedSkins)
	st.EquippedPetId = profile.EquippedPetId
	if Characters[profile.EquippedCharacterId] and Characters[profile.EquippedCharacterId].KitModule then
		st.CharacterId = profile.EquippedCharacterId
	end
	player:SetAttribute("EquippedPetId", st.EquippedPetId or "")
	player:SetAttribute("IsDowned", false)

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
	pendingRiftPlayers[player] = nil
	PartyService.LeaveParty(player)
	ShopNpcService.ClearPlayer(player)
	if isInRun(player) or (playerStates[player] and playerStates[player].InRun) then
		endRunDefeat(player, true)
	else
		resetPlayerRunState(player)
	end
	ProgressionService.UnloadProfile(player)
	playerStates[player] = nil
end)

game:BindToClose(function()
	ProgressionService.SaveAllProfiles()
end)
