--!strict
-- Servidor principal: controla la Grieta, Rondas, Habilidad del personaje y Tienda entre salas

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local AssetRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AssetRegistry"))
local MapBuilder = require(script.Parent:WaitForChild("MapBuilder"))
local EnemyService = require(script.Parent:WaitForChild("EnemyService"))

-- Inicializar carpetas de assets predefinidos sin sobrescribir modelos existentes en Studio
AssetRegistry.EnsureAssetFolders()

-- Crear carpeta de Remotes
local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
remotes.Parent = ReplicatedStorage

local castAbilityRemote = Instance.new("RemoteEvent")
castAbilityRemote.Name = "CastAbility"
castAbilityRemote.Parent = remotes

local abilityEffectRemote = Instance.new("RemoteEvent")
abilityEffectRemote.Name = "AbilityEffect"
abilityEffectRemote.Parent = remotes

local buyShopItemRemote = Instance.new("RemoteEvent")
buyShopItemRemote.Name = "BuyShopItem"
buyShopItemRemote.Parent = remotes

local nextRoundRemote = Instance.new("RemoteEvent")
nextRoundRemote.Name = "NextRound"
nextRoundRemote.Parent = remotes

local stateUpdateRemote = Instance.new("RemoteEvent")
stateUpdateRemote.Name = "GameStateUpdate"
stateUpdateRemote.Parent = remotes

-- Construir mapa
local mapRefs = MapBuilder.Build()

-- Estado por jugador
type PlayerState = {
	InRun: boolean,
	RunGold: number,
	Fragments: number,
	DamageMult: number,
	CooldownMult: number,
	MaxHPBonus: number,
	LastCastTime: number,
	BestRound: number,
}

local playerStates: { [Player]: PlayerState } = {}

-- Estado global de la sala/arena de la demo
local runState = {
	Active = false,
	Phase = "Lobby", -- "Lobby" | "Combat" | "Boss" | "Shop"
	Round = 0,
	EnemiesToKill = 0,
	EnemiesKilled = 0,
	EnemiesSpawned = 0,
	BossHealth = 0,
	BossMaxHealth = 0,
	BossName = "",
}

local function getOrCreateState(player: Player): PlayerState
	local st = playerStates[player]
	if not st then
		st = {
			InRun = false,
			RunGold = 0,
			Fragments = 0,
			DamageMult = 1.0,
			CooldownMult = 1.0,
			MaxHPBonus = 0,
			LastCastTime = 0,
			BestRound = 0,
		}
		playerStates[player] = st
	end
	return st
end

