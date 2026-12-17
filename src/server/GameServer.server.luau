--!strict
-- Servidor principal: controla la Grieta, las 5 Salas (4 Antesalas + Jefe Final), Tienda (Ítems + Aumentos)
-- y delega el combate de héroes a CombatService / HeroRuntime.
-- [Cambio documentado — Rol 2 en coordinación con Rol 1] Se reemplazó la habilidad única de demo por el
-- despacho modular de CombatService, XP/niveles 1->15, compra de Aumentos e Ítems Anime, y estructura de 5 salas.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local VorakConfig = require(Shared:WaitForChild("VorakConfig"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local AbilityMath = require(Shared:WaitForChild("AbilityMath"))
local Characters = require(Shared:WaitForChild("Definitions"):WaitForChild("Characters"))
local Items = require(Shared:WaitForChild("Definitions"):WaitForChild("Items"))
local Augments = require(Shared:WaitForChild("Definitions"):WaitForChild("Augments"))
local Universes = require(Shared:WaitForChild("Definitions"):WaitForChild("Universes"))

local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local EnemyService = require(script.Parent:WaitForChild("EnemyService"))
local Services = script.Parent:WaitForChild("Services")
local CombatService = require(Services:WaitForChild("CombatService"))
local HeroRuntime = require(Services:WaitForChild("Combat"):WaitForChild("HeroRuntime"))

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

local selectCharacterRemote = Instance.new("RemoteEvent")
selectCharacterRemote.Name = "SelectCharacter"
selectCharacterRemote.Parent = remotes

local stateUpdateRemote = Instance.new("RemoteEvent")
stateUpdateRemote.Name = "GameStateUpdate"
stateUpdateRemote.Parent = remotes

-- Construir mapa
local mapRefs = MapBuilder.Build()

-- Universo activo por defecto (JJK para el MVP inicial)
local ACTIVE_UNIVERSE_ID = "JJK"
local activeUniverse = Universes[ACTIVE_UNIVERSE_ID]

-- Estado por jugador
type PlayerState = {
	InRun: boolean,
	CharacterId: string,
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

-- Estado global de la incursión (4 Antesalas + Sala 5 Jefe Final)
local runState = {
	Active = false,
	Phase = "Lobby", -- "Lobby" | "Combat" | "Boss" | "Shop"
	Round = 0,
	TotalRounds = activeUniverse.TotalRounds,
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

local function pushState(player: Player, extra: { [string]: any }?)
	local st = getOrCreateState(player)
	local payload: { [string]: any } = {
		InRun = st.InRun,
		CharacterId = st.CharacterId,
		RunGold = st.RunGold,
		Fragments = st.Fragments,
		DamageMult = st.DamageMult,
		CooldownMult = st.CooldownMult,
		EquippedItems = st.EquippedItems,
		BestRound = st.BestRound,
		Phase = runState.Phase,
		Round = runState.Round,
		TotalRounds = runState.TotalRounds,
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
	local baseSpeed = if charDef then charDef.BaseWalkSpeed else Config.Game.BaseWalkSpeed

	hum.MaxHealth = newMax
	hum.WalkSpeed = baseSpeed + st.WalkSpeedBonus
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

local function setNextPortalEnabled(enabled: boolean)
	local core = mapRefs.NextRoundPortal:FindFirstChild("PortalCore") :: BasePart?
	if core then
		core.Transparency = enabled and 0.15 or 1
	end
	mapRefs.NextRoundPrompt.Enabled = enabled
end

local function getRandomArenaSpawnPos(): Vector3
	local angle = math.random() * math.pi * 2
	local dist = math.random(22, Config.Game.ArenaRadius - 10)
	return Config.Game.ArenaCenter + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
end

local function resetPlayerRunState(player: Player)
	local st = getOrCreateState(player)
	st.InRun = false
	st.RunGold = 0
	st.DamageMult = 1.0
	st.CooldownMult = 1.0
	st.MaxHPBonus = 0
	st.WalkSpeedBonus = 0
	st.EquippedItems = {}
	CombatService.CleanupPlayer(player)
end

local startRound: (roundNum: number) -> ()

local function endRunDefeat(player: Player)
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
		runState.Active = false
		runState.Phase = "Lobby"
		runState.Round = 0
		runState.IsFinalBoss = false
		setNextPortalEnabled(false)
	end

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
	runState.Active = false
	runState.Phase = "Lobby"
	runState.Round = 0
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
	local bossPos = Config.Game.ArenaCenter + Vector3.new(0, 0, -28)
	local useVorakBoss = isFinal and ACTIVE_UNIVERSE_ID == "JJK"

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
	else
		bossModel = EnemyService.SpawnEnemy(true, effectiveScaleRound, bossPos, function(_, _)
			if not runState.Active or runState.Round ~= roundNum then
				return
			end

			local roomScale = 1 + (roundNum - 1) * Config.Hero.XpRoomScale
			local bossXp = math.floor(Config.Hero.XpPerBossKill * roomScale)

			for _, player in ipairs(Players:GetPlayers()) do
				local st = getOrCreateState(player)
				if st.InRun then
					st.RunGold += math.floor(Config.Rounds.BossEnemy.GoldReward * (1 + (roundNum - 1) * 0.35))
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
		end)
	end

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		local titlePrefix = if isFinal then "JEFE FINAL: " else "MINIJEFE: "
		local displayBossName = if useVorakBoss then VorakConfig.Identity.DisplayName else Config.Rounds.BossEnemy.Name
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
		elseif isFinal then "¡SALA FINAL — DERROTA AL JEFE FINAL CON TU KIT AL MÁXIMO!"
		else string.format("¡MINIJEFE DE LA ANTESALA %d!", roundNum)
	broadcastState({ BannerMessage = msg })
end

startRound = function(roundNum: number)
	EnemyService.ClearAll()
	setNextPortalEnabled(false)

	runState.Active = true
	runState.Round = roundNum
	runState.TotalRounds = activeUniverse.TotalRounds
	runState.EnemiesKilled = 0
	runState.EnemiesSpawned = 0
	runState.BossHealth = 0
	runState.BossMaxHealth = 0
	runState.BossName = ""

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
	runState.EnemiesToKill = Config.Rounds.EnemiesPerRoundBase
		+ (roundNum - 1) * Config.Rounds.EnemiesPerRoundIncrement

	broadcastState({
		BannerMessage = string.format(
			"ANTESALA %d / %d — ¡Derrota a los enemigos!",
			roundNum,
			activeUniverse.FinalBossRound - 1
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
				EnemyService.SpawnEnemy(false, thisRound, getRandomArenaSpawnPos(), function(enemyModel, _)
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
						if isMiniBossRound(thisRound) then
							spawnBossForRound(thisRound, false)
						else
							finishAntechamber(thisRound)
						end
					else
						broadcastState()
					end
				end)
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
	applyPlayerCharacterStats(player, true)
	pushState(player, { BannerMessage = "Héroe seleccionado: " .. charDef.Name })
end)

-- Entrar a la Grieta desde el Lobby
mapRefs.RiftPrompt.Triggered:Connect(function(player: Player)
	local st = getOrCreateState(player)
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
	teleportPlayer(player, Config.Game.ArenaCenter + Vector3.new(0, 0, 26))

	if not runState.Active then
		startRound(1)
	else
		pushState(player)
	end
end)

-- Pasar a la siguiente sala (desde portal o botón en tienda)
local function handleNextRoundRequest(player: Player)
	local st = getOrCreateState(player)
	if not st.InRun or runState.Phase ~= "Shop" then
		return
	end
	startRound(runState.Round + 1)
end

mapRefs.NextRoundPrompt.Triggered:Connect(handleNextRoundRequest)
nextRoundRemote.OnServerEvent:Connect(handleNextRoundRequest)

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
		teleportPlayer(player, Config.Game.ArenaCenter + Vector3.new(0, 0, 26))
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
	resetPlayerRunState(player)
	playerStates[player] = nil
end)
