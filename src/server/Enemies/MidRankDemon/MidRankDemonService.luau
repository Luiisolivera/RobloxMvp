--!strict
-- IA, construcción procedural y combate de los Demonios de Rango Medio.
-- El servidor decide objetivos, daño, cooldowns y colisiones; el cliente solo dibuja efectos.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local DemonConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("MidRankDemonConfig"))
local serverRoot = script.Parent.Parent.Parent
local NpcMovement = require(serverRoot.Services.Npc.NpcMovement)
local NpcAnimation = require(serverRoot.Services.Npc.NpcAnimation)
local BowPose = require(script.Parent.DemonBowPose)
local CombatUtil = require(serverRoot:WaitForChild("Services"):WaitForChild("Combat"):WaitForChild("CombatUtil"))
local modelFactories = script.Parent:WaitForChild("Models")
local buildBase = require(modelFactories:WaitForChild("CrearBase"))
local buildArcher = require(modelFactories:WaitForChild("CrearArco"))

local Service = {}

export type SpawnOptions = {
	Variant: DemonConfig.Variant,
	Phase: DemonConfig.Phase,
	SpawnPosition: Vector3,
	Parent: Folder,
	DamageCycleMultiplier: number?,
	CanTarget: ((Player) -> boolean)?,
	OnDied: (model: Model) -> (),
}

export type DemonInstance = {
	Model: Model,
	Destroy: () -> (),
}

local function getRemotes(): Folder?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	return if remotes and remotes:IsA("Folder") then remotes else nil
end

local function fireEffect(kind: string, data: { [string]: any })
	local remotes = getRemotes()
	local remote = remotes and remotes:FindFirstChild("AbilityEffect")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireAllClients(kind, data)
	end
end

local function weld(part0: BasePart, part1: BasePart)
	part1.Massless = true
	local constraint = Instance.new("WeldConstraint")
	constraint.Part0 = part0
	constraint.Part1 = part1
	constraint.Parent = part1
end

local function joint(name: string, parent: BasePart, child: BasePart, pivot: Vector3)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = parent
	motor.Part1 = child
	local frame = CFrame.new(pivot)
	motor.C0 = parent.CFrame:ToObjectSpace(frame)
	motor.C1 = child.CFrame:ToObjectSpace(frame)
	motor.Parent = child
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Transparency = transparency or 0
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function makeSpike(parent: Instance, name: string, base: BasePart, offset: Vector3, scale: number, color: Color3)
	local spike = makePart(
		parent,
		name,
		Vector3.new(0.34, 1.4, 0.34) * scale,
		base.CFrame * CFrame.new(offset * scale) * CFrame.Angles(0, 0, math.rad(-28)),
		color,
		Enum.Material.Metal
	)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Cylinder
	mesh.Scale = Vector3.new(0.18, 1, 0.18)
	mesh.Parent = spike
	weld(base, spike)
end

local function makeHorn(parent: Instance, name: string, base: BasePart, offset: Vector3, scale: number, color: Color3)
	local side = math.sign(offset.X)
	for segment = 0, 2 do
		local bend = Vector3.new(side * (0.16 * segment - 0.06 * segment ^ 2), 0.25 * segment, segment * 0.03)
		local width = 0.33 - segment * 0.09
		local horn = makePart(parent, name .. segment, Vector3.new(width, 0.37, width) * scale,
			base.CFrame * CFrame.new((offset + bend) * scale) * CFrame.Angles(0, 0, side * (-0.43 + segment * 0.39)),
			color, Enum.Material.Slate)
		horn.Shape = Enum.PartType.Ball
		weld(base, horn)
	end
end

local function addAura(model: Model, torso: BasePart, phase: DemonConfig.Phase, color: Color3)
	if phase < 2 then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "DemonAuraAttachment"
	attachment.Parent = torso
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "DemonDarkSmoke"
	emitter.Color = ColorSequence.new(color)
	emitter.LightEmission = 0.15
	emitter.Rate = if phase == 3 then 34 else 12
	emitter.Lifetime = NumberRange.new(0.8, 1.6)
	emitter.Speed = NumberRange.new(1, 3)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.6, if phase == 3 then 1.5 else 0.9),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = attachment
	if phase == 3 then
		local light = Instance.new("PointLight")
		light.Name = "DemonDarkLight"
		light.Color = color
		light.Brightness = 1.8
		light.Range = 16
		light.Parent = torso
	end
	model:SetAttribute("HasDarkAura", true)