local function pushState(player: Player, extra: { [string]: any }?)
	local st = getOrCreateState(player)
	local payload: { [string]: any } = {
		InRun = st.InRun,
		RunGold = st.RunGold,
		Fragments = st.Fragments,
		DamageMult = st.DamageMult,
		CooldownMult = st.CooldownMult,
		BestRound = st.BestRound,
		Phase = runState.Phase,
		Round = runState.Round,
		EnemiesKilled = runState.EnemiesKilled,
		EnemiesToKill = runState.EnemiesToKill,
		BossHealth = runState.BossHealth,
		BossMaxHealth = runState.BossMaxHealth,
		BossName = runState.BossName,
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
	if hum then
		hum.MaxHealth = Config.Game.BasePlayerHealth + st.MaxHPBonus
		hum.WalkSpeed = Config.Game.BaseWalkSpeed
		if fullHeal then
			hum.Health = hum.MaxHealth
		end
	end
end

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

local startRound: (roundNum: number) -> ()

local function endRunDefeat(player: Player)
	local st = getOrCreateState(player)
	local lostGold = st.RunGold
	local reachedRound = runState.Round

	-- Reiniciar todo lo temporal de la run (se conservan los Fragmentos)
	st.InRun = false
	st.RunGold = 0
	st.DamageMult = 1.0
	st.CooldownMult = 1.0
	st.MaxHPBonus = 0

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
		setNextPortalEnabled(false)
	end

	pushState(player, {
		DefeatNotice = {
			ReachedRound = reachedRound,
			LostGold = lostGold,
			FragmentsKept = st.Fragments,
		},
	})
end

local function spawnBossForRound(roundNum: number)
	runState.Phase = "Boss"
	local bossPos = Config.Game.ArenaCenter + Vector3.new(0, 0, -28)
	local bossModel = EnemyService.SpawnEnemy(true, roundNum, bossPos, function(_, _)
		-- Jefe derrotado: dar recompensa y abrir Tienda Entre Salas
		runState.BossHealth = 0
		runState.Phase = "Shop"
		setNextPortalEnabled(true)

		for _, player in ipairs(Players:GetPlayers()) do
			local st = getOrCreateState(player)
			if st.InRun then
				st.RunGold += math.floor(Config.Rounds.BossEnemy.GoldReward * (1 + (roundNum - 1) * 0.25))
				st.Fragments += Config.Rounds.BossEnemy.FragmentReward
				if roundNum > st.BestRound then
					st.BestRound = roundNum
				end
			end
		end

		broadcastState({ BannerMessage = "¡JEFE DERROTADO! Compra mejoras o cruza la grieta." })
	end)

	local hum = bossModel:FindFirstChildOfClass("Humanoid")
	if hum then
		runState.BossName = Config.Rounds.BossEnemy.Name .. " (Ronda " .. roundNum .. ")"
		runState.BossMaxHealth = hum.MaxHealth
		runState.BossHealth = hum.Health
		hum.HealthChanged:Connect(function(hp)
			runState.BossHealth = math.max(0, math.floor(hp))
			broadcastState()
		end)
	end

	broadcastState({ BannerMessage = "¡APARECIÓ EL JEFE DE LA SALA!" })
end

startRound = function(roundNum: number)
	EnemyService.ClearAll()
	setNextPortalEnabled(false)

	runState.Active = true
	runState.Phase = "Combat"
	runState.Round = roundNum
	runState.EnemiesToKill = Config.Rounds.EnemiesPerRoundBase
		+ (roundNum - 1) * Config.Rounds.EnemiesPerRoundIncrement
	runState.EnemiesKilled = 0
	runState.EnemiesSpawned = 0
	runState.BossHealth = 0
	runState.BossMaxHealth = 0
	runState.BossName = ""

	broadcastState({ BannerMessage = "RONDA " .. roundNum .. " — ¡Derrota a los enemigos!" })

	-- Generador progresivo de enemigos comunes
	task.spawn(function()
		local thisRound = roundNum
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
						end
					end

					if runState.EnemiesKilled >= runState.EnemiesToKill and runState.Phase == "Combat" then
						spawnBossForRound(thisRound)
					else
						broadcastState()
					end
				end)
			end
			task.wait(Config.Rounds.SpawnInterval)
		end
	end)
end

-- Entrar a la Grieta desde el Lobby
mapRefs.RiftPrompt.Triggered:Connect(function(player: Player)
	local st = getOrCreateState(player)
	st.InRun = true
	st.RunGold = 0
	st.DamageMult = 1.0
	st.CooldownMult = 1.0
	st.MaxHPBonus = 0

	applyPlayerCharacterStats(player, true)
	teleportPlayer(player, Config.Game.ArenaCenter + Vector3.new(0, 0, 26))

	if not runState.Active then
		startRound(1)
	else
		pushState(player)
	end
end)

-- Pasar a la siguiente ronda (desde portal o botón en tienda)
local function handleNextRoundRequest(player: Player)
	local st = getOrCreateState(player)
	if not st.InRun or runState.Phase ~= "Shop" then
		return
	end
	startRound(runState.Round + 1)
end

mapRefs.NextRoundPrompt.Triggered:Connect(handleNextRoundRequest)
nextRoundRemote.OnServerEvent:Connect(handleNextRoundRequest)

