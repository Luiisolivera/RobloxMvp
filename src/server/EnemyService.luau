--!strict
-- Creación y lógica de IA básica para NPCs enemigos y Jefes de sala

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local ArenaMath = require(Shared:WaitForChild("ArenaMath"))
local Config = require(Shared:WaitForChild("Config"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local Enemies = require(Shared:WaitForChild("Definitions"):WaitForChild("Enemies"))
local MidRankDemonConfig = require(Shared:WaitForChild("Configs"):WaitForChild("MidRankDemonConfig"))
local EnemiesFolder = script.Parent:WaitForChild("Enemies")
local VorakController = require(EnemiesFolder:WaitForChild("Vorak"):WaitForChild("VorakController"))
local VaelController = require(EnemiesFolder:WaitForChild("Vael"):WaitForChild("VaelController"))
local VettoController = require(EnemiesFolder:WaitForChild("Vetto"):WaitForChild("VettoController"))
local AppearanceService = require(script.Parent:WaitForChild("Services"):WaitForChild("AppearanceService"))
local MidRankDemonService = require(EnemiesFolder:WaitForChild("MidRankDemon"):WaitForChild("MidRankDemonService"))
local CombatUtil = require(script.Parent:WaitForChild("Services"):WaitForChild("Combat"):WaitForChild("CombatUtil"))

local KabutoConfig = require(Shared.Configs.KabutoConfig)
local EsoConfig = require(Shared.Configs.EsoConfig)
local HornedFighterConfig = require(Shared.Configs.HornedFighterConfig)
local KechizuConfig = require(Shared.Configs.KechizuConfig)
local ZabuzaConfig = require(Shared.Configs.ZabuzaConfig)
local ZabuzaAttack = require(EnemiesFolder.Zabuza.ZabuzaAttack)
local KimimaroConfig = require(Shared.Configs.KimimaroConfig)
local KimimaroAttack = require(EnemiesFolder.Kimimaro.KimimaroAttack)
local ObitoConfig = require(Shared.Configs.ObitoConfig)
local EnemyService = {}

local enemiesFolder: Folder
local activeEnemies: { Model } = {}
local activeVorakBosses: { VorakController.VorakInstance } = {}
local activeVaelBosses: { VaelController.VaelInstance } = {}
local activeVettoMiniBosses: { VettoController.VettoInstance } = {}
local activeMidRankDemons: { MidRankDemonService.DemonInstance } = {}

local function getEnemiesFolder(): Folder
	if not enemiesFolder or not enemiesFolder.Parent then
		local existing = workspace:FindFirstChild("ActiveEnemies")
		if existing and existing:IsA("Folder") then
			enemiesFolder = existing
		else
			enemiesFolder = Instance.new("Folder")
			enemiesFolder.Name = "ActiveEnemies"
			enemiesFolder.Parent = workspace
		end
	end
	return enemiesFolder
end

local function weldParts(part0: BasePart, part1: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

local function createHealthBar(head: BasePart, displayName: string, isBoss: boolean): (TextLabel, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthGui"
	gui.Size = isBoss and UDim2.new(0, 170, 0, 44) or UDim2.new(0, 120, 0, 34)
	gui.StudsOffset = Vector3.new(0, isBoss and 3.4 or 2.4, 0)
	gui.AlwaysOnTop = true
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = displayName
	nameLabel.TextColor3 = isBoss and Color3.fromRGB(255, 110, 110) or Color3.fromRGB(235, 235, 255)
	nameLabel.TextStrokeTransparency = 0.25
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.Parent = gui

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, 0, 0.36, 0)
	barBg.Position = UDim2.new(0, 0, 0.56, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	barBg.BorderSizePixel = 0
	barBg.Parent = gui

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(0, 4)
	bgCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = isBoss and Color3.fromRGB(255, 55, 75) or Color3.fromRGB(190, 80, 255)
	fill.BorderSizePixel = 0
	fill.Parent = barBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 4)
	fillCorner.Parent = fill

	return nameLabel, fill
end

local function getCommonEnemyTemplate(): Model?
	return AssetRegistry.GetEnemyTemplate("CommonEnemy")
end

local function prepareTemplateEnemy(
	template: Model,
	modelName: string,
	spawnPos: Vector3,
	maxHealth: number,
	walkSpeed: number
): (Model?, BasePart?, BasePart?, Humanoid?)
	local model = template:Clone()
	model.Name = modelName

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) :: BasePart?
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil, nil, nil, nil
	end

	local headPart = model:FindFirstChild("Head")
	local head: BasePart = if headPart and headPart:IsA("BasePart") then headPart else root

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			if desc ~= root then
				desc.CanCollide = false
			end
		elseif desc:IsA("BaseScript") then
			desc:Destroy()
		end
	end

	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth
	humanoid.WalkSpeed = walkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	model.PrimaryPart = root
	local yOffset = math.max(3, humanoid.HipHeight + root.Size.Y * 0.5)
	model:PivotTo(CFrame.new(spawnPos + Vector3.new(0, yOffset, 0)))

	return model, root, head, humanoid
end

type SpawnEnemyConfig = {
	Name: string,
	BaseHealth: number,
	BaseDamage: number,
	DamageType: Types.DamageType?,
	WalkSpeed: number,
	AttackRange: number,
	AttackCooldown: number,
	GoldReward: number,
	Color: Color3,
	HealthScalePerRound: number,
	DamageScalePerRound: number,
}

local function spawnConfiguredEnemy(
	isBoss: boolean,
	roundNum: number,
	spawnPos: Vector3,
	stats: SpawnEnemyConfig,
	templateName: string?,
	appearance: Types.AppearanceDef?,
	archetypeId: string?,
	onDied: (enemy: Model, isBoss: boolean) -> (),
	arenaBounds: ArenaMath.Bounds?
): Model
	local scale = isBoss and 1.75 or 1.0
	local healthMult = math.pow(stats.HealthScalePerRound, math.max(0, roundNum - 1))
	local damageMult = math.pow(stats.DamageScalePerRound, math.max(0, roundNum - 1))

	local maxHealth = math.floor(stats.BaseHealth * healthMult)
	local attackDamage = math.floor(stats.BaseDamage * damageMult)
	local modelName = if archetypeId
		then (archetypeId .. "_R" .. roundNum)
		else (isBoss and ("Boss_R" .. roundNum) or ("Enemy_R" .. roundNum))

	local optModel: Model? = nil
	local optRoot: BasePart? = nil
	local optHead: BasePart? = nil
	local optHumanoid: Humanoid? = nil
	local core: BasePart? = nil

	local resolvedTemplate: Model? = if archetypeId == KabutoConfig.Id
		then require(EnemiesFolder.Kabuto.KabutoBuilder).GetTemplate()
		elseif archetypeId == EsoConfig.Id
		then require(EnemiesFolder.Eso.EsoBuilder).GetTemplate()
		elseif archetypeId == HornedFighterConfig.Id
		then require(EnemiesFolder.HornedFighter.HornedFighterBuilder).GetTemplate()
		elseif archetypeId == KechizuConfig.Id
		then require(EnemiesFolder.Kechizu.KechizuBuilder).GetTemplate()
		elseif archetypeId == ZabuzaConfig.Id
		then require(EnemiesFolder.Zabuza.ZabuzaBuilder).GetTemplate()
		elseif archetypeId == KimimaroConfig.Id
		then require(EnemiesFolder.Kimimaro.KimimaroBuilder).GetTemplate()
		elseif archetypeId == ObitoConfig.Id
		then require(EnemiesFolder.Obito.ObitoBuilder).GetTemplate()
		elseif templateName and templateName ~= ""
		then (function(): Model?
			local found = AssetRegistry.GetEnemyTemplate(templateName)
			if found then
				return found
			end
			local stored = game:GetService("ServerStorage"):FindFirstChild(templateName)
			if stored and stored:IsA("Model") then
				return stored
			end
			return nil
		end)()
		elseif not isBoss then getCommonEnemyTemplate()
		else nil

	if resolvedTemplate then
		local preparedModel, preparedRoot, preparedHead, preparedHum =
			prepareTemplateEnemy(resolvedTemplate, modelName, spawnPos, maxHealth, stats.WalkSpeed)
		if preparedModel and preparedRoot and preparedHead and preparedHum then
			optModel = preparedModel
			optRoot = preparedRoot
			optHead = preparedHead
			optHumanoid = preparedHum
		end
	end

	if not optModel then
		local builtModel = Instance.new("Model")
		builtModel.Name = modelName

		local rootPart = Instance.new("Part")
		rootPart.Name = "HumanoidRootPart"
		rootPart.Size = Vector3.new(2, 2, 1) * scale
		rootPart.Position = spawnPos + Vector3.new(0, 3.2 * scale, 0)
		rootPart.Transparency = 1
		rootPart.CanCollide = false
		rootPart.Parent = builtModel

		local torso = Instance.new("Part")
		torso.Name = "Torso"
		torso.Size = Vector3.new(2.2, 2.2, 1.2) * scale
		torso.CFrame = rootPart.CFrame
		torso.Color = Color3.fromRGB(28, 24, 38)
		torso.Material = Enum.Material.SmoothPlastic
		torso.Parent = builtModel
		weldParts(rootPart, torso)

		-- Núcleo neón en el pecho
		local corePart = Instance.new("Part")
		corePart.Name = "EnergyCore"
		corePart.Size = Vector3.new(1.0, 1.0, 1.3) * scale
		corePart.CFrame = torso.CFrame
		corePart.Color = stats.Color
		corePart.Material = Enum.Material.Neon
		corePart.CanCollide = false
		corePart.Parent = builtModel
		weldParts(torso, corePart)
		core = corePart

		local headPart = Instance.new("Part")
		headPart.Name = "Head"
		headPart.Size = Vector3.new(1.5, 1.5, 1.5) * scale
		headPart.CFrame = torso.CFrame * CFrame.new(0, 1.9 * scale, 0)
		headPart.Color = Color3.fromRGB(36, 30, 48)
		headPart.Material = Enum.Material.SmoothPlastic
		headPart.Parent = builtModel
		weldParts(torso, headPart)

		-- Visor / ojos neón
		local eyes = Instance.new("Part")
		eyes.Name = "Eyes"
		eyes.Size = Vector3.new(1.1, 0.35, 0.25) * scale
		eyes.CFrame = headPart.CFrame * CFrame.new(0, 0.1 * scale, -0.72 * scale)
		eyes.Color = stats.Color
		eyes.Material = Enum.Material.Neon
		eyes.CanCollide = false
		eyes.Parent = builtModel
		weldParts(headPart, eyes)

		-- Brazos y piernas simples para silueta de personaje
		local limbs = {
			{ name = "LeftArm", offset = Vector3.new(-1.6, 0, 0), size = Vector3.new(0.85, 2.0, 0.85) },
			{ name = "RightArm", offset = Vector3.new(1.6, 0, 0), size = Vector3.new(0.85, 2.0, 0.85) },
			{ name = "LeftLeg", offset = Vector3.new(-0.6, -2.0, 0), size = Vector3.new(0.9, 2.0, 0.9) },
			{ name = "RightLeg", offset = Vector3.new(0.6, -2.0, 0), size = Vector3.new(0.9, 2.0, 0.9) },
		}
		for _, info in ipairs(limbs) do
			local limb = Instance.new("Part")
			limb.Name = info.name
			limb.Size = info.size * scale
			limb.CFrame = torso.CFrame * CFrame.new(info.offset * scale)
			limb.Color = Color3.fromRGB(32, 28, 42)
			limb.Material = Enum.Material.SmoothPlastic
			limb.CanCollide = false
			limb.Parent = builtModel
			weldParts(torso, limb)
		end

		if isBoss then
			local aura = Instance.new("PointLight")
			aura.Color = stats.Color
			aura.Brightness = 2.5
			aura.Range = 20
			aura.Parent = torso
		end

		local hum = Instance.new("Humanoid")
		hum.MaxHealth = maxHealth
		hum.Health = maxHealth
		hum.WalkSpeed = stats.WalkSpeed
		hum.HipHeight = 2.0 * scale
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.Parent = builtModel

		optModel = builtModel
		optRoot = rootPart
		optHead = headPart
		optHumanoid = hum
	end

	local model = optModel :: Model
	local root = optRoot :: BasePart
	local head = optHead :: BasePart
	local humanoid = optHumanoid :: Humanoid

	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsBoss", isBoss)
	if archetypeId then
		model:SetAttribute("ArchetypeId", archetypeId)
	end
	model:SetAttribute("GoldReward", math.floor(stats.GoldReward * (1 + (roundNum - 1) * 0.25)))

	if appearance then
		AppearanceService.ApplyToHumanoid(humanoid, appearance)
	end

	local _, healthFill = createHealthBar(head, stats.Name .. (isBoss and (" [R" .. roundNum .. "]") or ""), isBoss)
	humanoid.HealthChanged:Connect(function(newHp)
		local ratio = math.clamp(newHp / humanoid.MaxHealth, 0, 1)
		healthFill.Size = UDim2.fromScale(ratio, 1)
	end)

	model.PrimaryPart = root
	model.Parent = getEnemiesFolder()
	-- [Cambio documentado — Rol 2, Héroe Gojo] Fijar la autoridad de red en el servidor evita saltos visuales
	-- al desplazar enemigos con habilidades de control (Atracción Azul / Repulsión Roja).
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	table.insert(activeEnemies, model)

	local attackVFXRemote: UnreliableRemoteEvent? = nil
	local attackId = if archetypeId == KabutoConfig.Id then KabutoConfig.Model
		elseif archetypeId == EsoConfig.Id then EsoConfig.Model
		elseif archetypeId == HornedFighterConfig.Id then HornedFighterConfig.Model
		elseif archetypeId == KechizuConfig.Id then KechizuConfig.Model
		elseif archetypeId == ZabuzaConfig.Id then ZabuzaConfig.Model
		elseif archetypeId == KimimaroConfig.Id then KimimaroConfig.Model
		elseif archetypeId == ObitoConfig.Id then ObitoConfig.Model else archetypeId
	local castConfig = if attackId == ObitoConfig.Model then ObitoConfig
		elseif attackId == HornedFighterConfig.Model then HornedFighterConfig
		elseif attackId == KechizuConfig.Model then KechizuConfig
		elseif attackId == ZabuzaConfig.Model then ZabuzaConfig
		elseif attackId == KimimaroConfig.Model then KimimaroConfig
		elseif attackId == EsoConfig.Model then EsoConfig else nil
	if attackId == "DemonioBlanco" or attackId == KabutoConfig.Model or castConfig then
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local remote = remotes and remotes:FindFirstChild("EnemyAttackVFX")
		if remote and remote:IsA("UnreliableRemoteEvent") then
			attackVFXRemote = remote
		end
	end

	-- Cada encuentro conserva sus límites aunque la sala activa cambie después.
	local dragonBounds = if attackId == ZabuzaConfig.Model
		then ZabuzaAttack.ResolveArenaBounds(arenaBounds) else nil
	local kimimaroBounds = if attackId == KimimaroConfig.Model
		then KimimaroAttack.ResolveArenaBounds(arenaBounds) else nil
	local dead = false
	humanoid.Died:Connect(function()
		if dead then
			return
		end
		dead = true
		if attackId == ZabuzaConfig.Model and attackVFXRemote and root.Parent then
			attackVFXRemote:FireAllClients(attackId, root.CFrame, root.Position, true, false, "ZabuzaDeath", model)
		elseif attackId == KimimaroConfig.Model and attackVFXRemote and root.Parent then
			attackVFXRemote:FireAllClients(attackId, root.CFrame, root.Position, true, false, "KimimaroDeath", model)
		end
		local idx = table.find(activeEnemies, model)
		if idx then
			table.remove(activeEnemies, idx)
		end
		onDied(model, isBoss)
		task.delay(0.35, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end)

	-- Bucle de IA (perseguir al jugador más cercano y atacar cuerpo a cuerpo)
	-- [Cambio documentado — Rol 2, Héroe Gojo] Lee atributos escritos por StatusEffects:
	--   SpeedMult (0..1), AttackSpeedMult (0..1), DisplacedUntil (os.clock).
	task.spawn(function()
		local lastAttack = 0
		local lastZabuzaDragonAt = 0
		local lastZabuzaSilentAt = 0
		local lastZabuzaPrisonAt = 0
		local lastZabuzaMove = 0
		local lastKimimaroMove = 0
		local lastKimimaroWillowAt = 0
		local lastKimimaroCamelliaAt = 0
		local lastKimimaroTenFingerAt = 0
		local lastKimimaroBrackenAt = 0
		local kimimaroMoveIndex = 0
		local kimimaroPhase2 = false
		local kimimaroPendingPhase2Bracken = false
		local kimimaroAttacksDone = 0
		local nextFire = false
		local zabuzaMoveIndex = 0
		local zabuzaPhase2 = false
		local zabuzaPhase2Step = 0
		local zabuzaPhase2Moves = { 2, 1, 4, 3, 2, 4 }

		-- Ejecuta cualquiera de los ataques de Kimimaro (1=WillowDance, 2=CamelliaDance, 3=TenFingerBullets, 4=BrackenDance).
		local function executeKimimaroMove(
			moveId: number,
			aim: Vector3,
			delta: Vector3,
			targetRoot: BasePart,
			now: number,
			phaseAtkSpeedMult: number?
		)
			if not kimimaroBounds then return end
			lastKimimaroMove = moveId
			kimimaroAttacksDone += 1
			local clip, baseSpeed
			if moveId == 4 then
				lastKimimaroBrackenAt = now
				clip, baseSpeed = "BrackenDance", KimimaroConfig.BrackenDanceSpeed
			elseif moveId == 3 then
				lastKimimaroTenFingerAt = now
				clip, baseSpeed = "TenFingerBullets", KimimaroConfig.TenFingerSpeed
			elseif moveId == 2 then
				lastKimimaroCamelliaAt = now
				clip, baseSpeed = "CamelliaDance", KimimaroConfig.CamelliaDanceSpeed
			else
				lastKimimaroWillowAt = now
				clip, baseSpeed = "WillowDance", KimimaroConfig.WillowDanceSpeed
			end
			local speed = math.clamp(baseSpeed * (phaseAtkSpeedMult or 1), 0.25, 3)
			local cast: KimimaroConfig.CastPayload = {
				AttackId = kimimaroAttacksDone,
				StartTime = workspace:GetServerTimeNow(),
				Speed = speed,
				Phase2 = kimimaroPhase2,
				Bounds = kimimaroBounds,
			}
			-- Se conserva el octavo argumento del dragón y se identifica cada efecto independiente.
			local function send(event: string, cf: CFrame, target: Vector3, data: KimimaroConfig.CastPayload)
				if attackVFXRemote and model.Parent then
					attackVFXRemote:FireAllClients(attackId, cf, target, false, false, event, model, nil, data)
				end
			end
			local function cancel()
				if model.Parent then
					model:SetAttribute("KimimaroCancelledId", cast.AttackId)
					send(clip .. "Cancel", root.CFrame, root.Position, cast)
				end
			end
			model:SetAttribute("KimimaroCastClip", clip)
			model:SetAttribute("KimimaroAttackSpeed", speed)
			model:SetAttribute("KimimaroVulnerableUntil", 0)
			send(clip, root.CFrame, aim, cast)
			if moveId == 4 then
				KimimaroAttack.ExecuteBrackenDance(model, root, humanoid, delta, attackDamage, now, speed, cancel,
					function(zone: Vector3, radius: number, index: number, impact: number)
						local data = table.clone(cast)
						data.Index, data.At, data.Radius = index, impact, radius
						send("BrackenTargetZone", CFrame.new(zone), zone, data)
					end, kimimaroBounds)
			elseif moveId == 3 then
				KimimaroAttack.ExecuteTenFingerBullets(model, root, humanoid, delta, attackDamage, now, speed, cancel,
					targetRoot, kimimaroBounds, function(index: number, cf: CFrame, distances: {number}, offset: number)
						local data = table.clone(cast)
						data.Index, data.At, data.Distances = index, cast.StartTime + offset, distances
						send("TenFingerLock", cf, cf.Position, data)
					end)
			elseif moveId == 2 then
				KimimaroAttack.ExecuteCamelliaDance(model, root, humanoid, delta, attackDamage, now, speed, cancel, targetRoot)
			else
				KimimaroAttack.ExecuteWillowDance(model, root, humanoid, delta, attackDamage, now, speed, cancel, targetRoot)
			end
		end

		-- Ejecuta cualquiera de los 4 ataques de Zabuza (1=HeavySpinSlash, 2=SilentKill, 3=WaterPrison, 4=WaterDragon)
		-- compartiendo lógica entre los casteos a distancia (gap-closers) y la rotación cuerpo a cuerpo.
		local function executeZabuzaMove(
			moveId: number,
			aim: Vector3,
			delta: Vector3,
			targetRoot: BasePart,
			targetHum: Humanoid,
			now: number,
			speedMult: number,
			phaseSpeedMult: number,
			lungePrison: boolean
		)
			lastZabuzaMove = moveId
			-- Apuntado predictivo para que telegrafía del cliente y hitbox del servidor compartan la misma línea.
			if moveId == 4 and targetRoot:IsDescendantOf(workspace) then
				aim = ZabuzaAttack.PredictTargetPosition(
					root.Position, targetRoot, ZabuzaConfig.WaterDragonLaunchTime, ZabuzaConfig.WaterDragonSpeed, 16.0
				)
				local leadDelta = (aim - root.Position) * Vector3.new(1, 0, 1)
				if leadDelta.Magnitude > 0.01 then
					delta = leadDelta
					root.CFrame = CFrame.lookAlong(root.Position, delta)
				end
			elseif moveId == 1 and targetRoot:IsDescendantOf(workspace) then
				aim = ZabuzaAttack.PredictTargetPosition(
					root.Position, targetRoot, ZabuzaConfig.SlashHitTime, nil, 5.5
				)
				local leadDelta = (aim - root.Position) * Vector3.new(1, 0, 1)
				if leadDelta.Magnitude > 0.01 then
					delta = leadDelta
					root.CFrame = CFrame.lookAlong(root.Position, delta)
				end
			end

			local variant = if moveId == 2 then "SilentKill"
				elseif moveId == 3 then "WaterPrison"
				elseif moveId == 4 then "WaterDragon"
				else "HeavySpinSlash"
			if moveId ~= 4 and attackVFXRemote then
				attackVFXRemote:FireAllClients(attackId, root.CFrame, aim, false, false, variant, model)
			end

			if moveId == 4 then
				local bounds = assert(dragonBounds)
				local path = ZabuzaAttack.PlanWaterDragon(root.Position, delta, bounds)
				if not path then return end
				local pose = CFrame.lookAlong(path.Origin, path.Direction)
				humanoid.WalkSpeed = 0
				humanoid:MoveTo(root.Position)
				lastZabuzaDragonAt = now
				if attackVFXRemote then
					attackVFXRemote:FireAllClients(attackId, pose, path.EndPosition, false, false, variant, model, path)
				end
				task.spawn(function()
					local completed = ZabuzaAttack.FireWaterDragon(model, root, humanoid, path, bounds, attackDamage, now)
					if attackVFXRemote then
						local event = if completed then "WaterDragonImpact" else "WaterDragonCancel"
						attackVFXRemote:FireAllClients(attackId, pose, path.EndPosition, completed, false, event, model, path)
					end
				end)
				task.wait(ZabuzaConfig.WaterDragonDuration)
			elseif moveId == 3 then
				-- Tercer ataque: Prisión de Agua (lunge perseguidor continuo -> agarre -> prisión 2.4 s -> liberación).
				lastZabuzaPrisonAt = now
				local approachMult = if lungePrison then ZabuzaConfig.WaterPrisonLungeSpeedMult else 1.65
				local chaseDur = math.max(0.06, ZabuzaConfig.WaterPrisonGrabTime - 0.08)
				local chaseEnd = os.clock() + chaseDur
				while os.clock() < chaseEnd do
					if not model.Parent or humanoid.Health <= 0 then
						break
					end
					humanoid.WalkSpeed = stats.WalkSpeed * speedMult * phaseSpeedMult * approachMult
					if targetRoot:IsDescendantOf(workspace) and targetHum.Health > 0 then
						humanoid:MoveTo(targetRoot.Position)
					end
					task.wait(0.06)
				end
				humanoid.WalkSpeed = 0
				humanoid:MoveTo(root.Position)
				task.wait(math.max(0, ZabuzaConfig.WaterPrisonGrabTime - chaseDur))
				local grabDir = delta
				if targetRoot:IsDescendantOf(workspace) and targetHum.Health > 0 then
					local liveDelta = (targetRoot.Position - root.Position) * Vector3.new(1, 0, 1)
					if liveDelta.Magnitude > 0.01 then
						grabDir = liveDelta
						root.CFrame = CFrame.lookAlong(root.Position, grabDir)
					end
				end
				local grabModel, grabRoot, grabHum = ZabuzaAttack.FindWaterPrisonTarget(
					model, root, humanoid, grabDir, now
				)
				if grabModel and grabRoot and grabHum then
					model:SetAttribute(
						"ZabuzaPrisonUntil",
						workspace:GetServerTimeNow() + ZabuzaConfig.WaterPrisonDuration
					)
					ZabuzaAttack.HoldWaterPrison(
						model, root, humanoid, grabModel, grabRoot, grabHum,
						grabDir, attackDamage, now,
						function(spherePos)
							if attackVFXRemote and model.Parent then
								attackVFXRemote:FireAllClients(attackId, root.CFrame, spherePos, true, false, "WaterPrison", model)
							end
						end,
						function(spherePos, interrupted)
							if model.Parent then
								model:SetAttribute("ZabuzaPrisonUntil", 0)
							end
							if attackVFXRemote and model.Parent then
								local variantName = if interrupted then "WaterPrisonBreak" else "WaterPrisonRelease"
								attackVFXRemote:FireAllClients(attackId, root.CFrame, spherePos, true, false, variantName, model)
							end
						end,
						function(spherePos)
							if attackVFXRemote and model.Parent then
								attackVFXRemote:FireAllClients(attackId, root.CFrame, spherePos, true, false, "WaterPrisonTick", model)
							end
						end
					)
				else
					model:SetAttribute("ZabuzaPrisonUntil", 0)
				end
				task.wait(ZabuzaConfig.WaterPrisonReleaseTime)
			elseif moveId == 2 then
				-- Asesinato Silencioso: Acecho -> invisibilidad -> intercepción -> corte con paso corto -> recuperación.
				lastZabuzaSilentAt = now
				humanoid.WalkSpeed = 0
				humanoid:MoveTo(root.Position)
				task.wait(ZabuzaConfig.SilentStalkTime)
				local saved: { [Instance]: number } = {}
				if model.Parent and humanoid.Health > 0 and root:IsDescendantOf(model) then
					ZabuzaAttack.SetInvisible(model, saved)
				end
				task.wait(math.max(0, ZabuzaConfig.SilentReappearTime - ZabuzaConfig.SilentStalkTime))
				local ambushAim = aim
				if model.Parent and humanoid.Health > 0 and root:IsDescendantOf(model)
					and (model:GetAttribute("StunnedUntil") or 0) <= now
					and (model:GetAttribute("DisplacedUntil") or 0) <= now then
					if targetRoot:IsDescendantOf(workspace) and targetHum.Health > 0
						and CombatUtil.IsInsideArena(targetRoot.Position, 20) then
						ambushAim = targetRoot.Position
						root.CFrame = ZabuzaAttack.ComputeAmbushCFrame(targetRoot, root)
					end
				end
				ZabuzaAttack.RestoreVisibility(saved)
				if attackVFXRemote and model.Parent and humanoid.Health > 0 then
					attackVFXRemote:FireAllClients(attackId, root.CFrame, ambushAim, true, false, "SilentKill", model)
				end
				task.wait(math.max(0, ZabuzaConfig.SilentSlashTime - ZabuzaConfig.SilentReappearTime))
				if model.Parent and humanoid.Health > 0 and root:IsDescendantOf(model)
					and (model:GetAttribute("StunnedUntil") or 0) <= os.clock()
					and (model:GetAttribute("DisplacedUntil") or 0) <= os.clock()
					and targetRoot:IsDescendantOf(workspace) and targetHum.Health > 0 then
					local flat = (targetRoot.Position - root.Position) * Vector3.new(1, 0, 1)
					local dist = flat.Magnitude
					if dist > 0.1 and dist <= 14.0 then
						local dir = flat.Unit
						local nextPos = root.Position
						if dist > 5.0 then
							local step = math.min(3.5, dist - 3.5)
							local candidate = Vector3.new(root.Position.X + dir.X * step, root.Position.Y, root.Position.Z + dir.Z * step)
							if CombatUtil.IsInsideArena(candidate, 20) then
								nextPos = candidate
							end
						end
						root.CFrame = CFrame.lookAlong(nextPos, dir)
					end
				end
				ZabuzaAttack.ResolveSilentSlash(model, root, humanoid, root.CFrame.LookVector, attackDamage, now)
				task.wait(math.max(0, ZabuzaConfig.SilentDuration - ZabuzaConfig.SilentSlashTime))
			else
				-- Ataque 1 (HeavySpinSlash): paso frontal durante PrepTime, F21 tajo, F36 corte vertical y recuperación.
				local stepDir = if delta.Magnitude > 0.01 then delta.Unit else root.CFrame.LookVector
				humanoid.WalkSpeed = stats.WalkSpeed * speedMult * phaseSpeedMult * 0.75
				humanoid:MoveTo(root.Position + stepDir * 4.0)
				task.wait(ZabuzaConfig.PrepTime)
				humanoid.WalkSpeed = 0
				humanoid:MoveTo(root.Position)
				task.wait(math.max(0, ZabuzaConfig.SlashHitTime - ZabuzaConfig.PrepTime))
				ZabuzaAttack.ResolveSlash(model, root, humanoid, stepDir, attackDamage, now)
				task.wait(math.max(0, ZabuzaConfig.SlamHitTime - ZabuzaConfig.SlashHitTime))
				ZabuzaAttack.ResolveSlam(model, root, humanoid, stepDir, attackDamage, now)
				task.wait(math.max(0, ZabuzaConfig.AnimationDuration - ZabuzaConfig.SlamHitTime))
			end
		end

		while model.Parent and humanoid.Health > 0 do
			local stunnedUntil = (model:GetAttribute("StunnedUntil") :: number?) or 0
			if os.clock() < stunnedUntil then
				humanoid.WalkSpeed = 0
				humanoid:MoveTo(root.Position)
				task.wait(0.1)
				continue
			end

			-- Fase 2 de Zabuza (Kirigakure no Jutsu) al bajar del 50% de vida.
			if attackId == ZabuzaConfig.Model
				and not zabuzaPhase2
				and humanoid.MaxHealth > 0
				and humanoid.Health <= humanoid.MaxHealth * ZabuzaConfig.Phase2HealthThreshold then
				zabuzaPhase2 = true
				model:SetAttribute("ZabuzaPhase2", true)
				if attackVFXRemote then
					attackVFXRemote:FireAllClients(attackId, root.CFrame, root.Position, true, false, "KirigakureMist", model)
				end
			end

			-- Fase 2 de Kimimaro al bajar del 50% de vida: acelera combos y abre con Danza del Helecho.
			if attackId == KimimaroConfig.Model
				and not kimimaroPhase2
				and humanoid.MaxHealth > 0
				and humanoid.Health <= humanoid.MaxHealth * KimimaroConfig.Phase2HealthThreshold then
				kimimaroPhase2 = true
				kimimaroPendingPhase2Bracken = true
				lastKimimaroBrackenAt = 0
				model:SetAttribute("KimimaroPhase2", true)
			end

			local speedMult = math.clamp((model:GetAttribute("SpeedMult") :: number?) or 1, 0.05, 2)
			local phaseSpeedMult = if attackId == ZabuzaConfig.Model and zabuzaPhase2
				then ZabuzaConfig.Phase2WalkSpeedMult
				elseif attackId == KimimaroConfig.Model and kimimaroPhase2
				then KimimaroConfig.Phase2WalkSpeedMult
				else 1
			humanoid.WalkSpeed = stats.WalkSpeed * speedMult * phaseSpeedMult

			local displacedUntil = (model:GetAttribute("DisplacedUntil") :: number?) or 0
			if os.clock() < displacedUntil then
				task.wait(0.1)
				continue
			end

			local nearestChar: Model? = nil
			local nearestDist = math.huge

			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if char and hrp and hum and hum.Health > 0 then
					-- Solo perseguir jugadores que estén en la zona de combate activa
					if CombatUtil.IsInsideArena(hrp.Position, 20) then
						local d = (hrp.Position - root.Position).Magnitude
						if d < nearestDist then
							nearestDist = d
							nearestChar = char
						end
					end
				end
			end

			-- [Cambio documentado — Rol 2, Héroe Naruto] También considerar aliados invocados (ej. Clones de Sombra)
			local alliesFolder = workspace:FindFirstChild("ActiveAllies")
			if alliesFolder then
				for _, ally in ipairs(alliesFolder:GetChildren()) do
					if ally:IsA("Model") then
						local aRoot = ally:FindFirstChild("HumanoidRootPart") :: BasePart?
						local aHum = ally:FindFirstChildOfClass("Humanoid")
						if aRoot and aHum and aHum.Health > 0 then
							local d = (aRoot.Position - root.Position).Magnitude
							if d < nearestDist then
								nearestDist = d
								nearestChar = ally
							end
						end
					end
				end
			end

			if nearestChar then
				local targetRoot = nearestChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				local targetHum = nearestChar:FindFirstChildOfClass("Humanoid")
				if targetRoot and targetHum then
					local now = os.clock()
					local atkSpeedMult = math.clamp((model:GetAttribute("AttackSpeedMult") :: number?) or 1, 0.1, 2)
					local phaseCdMult = if attackId == ZabuzaConfig.Model and zabuzaPhase2
						then ZabuzaConfig.Phase2CooldownMult
						elseif attackId == KimimaroConfig.Model and kimimaroPhase2
						then KimimaroConfig.Phase2CooldownMult
						else 1
					local effectiveAttackCooldown = (stats.AttackCooldown / atkSpeedMult) * phaseCdMult
					local dragonRangedCooldown = ZabuzaConfig.WaterDragonRangedCooldown * phaseCdMult
					local silentRangedCooldown = ZabuzaConfig.SilentRangedCooldown * phaseCdMult
					local prisonLungeCooldown = ZabuzaConfig.WaterPrisonLungeCooldown * phaseCdMult
					-- Consciencia de combate propia de Kimimaro (2 fases, ritmo duelista + anti-spam a distancia).
					if attackId == KimimaroConfig.Model then
						local kimimaroPhaseAtkMult = if kimimaroPhase2 then KimimaroConfig.Phase2AttackSpeedMult else 1
						local globalReady = (now - lastAttack) >= effectiveAttackCooldown
						local canWillow = (now - lastKimimaroWillowAt) >= (KimimaroConfig.WillowDanceCooldown * phaseCdMult / atkSpeedMult)
						local canCamellia = (now - lastKimimaroCamelliaAt) >= (KimimaroConfig.CamelliaCooldown * phaseCdMult / atkSpeedMult)
						local canTenFinger = (now - lastKimimaroTenFingerAt) >= (KimimaroConfig.TenFingerCooldown * phaseCdMult / atkSpeedMult)
						local canBracken = (now - lastKimimaroBrackenAt) >= (KimimaroConfig.BrackenDanceCooldown * phaseCdMult / atkSpeedMult)
							and lastKimimaroMove ~= 4
						local vel = targetRoot.AssemblyLinearVelocity
						local flatVel = Vector3.new(vel.X, 0, vel.Z)
						if flatVel.Magnitude > 32 then
							flatVel = flatVel.Unit * 32
						end

						local chosenMove: number? = nil
						if kimimaroPendingPhase2Bracken and nearestDist <= KimimaroConfig.BrackenTriggerMax then
							-- Apertura dramática de Fase 2: Danza del Helecho inmediata al bajar del 50% de vida.
							kimimaroPendingPhase2Bracken = false
							chosenMove = 4
						elseif globalReady then
							local meleeLimit = KimimaroConfig.AttackRange + 1.5
							if nearestDist > meleeLimit then
								-- Zona A (distancia): castiga alejarse/empuje con Diez Dedos una vez, luego esprinta o cierra con Camelia.
								local camelliaRangedCd = KimimaroConfig.CamelliaRangedCooldown * phaseCdMult / atkSpeedMult
								local tenFingerRangedCd = KimimaroConfig.TenFingerRangedCooldown * phaseCdMult / atkSpeedMult
								local canCamelliaGap = nearestDist >= KimimaroConfig.CamelliaRangedTriggerMin
									and nearestDist <= KimimaroConfig.CamelliaRangedTriggerMax
									and (now - lastKimimaroCamelliaAt) >= camelliaRangedCd
									and lastKimimaroMove ~= 2
								local canTenFingerRanged = nearestDist >= KimimaroConfig.TenFingerRangedTriggerMin
									and nearestDist <= KimimaroConfig.TenFingerRangedTriggerMax
									and (now - lastKimimaroTenFingerAt) >= tenFingerRangedCd
									and lastKimimaroMove ~= 3

								if canCamelliaGap and (lastKimimaroMove == 3 or not canTenFingerRanged or nearestDist <= 14.5) then
									chosenMove = 2
								elseif canTenFingerRanged then
									chosenMove = 3
								elseif canBracken and nearestDist <= KimimaroConfig.BrackenTriggerMax and kimimaroAttacksDone >= 2 then
									chosenMove = 4
								elseif canCamelliaGap then
									chosenMove = 2
								end
							else
								-- Zona B (cuerpo a cuerpo): ritmo duelista Sauce <-> Camelia, tejiendo Helecho tras presión.
								if canBracken and kimimaroAttacksDone >= 2 and (kimimaroMoveIndex == 2 or kimimaroPhase2) then
									chosenMove = 4
								elseif canWillow and canCamellia then
									if lastKimimaroMove == 1 then
										chosenMove = 2
									elseif lastKimimaroMove == 2 then
										chosenMove = 1
									else
										chosenMove = if kimimaroMoveIndex == 1 then 2 else 1
									end
								elseif canWillow then
									chosenMove = 1
								elseif canCamellia then
									chosenMove = 2
								elseif canBracken and kimimaroAttacksDone >= 2 then
									chosenMove = 4
								elseif canTenFinger and nearestDist >= 7.0 then
									chosenMove = 3
								end
								if chosenMove == 1 or chosenMove == 2 then
									kimimaroMoveIndex = chosenMove
								end
							end
						end

						if chosenMove then
							local aim = targetRoot.Position + flatVel * 0.18
							local delta = (aim - root.Position) * Vector3.new(1, 0, 1)
							if delta.Magnitude > 0.01 then
								root.CFrame = CFrame.lookAlong(root.Position, delta)
							end
							lastAttack = now
							executeKimimaroMove(chosenMove, aim, delta, targetRoot, now, kimimaroPhaseAtkMult)
							lastAttack = os.clock()
							-- Restaurar velocidad y persecución inmediata al terminar el ataque (sin pausa muerta).
							if humanoid.Health > 0 and targetRoot:IsDescendantOf(workspace)
								and (model:GetAttribute("StunnedUntil") or 0) <= os.clock()
								and (model:GetAttribute("DisplacedUntil") or 0) <= os.clock()
								and (kimimaroPhase2 or humanoid.Health > humanoid.MaxHealth * KimimaroConfig.Phase2HealthThreshold) then
								local postDelta = (targetRoot.Position - root.Position) * Vector3.new(1, 0, 1)
								local postDist = postDelta.Magnitude
								local postMult = if postDist >= KimimaroConfig.ChaseSprintMinDistance then KimimaroConfig.ChaseSprintMult else 1
								humanoid.WalkSpeed = stats.WalkSpeed * speedMult * phaseSpeedMult * postMult
								if postDist > 4.2 then
									local postVel = targetRoot.AssemblyLinearVelocity
									local postFlatVel = Vector3.new(postVel.X, 0, postVel.Z)
									if postFlatVel.Magnitude > 32 then
										postFlatVel = postFlatVel.Unit * 32
									end
									local leadPos = targetRoot.Position + postFlatVel * 0.24
									local goalPos = if CombatUtil.IsInsideArena(leadPos, 20) then leadPos else targetRoot.Position
									humanoid:MoveTo(goalPos)
								end
							end
							task.wait(0.02)
							continue
						end

						-- Persecución activa con intercepción de trayectoria para alcanzar a jugadores que corren.
						if nearestDist >= KimimaroConfig.ChaseSprintMinDistance then
							humanoid.WalkSpeed = stats.WalkSpeed * speedMult * phaseSpeedMult * KimimaroConfig.ChaseSprintMult
						end
						if nearestDist > 4.2 then
							local leadPos = targetRoot.Position + flatVel * 0.28
							local goalPos = if CombatUtil.IsInsideArena(leadPos, 20) then leadPos else targetRoot.Position
							humanoid:MoveTo(goalPos)
						else
							-- Rodeo lateral táctico en lugar de quedarse quieto cuando el jugador está a su costado.
							local faceDelta = (targetRoot.Position - root.Position) * Vector3.new(1, 0, 1)
							local facing = if faceDelta.Magnitude > 0.05 then faceDelta.Unit else root.CFrame.LookVector
							if faceDelta.Magnitude > 0.05 then
								root.CFrame = CFrame.lookAlong(root.Position, facing)
							end
							local sideSign = if math.floor(now * 0.8) % 2 == 0 then 1 else -1
							local tangent = Vector3.new(-facing.Z * sideSign, 0, facing.X * sideSign)
							local strafePos = root.Position + tangent * 4.5
							if CombatUtil.IsInsideArena(strafePos, 20) then
								humanoid:MoveTo(strafePos)
							else
								humanoid:MoveTo(root.Position - tangent * 4.5)
							end
						end
						task.wait(0.05)
						continue
					end
					if nearestDist > stats.AttackRange * 0.85 then
						-- Zabuza combina emboscada (SilentKill), lunge (WaterPrison) y Dragón de Agua anti-spam a distancia.
						if attackId == ZabuzaConfig.Model and (now - lastAttack) >= effectiveAttackCooldown then
							local canSilent = nearestDist >= ZabuzaConfig.SilentRangedTriggerMin
								and nearestDist <= ZabuzaConfig.SilentRangedTriggerMax
								and (now - lastZabuzaSilentAt) >= silentRangedCooldown
								and lastZabuzaMove ~= 2
							local canPrisonLunge = nearestDist >= ZabuzaConfig.WaterPrisonLungeMin
								and nearestDist <= ZabuzaConfig.WaterPrisonLungeMax
								and (now - lastZabuzaPrisonAt) >= prisonLungeCooldown
								and lastZabuzaMove ~= 3
							local canDragon = nearestDist >= ZabuzaConfig.WaterDragonRangedTriggerMin
								and nearestDist <= ZabuzaConfig.WaterDragonRangedTriggerMax
								and (now - lastZabuzaDragonAt) >= dragonRangedCooldown
								and lastZabuzaMove ~= 4

							local chosenMove: number? = nil
							if canSilent and (lastZabuzaMove == 4 or not canDragon or nearestDist <= 34) then
								chosenMove = 2
							elseif canPrisonLunge then
								chosenMove = 3
							elseif canDragon then
								chosenMove = 4
							elseif canSilent then
								chosenMove = 2
							end

							if chosenMove then
								lastAttack = now
								local aim = targetRoot.Position
								local delta = (aim - root.Position) * Vector3.new(1, 0, 1)
								if delta.Magnitude > 0.01 then root.CFrame = CFrame.lookAlong(root.Position, delta) end
								executeZabuzaMove(chosenMove, aim, delta, targetRoot, targetHum, now, speedMult, phaseSpeedMult, chosenMove == 3)
								continue
							end
						end
						if attackId == ZabuzaConfig.Model and nearestDist >= ZabuzaConfig.ChaseSprintMinDistance then
							humanoid.WalkSpeed = stats.WalkSpeed * speedMult * phaseSpeedMult * ZabuzaConfig.ChaseSprintMult
						end
						humanoid:MoveTo(targetRoot.Position)
					else
						humanoid:MoveTo(root.Position)
						if now - lastAttack >= effectiveAttackCooldown then
							lastAttack = now
							local fire = nextFire
							local aim = targetRoot.Position
							if castConfig then
								nextFire = (attackId == ObitoConfig.Model or attackId == KechizuConfig.Model
									or attackId == HornedFighterConfig.Model or attackId == ZabuzaConfig.Model) and not fire
								local delta = (aim - root.Position) * Vector3.new(1, 0, 1)
								if delta.Magnitude > 0.01 then root.CFrame = CFrame.lookAlong(root.Position, delta) end
								if attackId == ZabuzaConfig.Model then
									if zabuzaPhase2 then
										zabuzaPhase2Step = (zabuzaPhase2Step % #zabuzaPhase2Moves) + 1
										zabuzaMoveIndex = zabuzaPhase2Moves[zabuzaPhase2Step]
										if zabuzaMoveIndex == lastZabuzaMove then
											zabuzaPhase2Step = (zabuzaPhase2Step % #zabuzaPhase2Moves) + 1
											zabuzaMoveIndex = zabuzaPhase2Moves[zabuzaPhase2Step]
										end
									else
										zabuzaMoveIndex = (zabuzaMoveIndex % 4) + 1
										if zabuzaMoveIndex == lastZabuzaMove then
											zabuzaMoveIndex = (zabuzaMoveIndex % 4) + 1
										end
									end
									executeZabuzaMove(zabuzaMoveIndex, aim, delta, targetRoot, targetHum, now, speedMult, phaseSpeedMult, false)
									continue
								end
								if attackVFXRemote then
									attackVFXRemote:FireAllClients(attackId, root.CFrame, aim, false, false, fire, model)
								end
								-- La zona queda fijada al inicio. Salir del área o interrumpir el lanzamiento evita el golpe.
								task.wait(castConfig.StrikeTime)
								if not model.Parent or humanoid.Health <= 0 or not targetRoot:IsDescendantOf(workspace)
									or targetHum.Health <= 0 or targetHum.Parent ~= nearestChar
									or (targetRoot.Position - aim).Magnitude > castConfig.HitRadius
									or (targetRoot.Position - root.Position).Magnitude > stats.AttackRange
									or not CombatUtil.IsInsideArena(targetRoot.Position, 20)
									or (model:GetAttribute("StunnedUntil") or 0) > os.clock()
									or (model:GetAttribute("DisplacedUntil") or 0) > os.clock() then
									continue
								end
							end
							-- [Cambio documentado — Rol 2, Héroe Naruto / Asta] Esquiva (Sustitución); MagicImmune (Unión) se aplica dentro de CombatUtil
							local dodgeChance = (nearestChar:GetAttribute("DodgeChance") :: number?) or 0
							local isRangedEnemy = (stats.AttackRange > 10)
								or (nearestDist > 10)
								or (model:GetAttribute("IsRanged") == true)
							local landed = false
							if not castConfig and dodgeChance > 0 and math.random() < dodgeChance then
								local remotesFolder = ReplicatedStorage:FindFirstChild("Remotes")
								local effectRemote = remotesFolder and remotesFolder:FindFirstChild("AbilityEffect")
								if effectRemote and effectRemote:IsA("RemoteEvent") then
									effectRemote:FireAllClients("Dodge", {
										Position = targetRoot.Position,
									})
								end
							else
								local enemyDamageType: Types.DamageType = stats.DamageType
									or (if isRangedEnemy then "Special" else "Physical")
								landed = CombatUtil.ApplyEnemyDamage(targetHum, attackDamage, enemyDamageType)
							end
							if castConfig then
								if attackVFXRemote and landed then
									attackVFXRemote:FireAllClients(attackId, root.CFrame, aim, true, false, fire)
								end
							elseif attackVFXRemote then
								local origin = root.Position
								local delta = targetRoot.Position - origin
								local direction = Vector3.new(delta.X, 0, delta.Z)
								local pose = if direction.Magnitude > 0.001
									then CFrame.lookAlong(origin, direction)
									else root.CFrame
								if attackId == KabutoConfig.Model then
									model:SetAttribute("BiteTime", workspace:GetServerTimeNow())
									local delta = targetRoot.Position - root.Position
									if Vector3.new(delta.X, 0, delta.Z).Magnitude > 0.01 then
										root.CFrame = pose
									end
								end
								attackVFXRemote:FireAllClients(attackId, pose, targetRoot.Position, landed, false)
							elseif core then
								core.Color = Color3.fromRGB(255, 255, 255)
								task.delay(0.12, function()
									if core.Parent then
										core.Color = stats.Color
									end
								end)
							else
								local flash = Instance.new("Highlight")
								flash.FillColor = Color3.fromRGB(255, 255, 255)
								flash.FillTransparency = 0.35
								flash.OutlineColor = stats.Color
								flash.Parent = model
								task.delay(0.12, function()
									if flash.Parent then
										flash:Destroy()
									end
								end)
							end
						end
					end
				end
			end

			task.wait(0.25)
		end
	end)

	return model
end

-- Ajusta la copia visual al tamaño del jefe y la alinea con el suelo.
local function attachBossVisual(model: Model, template: Model?, height: number, ground: Vector3, name: string)
	if not template then return end
	local root = model.PrimaryPart
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then return end
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then
			child.Transparency = 1
		elseif child:IsA("PointLight") then
			child.Enabled = false
		end
	end
	local visual = template:Clone()
	local _, size = visual:GetBoundingBox()
	if size.Y <= 0 then visual:Destroy(); return end
	visual:ScaleTo(visual:GetScale() * height / size.Y)
	local bounds = visual:GetBoundingBox()
	local pivot = visual:GetPivot()
	local target = ground + Vector3.new(0, height / 2, 0)
	visual:PivotTo(CFrame.new(target) * CFrame.Angles(0, math.pi, 0) * CFrame.new(-bounds.Position) * pivot)
	humanoid.HipHeight = math.max(0, height / 2 - root.Size.Y / 2)
	model:PivotTo(model:GetPivot() + (target - root.Position))
	for _, child in visual:GetDescendants() do
		if child:IsA("BasePart") then
			child.Anchored = false
			child.CanCollide = false
			child.CanTouch = false
			child.CanQuery = false
			child.Massless = true
			weldParts(root, child)
		end
	end
	visual.Name = name .. "Visual"
	visual.Parent = model
end

-- Sukuna aparece al terminar las oleadas del Dominio Maldito.
function EnemyService.SpawnSukuna(
	position: Vector3,
	onDied: (Model, boolean) -> ()
): Model
	local config = require(Shared.Configs.SukunaConfig)
	local heights = require(Shared.Configs.GalleryConfig).BossHeights
	local template = require(script.Parent.Maps.Gallery.GalleryMeshes).Get("Sukuna")
	local model = spawnConfiguredEnemy(true, 3, position, {
		Name = "Sukuna",
		BaseHealth = config.Health,
		BaseDamage = config.Damage,
		WalkSpeed = config.WalkSpeed,
		AttackRange = config.AttackRange,
		AttackCooldown = config.AttackCooldown,
		GoldReward = config.Gold,
		Color = Color3.fromRGB(153, 42, 255),
		HealthScalePerRound = 1,
		DamageScalePerRound = 1,
	}, nil, nil, "Sukuna", onDied)
	attachBossVisual(model, template, heights.Sukuna, position, "Sukuna")
	return model
end

function EnemyService.SpawnEnemy(
	isBoss: boolean,
	roundNum: number,
	spawnPos: Vector3,
	onDied: (enemy: Model, isBoss: boolean) -> ()
): Model
	local stats = isBoss and Config.Rounds.BossEnemy or Config.Rounds.CommonEnemy
	return spawnConfiguredEnemy(isBoss, roundNum, spawnPos, stats, nil, nil, nil, onDied)
end

-- Spawnea un enemigo/minijefe/jefe usando su archivo de definición en Definitions/Enemies
function EnemyService.SpawnByArchetype(
	archetypeId: string,
	roundNum: number,
	spawnPos: Vector3,
	onDied: (enemy: Model, isBoss: boolean) -> (),
	arenaBounds: ArenaMath.Bounds?
): Model?
	local def = Enemies[archetypeId]
	if not def then
		warn("[EnemyService] Arquetipo de enemigo no encontrado: " .. tostring(archetypeId))
		return nil
	end

	local isBoss = def.Tier == "MiniBoss" or def.Tier == "FinalBoss"
	local scaleCfg = isBoss and Config.Rounds.BossEnemy or Config.Rounds.CommonEnemy
	local stats: SpawnEnemyConfig = {
		Name = def.Name,
		BaseHealth = def.BaseHealth,
		BaseDamage = def.BaseDamage,
		DamageType = def.DamageType,
		WalkSpeed = def.WalkSpeed,
		AttackRange = def.AttackRange,
		AttackCooldown = def.AttackCooldown,
		GoldReward = def.GoldReward,
		Color = def.PrimaryColor,
		HealthScalePerRound = scaleCfg.HealthScalePerRound,
		DamageScalePerRound = scaleCfg.DamageScalePerRound,
	}

	return spawnConfiguredEnemy(isBoss, roundNum, spawnPos, stats, def.TemplateName, def.Appearance, def.Id, onDied, arenaBounds)
end

-- Spawnea a Vorak, el Soberano de Ceniza dentro de ActiveEnemies e integra sus recompensas y ciclo de vida
function EnemyService.SpawnVorakBoss(
	spawnPos: Vector3,
	onPlayerReward: ((player: Player, rewards: { Gold: number, Fragments: number, Xp: number }) -> ())?,
	onDied: (enemy: Model, isBoss: boolean) -> ()
): Model
	local instance: VorakController.VorakInstance
	instance = VorakController.Spawn({
		SpawnPosition = spawnPos,
		Parent = getEnemiesFolder(),
		OnPlayerReward = onPlayerReward,
		OnDied = function(bossModel: Model)
			local enemyIdx = table.find(activeEnemies, bossModel)
			if enemyIdx then
				table.remove(activeEnemies, enemyIdx)
			end
			local vorakIdx = table.find(activeVorakBosses, instance)
			if vorakIdx then
				table.remove(activeVorakBosses, vorakIdx)
			end
			onDied(bossModel, true)
		end,
	})

	table.insert(activeEnemies, instance.Model)
	table.insert(activeVorakBosses, instance)
	return instance.Model
end

-- Spawnea a Vael, el Soberano del Abismo dentro de ActiveEnemies e integra sus recompensas y ciclo de vida
function EnemyService.SpawnVaelBoss(
	spawnPos: Vector3,
	onPlayerReward: ((player: Player, rewards: { Gold: number, Fragments: number, Xp: number }) -> ())?,
	onDied: (enemy: Model, isBoss: boolean) -> ()
): Model
	local instance: VaelController.VaelInstance
	instance = VaelController.Spawn({
		SpawnPosition = spawnPos,
		Parent = getEnemiesFolder(),
		OnPlayerReward = onPlayerReward,
		OnDied = function(bossModel: Model)
			local enemyIdx = table.find(activeEnemies, bossModel)
			if enemyIdx then
				table.remove(activeEnemies, enemyIdx)
			end
			local vaelIdx = table.find(activeVaelBosses, instance)
			if vaelIdx then
				table.remove(activeVaelBosses, vaelIdx)
			end
			onDied(bossModel, true)
		end,
	})

	table.insert(activeEnemies, instance.Model)
	table.insert(activeVaelBosses, instance)
	return instance.Model
end

-- Spawnea un Demonio de Rango Medio con IA de melee o arquero y fase 1..3.
function EnemyService.SpawnMidRankDemon(
	variant: MidRankDemonConfig.Variant,
	phase: MidRankDemonConfig.Phase,
	spawnPos: Vector3,
	damageCycleMultiplier: number,
	onDied: (enemy: Model, isBoss: boolean) -> (),
	canTarget: ((Player) -> boolean)?
): Model
	local instance: MidRankDemonService.DemonInstance
	instance = MidRankDemonService.Spawn({
		Variant = variant,
		Phase = phase,
		SpawnPosition = spawnPos,
		Parent = getEnemiesFolder(),
		DamageCycleMultiplier = damageCycleMultiplier,
		CanTarget = canTarget,
		OnDied = function(demonModel: Model)
			local enemyIdx = table.find(activeEnemies, demonModel)
			if enemyIdx then
				table.remove(activeEnemies, enemyIdx)
			end
			local instanceIdx = table.find(activeMidRankDemons, instance)
			if instanceIdx then
				table.remove(activeMidRankDemons, instanceIdx)
			end
			onDied(demonModel, phase == 3)
		end,
	})
	table.insert(activeEnemies, instance.Model)
	table.insert(activeMidRankDemons, instance)
	return instance.Model
end

-- Spawnea a Vetto, Minijefe activo de la Mazmorra de Maná (Black Clover)
function EnemyService.SpawnVettoMiniBoss(
	spawnPos: Vector3,
	isInRun: (Player) -> boolean,
	onDied: (enemy: Model, isBoss: boolean) -> ()
): Model
	local instance: VettoController.VettoInstance
	instance = VettoController.Spawn({
		SpawnPosition = spawnPos,
		Parent = getEnemiesFolder(),
		IsInRun = isInRun,
		OnDied = function(vettoModel: Model)
			local enemyIdx = table.find(activeEnemies, vettoModel)
			if enemyIdx then
				table.remove(activeEnemies, enemyIdx)
			end
			local vettoIdx = table.find(activeVettoMiniBosses, instance)
			if vettoIdx then
				table.remove(activeVettoMiniBosses, vettoIdx)
			end
			onDied(vettoModel, true)
		end,
	})
	table.insert(activeEnemies, instance.Model)
	table.insert(activeVettoMiniBosses, instance)
	return instance.Model
end

function EnemyService.SpawnMegicula(position: Vector3, center: Vector3): Model
	local model = require(EnemiesFolder.Megicula.Model).build(position)
	model:SetAttribute("RunOnly", true)
	model:SetAttribute("ArenaCenter", center)
	table.insert(activeEnemies, model)
	model.Destroying:Once(function()
		local index = table.find(activeEnemies, model)
		if index then table.remove(activeEnemies, index) end
	end)
	model.Parent = getEnemiesFolder()
	return model
end

function EnemyService.SpawnBossReloj(position: Vector3, onDied: (Model) -> (),
	isInRun: (Player) -> boolean, publishDeath: (Vector3) -> ()): Model
	local service = require(EnemiesFolder.BossReloj.BossRelojService)
	local model = service.Spawn(position, getEnemiesFolder(), function(dead: Model)
		local index = table.find(activeEnemies, dead)
		if index then table.remove(activeEnemies, index) end
		onDied(dead)
	end, isInRun, publishDeath)
	table.insert(activeEnemies, model)
	model.Destroying:Once(function()
		local index = table.find(activeEnemies, model)
		if index then table.remove(activeEnemies, index) end
	end)
	return model
end

function EnemyService.SpawnDemonioBlanco(position: Vector3, onDied: (Model, boolean) -> ()): Model
	local gallery = require(script.Parent.Maps.Gallery.GalleryMeshes)
	local template = gallery.Get("DemonioBlanco")
	local model = spawnConfiguredEnemy(true, 4, position, {
		Name = "Demonio blanco",
		BaseHealth = 1800,
		BaseDamage = 24,
		WalkSpeed = 12,
		AttackRange = 9,
		AttackCooldown = 1.4,
		GoldReward = Config.Rounds.BossEnemy.GoldReward,
		Color = Color3.fromRGB(175, 160, 220),
		HealthScalePerRound = 1,
		DamageScalePerRound = 1,
	}, nil, nil, "DemonioBlanco", onDied)
	local heights = require(Shared.Configs.GalleryConfig).BossHeights
	attachBossVisual(model, template, heights.DemonioBlanco, position, "DemonioBlanco")
	return model
end

function EnemyService.GetActiveEnemies(): { Model }
	return activeEnemies
end

function EnemyService.ClearAll()
	for i = #activeMidRankDemons, 1, -1 do
		local demonInst = activeMidRankDemons[i]
		if demonInst then
			demonInst.Destroy()
		end
		table.remove(activeMidRankDemons, i)
	end
	for i = #activeVorakBosses, 1, -1 do
		local vorakInst = activeVorakBosses[i]
		if vorakInst then
			vorakInst.Destroy()
		end
		table.remove(activeVorakBosses, i)
	end
	for i = #activeVaelBosses, 1, -1 do
		local vaelInst = activeVaelBosses[i]
		if vaelInst then
			vaelInst.Destroy()
		end
		table.remove(activeVaelBosses, i)
	end
	for i = #activeVettoMiniBosses, 1, -1 do
		local vettoInst = activeVettoMiniBosses[i]
		if vettoInst then
			vettoInst.Destroy()
		end
		table.remove(activeVettoMiniBosses, i)
	end
	for i = #activeEnemies, 1, -1 do
		local enemy = table.remove(activeEnemies, i)
		if enemy and enemy.Parent then
			enemy:Destroy()
		end
	end
	local alliesFolder = workspace:FindFirstChild("ActiveAllies")
	if alliesFolder then
		alliesFolder:ClearAllChildren()
	end
end

return EnemyService