end

local function addWings(model: Model, torso: BasePart, scale: number, color: Color3)
	for side = -1, 1, 2 do
		local wing = makePart(
			model,
			if side < 0 then "DemonWingLeft" else "DemonWingRight",
			Vector3.new(0.45, 4.2, 2.1) * scale,
			torso.CFrame * CFrame.new(3.0 * side * scale, 0.7 * scale, 0.7 * scale) * CFrame.Angles(0, math.rad(18 * side), math.rad(-20 * side)),
			color,
			Enum.Material.Slate,
			0.08
		)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Wedge
		mesh.Scale = Vector3.new(1, 1, 1.4)
		mesh.Parent = wing
		weld(torso, wing)
	end
end

local function addHealthBar(head: BasePart, displayName: string, phase: DemonConfig.Phase, maxHealth: number): (TextLabel, TextLabel, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Name = "DemonHealthGui"
	gui.Size = UDim2.fromOffset(if phase == 3 then 190 else 145, if phase == 3 then 58 else 48)
	gui.StudsOffset = Vector3.new(0, if phase == 3 then 5.2 else 3.2, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 180
	gui.LightInfluence = 0
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "Name"
	nameLabel.Size = UDim2.fromScale(1, 0.38)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = displayName
	nameLabel.TextColor3 = if phase == 3 then Color3.fromRGB(255, 120, 255) else Color3.fromRGB(235, 225, 245)
	nameLabel.TextStrokeTransparency = 0.15
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.Parent = gui

	local phaseLabel = Instance.new("TextLabel")
	phaseLabel.Name = "Phase"
	phaseLabel.Size = UDim2.fromScale(1, 0.25)
	phaseLabel.Position = UDim2.fromScale(0, 0.35)
	phaseLabel.BackgroundTransparency = 1
	phaseLabel.Text = string.format("FASE %d · %d / %d HP", phase, maxHealth, maxHealth)
	phaseLabel.TextColor3 = Color3.fromRGB(220, 205, 235)
	phaseLabel.TextStrokeTransparency = 0.4
	phaseLabel.Font = Enum.Font.Gotham
	phaseLabel.TextScaled = true
	phaseLabel.Parent = gui

	local background = Instance.new("Frame")
	background.Name = "HealthBackground"
	background.Size = UDim2.fromScale(1, 0.22)
	background.Position = UDim2.fromScale(0, 0.75)
	background.BackgroundColor3 = Color3.fromRGB(22, 16, 28)
	background.BorderSizePixel = 0
	background.Parent = gui
	Instance.new("UICorner").Parent = background

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = if phase == 3 then Color3.fromRGB(210, 45, 235) else Color3.fromRGB(125, 44, 170)
	fill.BorderSizePixel = 0
	fill.Parent = background
	Instance.new("UICorner").Parent = fill

	return nameLabel, phaseLabel, fill
end

local function makeDemonModel(config: DemonConfig.DemonConfig, phase: DemonConfig.Phase, spawnPosition: Vector3): (Model, Humanoid, BasePart, BasePart, number)
	local phaseConfig = config.Phases[phase]
	if phase == 1 then
		local floorParams = RaycastParams.new()
		floorParams.RespectCanCollide = true
		local active = workspace:FindFirstChild("ActiveEnemies")
		if active then
			floorParams.FilterDescendantsInstances = { active }
		end
		local floor = workspace:Raycast(spawnPosition + Vector3.yAxis * 4, -Vector3.yAxis * 40, floorParams)
		local origin = (if floor then floor.Position else spawnPosition) + Vector3.yAxis * 3.05
		local frame = CFrame.new(origin)
		local base = buildBase(frame) :: Model
		local model = base
		if config.Variant == "Archer" then
			model = buildArcher(base, frame) :: Model
			base:Destroy()
		end
		local humanoid = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		humanoid.MaxHealth = phaseConfig.Health
		humanoid.Health = phaseConfig.Health
		humanoid.WalkSpeed = phaseConfig.WalkSpeed
		humanoid.AutoRotate = false
		return model, humanoid, model.PrimaryPart :: BasePart, model:FindFirstChild("Head") :: BasePart, 1
	end
	local scale = if phase == 1 then 1 else if phase == 2 then 1.2 else 1.65
	local model = Instance.new("Model")
	model.Name = string.format("MidRankDemon_%s_Phase%d", config.Variant, phase)

	local floorParams = RaycastParams.new()
	floorParams.RespectCanCollide = true
	local floor = workspace:Raycast(spawnPosition + Vector3.yAxis * 4, -Vector3.yAxis * 40, floorParams)
	local floorPosition = if floor then floor.Position else spawnPosition
	local root = makePart(model, "HumanoidRootPart", Vector3.new(2, 2, 1) * scale, CFrame.new(floorPosition + Vector3.yAxis * (3.9 * scale)), Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	root.RootPriority = 127
	root.CanQuery = true
	local torso = makePart(model, "UpperTorso", Vector3.new(2.3, 2.4, 1.25) * scale, root.CFrame, config.PrimaryColor, Enum.Material.Slate)
	local lowerTorso = makePart(model, "LowerTorso", Vector3.new(2.15, 1.2, 1.15) * scale, torso.CFrame * CFrame.new(0, -1.55 * scale, 0), config.PrimaryColor, Enum.Material.Slate)
	joint("Root", root, lowerTorso, lowerTorso.Position)
	joint("Waist", lowerTorso, torso, root.Position - Vector3.yAxis * scale)

	local head = makePart(model, "Head", Vector3.new(1.55, 1.55, 1.55) * scale, torso.CFrame * CFrame.new(0, 2.0 * scale, 0), config.PrimaryColor:Lerp(Color3.new(0, 0, 0), 0.25), Enum.Material.Slate)
	joint("Neck", torso, head, head.Position - Vector3.yAxis * (0.75 * scale))
	for side = -1, 1, 2 do
		local prefix = if side < 0 then "Left" else "Right"
		local function limb(name: string, size: Vector3, offset: Vector3, pivot: Vector3, parent: BasePart): BasePart
			local part = makePart(model, prefix .. name, size * scale, root.CFrame * CFrame.new(offset * scale),
				config.PrimaryColor, Enum.Material.Slate)
			joint(prefix .. (if name == "UpperArm" then "Shoulder" elseif name == "LowerArm" then "Elbow"
				elseif name == "Hand" then "Wrist" elseif name == "UpperLeg" then "Hip"
				elseif name == "LowerLeg" then "Knee" else "Ankle"), parent, part, root.Position + pivot * scale)
			return part
		end
		local x = 1.53 * side
		local upperArm = limb("UpperArm", Vector3.new(0.74, 1.16, 0.76), Vector3.new(x, 0.47, 0), Vector3.new(x, 1.04, 0), torso)
		local forearm = limb("LowerArm", Vector3.new(0.66, 0.92, 0.70), Vector3.new(x, -0.55, 0), Vector3.new(x, -0.1, 0), upperArm)
		local hand = limb("Hand", Vector3.new(0.62, 0.48, 0.56), Vector3.new(x, -1.24, 0), Vector3.new(x, -1, 0), forearm)
		local hipX = 0.62 * side
		local thigh = limb("UpperLeg", Vector3.new(0.91, 0.95, 0.9), Vector3.new(hipX, -2.29, 0), Vector3.new(hipX, -1.84, 0), lowerTorso)
		local shin = limb("LowerLeg", Vector3.new(0.81, 0.9, 0.82), Vector3.new(hipX, -3.18, 0), Vector3.new(hipX, -2.74, 0), thigh)
		limb("Foot", Vector3.new(0.8, 0.34, 1.0), Vector3.new(hipX, -3.73, -0.14), Vector3.new(hipX, -3.56, 0), shin)
		if config.Variant == "Melee" then
			for finger = -1, 1 do
				local claw = makePart(model, "Claw", Vector3.new(0.10, 0.36 + phase * 0.09, 0.15) * scale,
					hand.CFrame * CFrame.new(Vector3.new(finger * 0.18, -0.30, -0.13) * scale) * CFrame.Angles(0.32, 0, finger * 0.10),
					Color3.fromRGB(48, 40, 39), Enum.Material.Slate)
				weld(hand, claw)
			end
		end
		if phase >= 2 then
			makeSpike(model, "ShoulderSpike", upperArm, Vector3.new(0.15 * side, 0.55, 0), scale, Color3.fromRGB(34, 29, 32))
			local greave = makePart(model, "Greave", Vector3.new(0.88, 0.78, 0.22) * scale,
				shin.CFrame * CFrame.new(0, 0, -0.43 * scale), Color3.fromRGB(45, 38, 42), Enum.Material.Metal)
			weld(shin, greave)
		end
		for ribIndex = 0, 3 do
			local rib = makePart(model, "Rib", Vector3.new(0.78, 0.11, 0.15) * scale,
				torso.CFrame * CFrame.new(Vector3.new(side * 0.45, 0.72 - ribIndex * 0.38, -0.65) * scale)
					* CFrame.Angles(0, side * -0.13, side * 0.25),
				Color3.fromRGB(156, 136, 115), Enum.Material.Slate)
			weld(torso, rib)
		end
	end

	-- Tres ojos y sonrisa marcada para que la silueta se lea desde lejos.
	for index, offset in ipairs({ Vector3.new(-0.38, 0.15, -0.74), Vector3.new(0.38, 0.15, -0.74), Vector3.new(0, 0.52, -0.74) }) do
		local eye = makePart(model, "DemonEye" .. index, Vector3.new(0.28, 0.23, 0.13) * scale, head.CFrame * CFrame.new(offset * scale),
			if phase == 1 then Color3.fromRGB(14, 11, 14) else config.SecondaryColor,
			if phase == 1 then Enum.Material.SmoothPlastic else Enum.Material.Neon)
		eye.Shape = Enum.PartType.Ball
		weld(head, eye)
	end
	local smile = makePart(model, "DemonSmile", Vector3.new(0.96, 0.25, 0.1) * scale, head.CFrame * CFrame.new(0, -0.26 * scale, -0.77 * scale), Color3.fromRGB(25, 17, 22), Enum.Material.SmoothPlastic)
	smile.Shape = Enum.PartType.Ball
	weld(head, smile)
	for toothIndex = -3, 3 do
		local tooth = makePart(model, "Tooth", Vector3.new(0.082, 0.11, 0.07) * scale,
			smile.CFrame * CFrame.new(toothIndex * 0.118 * scale, (0.035 + toothIndex ^ 2 * 0.004) * scale, -0.06 * scale),
			Color3.fromRGB(213, 197, 169), Enum.Material.Slate)
		weld(head, tooth)
	end

	for index, offset in ipairs({ Vector3.new(-0.55, 0.88, 0), Vector3.new(0.55, 0.88, 0) }) do
		makeHorn(model, "Horn" .. index, head, offset, scale, Color3.fromRGB(35, 27, 42))
	end
	if phase >= 2 then
		for index, offset in ipairs({ Vector3.new(-0.9, 0.65, 0), Vector3.new(0.9, 0.65, 0), Vector3.new(-1.25, 0, 0), Vector3.new(1.25, 0, 0) }) do
			makeSpike(model, "ArmorSpike" .. index, torso, offset, scale, Color3.fromRGB(35, 30, 42))
		end
	end
	if phase == 3 then
		addWings(model, torso, scale, Color3.fromRGB(38, 22, 52))
		for index, offset in ipairs({ Vector3.new(-0.65, 1.1, 0), Vector3.new(0.65, 1.1, 0), Vector3.new(-1.1, 0.75, 0), Vector3.new(1.1, 0.75, 0) }) do
			makeHorn(model, "EliteHorn" .. index, head, offset, scale * 1.2, config.SecondaryColor)
		end
	end

	if config.Variant == "Archer" then
		local quiver = makePart(model, "DemonQuiver", Vector3.new(0.65, 1.65, 0.65) * scale, torso.CFrame * CFrame.new(0, 0.1 * scale, 0.8 * scale), Color3.fromRGB(45, 28, 25), Enum.Material.Wood)
		weld(torso, quiver)
		local hand = model:FindFirstChild("LeftHand") :: BasePart
		local bowScale = scale * (1 + (phase - 1) * 0.18)
		local function segment(name: string, from: Vector3, to: Vector3, width: number, color: Color3)
			local a = hand.CFrame:PointToWorldSpace(from * bowScale)
			local b = hand.CFrame:PointToWorldSpace(to * bowScale)
			local size = Vector3.new(width * bowScale, width * bowScale, (a - b).Magnitude + width * bowScale * 0.3)
			local piece = makePart(model, name, size, CFrame.lookAt((a + b) / 2, b), color, Enum.Material.Wood)
			weld(hand, piece)
		end
		local bone = Color3.fromRGB(165, 139, 104)
		local center = Vector3.new(0, 0, -0.36)
		for side = -1, 1, 2 do
			local bend = Vector3.new(0, side * 0.79, -0.22)
			local tip = Vector3.new(0, side * 1.37, 0.25)
			segment("BowLimb", center, bend, 0.18, bone)
			segment("BowTip", bend, tip, 0.12, bone)
		end
		segment("BowString", Vector3.new(0, -1.37, 0.25), Vector3.new(0, 1.37, 0.25), 0.032, Color3.fromRGB(207, 193, 169))
	end
	addAura(model, torso, phase, config.SecondaryColor)

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15
	humanoid.MaxHealth = phaseConfig.Health
	humanoid.Health = phaseConfig.Health
	humanoid.WalkSpeed = phaseConfig.WalkSpeed
	humanoid.HipHeight = 2.9 * scale
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.AutoRotate = false
	humanoid.Parent = model
	model.PrimaryPart = root
	return model, humanoid, root, head, scale
end

local function getTarget(origin: Vector3, canTarget: (Player) -> boolean, spatialRange: boolean): (Model?, BasePart?, Humanoid?, number)
	local closestModel: Model? = nil
	local closestRoot: BasePart? = nil
	local closestHumanoid: Humanoid? = nil
	local closestDistance = DemonConfig.AggroRadius
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if character and root and humanoid and humanoid.Health > 0 and canTarget(player)
			and CombatUtil.IsInsideArena(root.Position, 10) then
			local distance = if spatialRange then (origin - root.Position).Magnitude else CombatUtil.FlatDistance(origin, root.Position)
			if distance < closestDistance then
				closestModel, closestRoot, closestHumanoid, closestDistance = character, root, humanoid, distance
			end
		end
	end
	return closestModel, closestRoot, closestHumanoid, closestDistance
end

local function damageArea(origin: Vector3, radius: number, damage: number, source: Model, canTarget: (Player) -> boolean)
	for _, player in ipairs(Players:GetPlayers()) do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if root and humanoid and humanoid.Health > 0 and canTarget(player) and CombatUtil.IsInsideArena(root.Position, 10)
			and CombatUtil.FlatDistance(origin, root.Position) <= radius then
			CombatUtil.ApplyEnemyDamage(humanoid, damage)
		end
	end
	fireEffect("DemonImpact", { Position = origin, Radius = radius, Damage = damage, Source = source })
end

local nextProjectileId = 0
local function shootArrow(model: Model, origin: Vector3, direction: Vector3, speed: number, range: number,
	damage: number, areaRadius: number?, wooden: boolean, alive: () -> boolean, canTarget: (Player) -> boolean)
	local ignore = RaycastParams.new()
	ignore.FilterType = Enum.RaycastFilterType.Exclude
	local excluded: { Instance } = { model }
	local activeEnemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if activeEnemiesFolder then
		table.insert(excluded, activeEnemiesFolder)
	end
	ignore.FilterDescendantsInstances = excluded
	local travelled = 0
	local position = origin
	nextProjectileId += 1
	local id = nextProjectileId
	fireEffect("DemonArrow", { Origin = origin, Direction = direction, Speed = speed, Range = range,
		ProjectileId = id, Charged = areaRadius ~= nil, Wooden = wooden })
	while alive() and travelled < range do
		local dt = RunService.Heartbeat:Wait()
		if not alive() then
			break
		end
		local distance = math.min(speed * dt, range - travelled)
		local result = workspace:Raycast(position, direction * distance, ignore)
		if result then
			position = result.Position
			fireEffect("DemonArrowStop", { ProjectileId = id })
			if areaRadius then
				damageArea(position, areaRadius, damage, model, canTarget)
			else
				local hitModel = result.Instance:FindFirstAncestorOfClass("Model")
				local hitHumanoid = hitModel and hitModel:FindFirstChildOfClass("Humanoid")
				local hitPlayer = hitModel and Players:GetPlayerFromCharacter(hitModel)
				if hitHumanoid and hitHumanoid.Health > 0 and hitPlayer and canTarget(hitPlayer)
					and CombatUtil.IsInsideArena(position, 10) then
					CombatUtil.ApplyEnemyDamage(hitHumanoid, damage)
					if not wooden then
						fireEffect("DemonImpact", { Position = position, Radius = 3, Damage = damage, Source = model })
					end
				end
			end
			return
		end
		position += direction * distance
		travelled += distance
	end
	fireEffect("DemonArrowStop", { ProjectileId = id })
end

local function startBrain(model: Model, humanoid: Humanoid, root: BasePart, config: DemonConfig.DemonConfig,
	phase: DemonConfig.Phase, scale: number, damageCycle: number, alive: () -> boolean, canTarget: (Player) -> boolean)
	local phaseConfig = config.Phases[phase]
	local facing = NpcMovement.CreateFacing(root)
	local navigator = NpcMovement.CreateNavigator(model, humanoid, root, 2 * scale, 6 * scale, true)
	local animation = NpcAnimation.Start(humanoid, scale)
	local archer = config.Variant == "Archer"
	local bow = if archer then BowPose.Attach(model) else nil
	local nextThink = os.clock() + math.random() * 0.12
	local nextAttack = 0
	local busyUntil = 0
	local sight = RaycastParams.new()
	sight.FilterType = Enum.RaycastFilterType.Exclude
	sight.RespectCanCollide = true
	local damage = DemonConfig.BaseDamage * phaseConfig.DamageMultiplier * damageCycle

	local function canAttack(): boolean
		return alive() and os.clock() >= ((model:GetAttribute("DisplacedUntil") :: number?) or 0)
	end

	local function hasSight(from: Vector3, to: Vector3, target: Model): boolean
		sight.FilterDescendantsInstances = { model, target, model.Parent :: Instance }
		return not workspace:Raycast(from, to - from, sight)
	end

	local function restBow()
		if bow then
			bow.Rest()
			animation.SetManualPose(false)
		end
	end

	local connection = RunService.Heartbeat:Connect(function()
		local now = os.clock()
		if not alive() or now < nextThink then
			return
		end
		nextThink = now + 0.13
		local speed = phaseConfig.WalkSpeed
			* math.clamp((model:GetAttribute("SpeedMult") :: number?) or 1, 0.05, 2)
		if humanoid.WalkSpeed ~= speed then
			humanoid.WalkSpeed = speed
		end
		if not canAttack() then
			navigator.Stop()
			return
		end
		if now < busyUntil then
			return
		end
		local target, targetRoot, targetHumanoid, distance = getTarget(root.Position, canTarget, archer)
		if not target or not targetRoot or not targetHumanoid then
			navigator.Stop()
			return
		end

		local targetPosition = targetRoot.Position
		local direction = CombatUtil.Flat(targetPosition - root.Position)
		NpcMovement.Face(facing, direction)
		local visible = hasSight(root.Position, targetPosition, target)
		if distance > phaseConfig.AttackRange or not visible then
			navigator.Go(targetPosition, target)
			return
		end

		if archer and distance < (phaseConfig.MinimumRange or 0) and direction.Magnitude > 0.05 then
			navigator.Go(CombatUtil.ClampToArena(root.Position - direction.Unit * 13, 5), target)
		else
			navigator.Stop()
		end
		if now < nextAttack then
			return
		end
		local attackSpeed = math.clamp((model:GetAttribute("AttackSpeedMult") :: number?) or 1, 0.1, 2)
		nextAttack = now + phaseConfig.AttackCooldown / attackSpeed

		if archer then
			local charge = phaseConfig.DrawTime or 0.3
			busyUntil = now + charge + 0.22
			if bow then
				navigator.Stop()
				NpcMovement.Face(facing, bow.BodyDirection(direction))
				animation.SetManualPose(true)
				bow.Draw()
			else
				animation.Attack(true)
				fireEffect("DemonAim", { Position = root.Position, Target = targetPosition, Duration = charge, Charged = phase == 3 })
			end
			task.delay(charge, function()
				if not canAttack() then
					if alive() then
						restBow()
					end
					return
				end
				local targetPlayer = Players:GetPlayerFromCharacter(target)
				local currentPosition = targetRoot.Position
				local origin = if bow then bow.Origin() else root.Position + Vector3.yAxis * 0.6
				local aim = currentPosition - origin
				if not targetPlayer or not canTarget(targetPlayer) or targetHumanoid.Health <= 0 or not targetRoot.Parent
					or (currentPosition - root.Position).Magnitude > phaseConfig.AttackRange
					or not CombatUtil.IsInsideArena(currentPosition, 10) or aim.Magnitude < 0.05
					or not hasSight(origin, currentPosition, target) then
					restBow()
					return
				end
				if bow then
					bow.Release()
					task.delay(0.22, function()
						if alive() then
							restBow()
						end
					end)
				end
				local aimFrame = CFrame.lookAt(Vector3.zero, aim)
				local arrowCount = phaseConfig.SpreadCount or 1
				for index = 1, arrowCount do
					local spread = if arrowCount == 1 then 0 else (index - 2) * 0.14
					local shot = (aimFrame * CFrame.Angles(0, spread, 0)).LookVector
					task.spawn(shootArrow, model, origin, shot, phaseConfig.ProjectileSpeed or 80,
						phaseConfig.ProjectileRange or 55, damage, phaseConfig.AreaRadius, phase == 1, alive, canTarget)
				end
			end)
			return
		end

		if phaseConfig.Lunge and direction.Magnitude > 0.05 then
			root:ApplyImpulse(direction.Unit * (root.AssemblyMass * 24))
		end
		local slam = phaseConfig.GroundSlam and math.random() < 0.35
		animation.Attack(slam == true)
		if slam then
			busyUntil = now + 0.45
			local impact = root.Position
			fireEffect("DemonTelegraph", { Position = impact, Radius = phaseConfig.AreaRadius, Duration = 0.45, Color = config.SecondaryColor })
			task.delay(0.45, function()
				if canAttack() then
					damageArea(impact, phaseConfig.AreaRadius or 14, damage * 1.4, model, canTarget)
				end
			end)
			return
		end

		local function swipe(multiplier: number, critical: boolean)
			if canAttack() and targetHumanoid.Health > 0 and targetRoot.Parent
				and (root.Position - targetRoot.Position).Magnitude <= phaseConfig.AttackRange + 2 then
				CombatUtil.ApplyEnemyDamage(targetHumanoid, damage * multiplier)
				fireEffect("DemonMeleeImpact", { Position = targetRoot.Position, Critical = critical, Damage = damage * multiplier, Source = model })
			end
		end
		local critical = phaseConfig.CriticalChance ~= nil and math.random() < phaseConfig.CriticalChance
		swipe(if critical then 1.75 else 1, critical)
		if phaseConfig.Combo then
			busyUntil = now + 0.22
			task.delay(0.18, function()
				swipe(0.8, false)
			end)
		end
	end)

	return function()
		connection:Disconnect()
		navigator.Destroy()
		animation.Destroy()
		if bow then
			bow.Destroy()
		end
		facing.Enabled = false
	end
end

function Service.Spawn(options: SpawnOptions): DemonInstance
	local config = DemonConfig.Variants[options.Variant]
	local phaseConfig = config.Phases[options.Phase]
	local model, humanoid, root, head, scale = makeDemonModel(config, options.Phase, options.SpawnPosition)
	local damageCycle = options.DamageCycleMultiplier or 1
	local maxHealth = phaseConfig.Health
	local aliveState = true
	local connections: { RBXScriptConnection } = {}
	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsBoss", options.Phase == 3)
	model:SetAttribute("EnemyFamily", "MidRankDemon")
	model:SetAttribute("DemonVariant", options.Variant)
	model:SetAttribute("DemonPhase", options.Phase)
	model:SetAttribute("DamageMultiplier", phaseConfig.DamageMultiplier * damageCycle)
	model:SetAttribute("GoldReward", if options.Phase == 3 then 180 else if options.Phase == 2 then 60 else 15)
	model.Parent = options.Parent
	root:SetNetworkOwner(nil)
	local stopBrain = startBrain(model, humanoid, root, config, options.Phase, scale, damageCycle, function()
		return aliveState and model.Parent ~= nil and humanoid.Health > 0
	end, options.CanTarget or function() return true end)

	local _, phaseLabel, healthFill = addHealthBar(head, config.Name, options.Phase, maxHealth)
	table.insert(connections, humanoid.HealthChanged:Connect(function(health)
		healthFill.Size = UDim2.fromScale(math.clamp(health / maxHealth, 0, 1), 1)
		phaseLabel.Text = string.format("FASE %d · %d / %d HP", options.Phase, math.max(0, math.floor(health)), maxHealth)
	end))

	local function destroy()
		if not aliveState then
			return
		end
		aliveState = false
		stopBrain()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		if model.Parent then
			model:Destroy()
		end
	end

	table.insert(connections, humanoid.Died:Connect(function()
		if not aliveState then
			return
		end
		aliveState = false
		stopBrain()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		options.OnDied(model)
		fireEffect("DemonDeath", { Position = root.Position, Phase = options.Phase, Variant = options.Variant })
		task.delay(DemonConfig.CorpseLifetime, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end))

	return { Model = model, Destroy = destroy }
end

return Service