-- Comprar ítem en la Tienda Entre Salas (temporal para la run)
buyShopItemRemote.OnServerEvent:Connect(function(player: Player, itemId: unknown)
	if typeof(itemId) ~= "string" then
		return
	end
	local st = getOrCreateState(player)
	if not st.InRun or runState.Phase ~= "Shop" then
		return
	end

	local chosenItem = nil
	for _, item in ipairs(Config.ShopItems) do
		if item.Id == itemId then
			chosenItem = item
			break
		end
	end
	if not chosenItem then
		return
	end
	if st.RunGold < chosenItem.Cost then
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

-- Habilidad Principal Única: "Corte Dimensional"
castAbilityRemote.OnServerEvent:Connect(function(player: Player, rawDir: unknown)
	if typeof(rawDir) ~= "Vector3" then
		return
	end
	local dir = rawDir :: Vector3
	if dir.Magnitude < 0.01 then
		return
	end
	-- Mantener el disparo paralelo al suelo para jugabilidad fluida en 3ra persona
	local flatDir = Vector3.new(dir.X, 0, dir.Z)
	if flatDir.Magnitude < 0.01 then
		return
	end
	flatDir = flatDir.Unit

	local st = getOrCreateState(player)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not root or not hum or hum.Health <= 0 then
		return
	end

	local effectiveCd = Config.Ability.BaseCooldown * st.CooldownMult
	local now = os.clock()
	if now - st.LastCastTime < effectiveCd * 0.92 then
		return
	end
	st.LastCastTime = now

	local origin = root.Position + flatDir * 3.5
	local damage = math.floor(Config.Ability.BaseDamage * st.DamageMult)

	-- Notificar a clientes para renderizar VFX de la onda
	abilityEffectRemote:FireAllClients("Cast", {
		Origin = origin,
		Direction = flatDir,
		Range = Config.Ability.ProjectileRange,
		Speed = Config.Ability.ProjectileSpeed,
		Cooldown = effectiveCd,
		CasterUserId = player.UserId,
	})

	-- Trayectoria del proyectil en servidor (atraviesa y golpea a cada enemigo una vez)
	task.spawn(function()
		local hitEnemies: { [Model]: boolean } = {}
		local traveled = 0
		local stepTime = 0.03
		local stepDist = Config.Ability.ProjectileSpeed * stepTime

		while traveled < Config.Ability.ProjectileRange do
			local currentPos = origin + flatDir * traveled
			for _, enemy in ipairs(EnemyService.GetActiveEnemies()) do
				if not hitEnemies[enemy] and enemy.Parent then
					local eRoot = enemy:FindFirstChild("HumanoidRootPart") :: BasePart?
					local eHum = enemy:FindFirstChildOfClass("Humanoid")
					if eRoot and eHum and eHum.Health > 0 then
						local isBoss = enemy:GetAttribute("IsBoss") == true
						local hitRadius = Config.Ability.HitRadius + (isBoss and 2.5 or 0)
						local distXZ = (Vector3.new(eRoot.Position.X, 0, eRoot.Position.Z)
							- Vector3.new(currentPos.X, 0, currentPos.Z)).Magnitude
						if distXZ <= hitRadius then
							hitEnemies[enemy] = true
							eHum:TakeDamage(damage)
							-- Empuje ligero
							if not isBoss then
								eRoot.AssemblyLinearVelocity += flatDir * Config.Ability.Knockback
							end
							abilityEffectRemote:FireAllClients("Hit", {
								Position = eRoot.Position + Vector3.new(0, 2.5, 0),
								Damage = damage,
							})
						end
					end
				end
			end

			traveled += stepDist
			task.wait(stepTime)
		end
	end)
end)

-- Conexión de jugadores y manejo de muerte
Players.PlayerAdded:Connect(function(player: Player)
	getOrCreateState(player)

	player.CharacterAdded:Connect(function(char: Model)
		task.wait(0.1)
		applyPlayerCharacterStats(player, true)
		pushState(player)

		local hum = char:WaitForChild("Humanoid") :: Humanoid
		hum.Died:Connect(function()
			local st = getOrCreateState(player)
			if st.InRun then
				endRunDefeat(player)
			end
		end)
	end)
end)

Players.PlayerRemoving:Connect(function(player: Player)
	local st = playerStates[player]
	if st and st.InRun then
		st.InRun = false
	end
	playerStates[player] = nil
end)
