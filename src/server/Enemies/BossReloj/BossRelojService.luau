--!strict
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Configs.BossRelojConfig)
local CombatUtil = require(script.Parent.Parent.Parent.Services.Combat.CombatUtil)
type InRun = (Player) -> boolean
type Target = { player: Player, root: BasePart, hum: Humanoid, range: number }
type Move = { cooldown: number?, duration: number, sample: number?, hits: {number}, damage: {number}? }
type Meteor = { point: { number }, drift: { number }, height: number }
type Planner = (Model, { [string]: any }, Vector3, { Target }) -> { { Meteor } }
local meteorTargets: Planner = (require :: any)(script.Parent.BossRelojMeteorTargets)
local Moves = Config.Moves :: { [string]: Move }
local Walk = Config.Walk
local BossRelojService = {}

local function participant(player: Player, isInRun: InRun, floor: Vector3): (BasePart?, Humanoid?)
	if not isInRun(player) or player:GetAttribute("InDungeon") ~= true then return nil, nil end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and root:IsA("BasePart") and hum and hum.Health > 0 and not character:FindFirstChildOfClass("ForceField")
		and character:GetAttribute("Invulnerable") ~= true
		and math.abs(root.Position.Y - floor.Y) < 10 and CombatUtil.IsInsideArena(root.Position) then
		return root, hum
	end
	return nil, nil
end

local function candidates(isInRun: InRun, floor: Vector3): { Target }
	local list: { Target } = {}
	for _, player in Players:GetPlayers() do
		local root, hum = participant(player, isInRun, floor)
		if root and hum then
			table.insert(list, { player = player, root = root, hum = hum, range = Config.Flat(root.Position - floor).Magnitude })
		end
	end
	table.sort(list, function(a: Target, b: Target)
		if a.range == b.range then return a.player.UserId < b.player.UserId end
		return a.range < b.range
	end)
	return list
end

function BossRelojService.Spawn(floorPosition: Vector3, parent: Instance, onDied: (Model) -> (),
	isInRun: InRun, publishDeath: ((Vector3) -> ())?): Model
	local asset = ServerStorage:WaitForChild("BossRelojAsset")
	local figure = assert(asset:FindFirstChild("BossReloj_Estudio"), "Falta el modelo del reloj"):Clone() :: Model
	local staff = assert(asset:FindFirstChild("ArmaReloj"), "Falta el báculo del reloj"):Clone() :: Model
	figure.Name = "JefeDelReloj"
	local root = assert(figure.PrimaryPart, "Falta la raíz del jefe")
	local fist = assert(figure:FindFirstChild("FistR"), "Falta la mano del jefe") :: BasePart
	local grip = assert(staff.PrimaryPart, "Falta el pivote del báculo")
	-- El báculo conserva su montaje interno y queda unido a la mano.
	staff:PivotTo(CFrame.new(fist.Position + Vector3.new(0, 2.7, -0.8)))
	for _, part in staff:GetDescendants() do
		if part:IsA("BasePart") then part.Anchored = false end
	end
	local gripJoint = Instance.new("Weld")
	gripJoint.Name = "UnionDelBaculo"
	gripJoint.Part0, gripJoint.Part1 = fist, grip
	gripJoint.C0 = fist.CFrame:ToObjectSpace(grip.CFrame)
	gripJoint.Parent = grip
	staff.Parent = figure
	local positions: { [string]: Vector3 } = { Tip = Vector3.new(0, -10.7, 0), Crystal = Vector3.new(0, -6.7, -0.25) }
	for name, position in positions do
		local attachment = Instance.new("Attachment")
		attachment.Name, attachment.Position = name, position
		attachment.Parent = grip
	end
	local controller = figure:FindFirstChildOfClass("AnimationController")
	if controller then controller:Destroy() end

	for _, part in figure:GetDescendants() do
		if part:IsA("BasePart") then
			part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
		end
	end
	root.CanQuery = true
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	humanoid.MaxHealth, humanoid.Health = Config.Health, Config.Health
	humanoid.DisplayName = "Jefe del Reloj"
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = figure
	figure:SetAttribute("IsBoss", true)
	figure:SetAttribute("IsEnemy", true)
	figure:SetAttribute("IdleStart", workspace:GetServerTimeNow())
	figure:SetAttribute("RelojWalking", false)
	-- La figura está construida alrededor de su raíz, situada a 9 studs del suelo.
	figure:PivotTo(CFrame.new(floorPosition + Vector3.yAxis * Config.Height) * CFrame.Angles(0, math.pi, 0))
	figure.Parent = parent
	figure:SetAttribute("RelojPhase", 1)
	CollectionService:AddTag(figure, Config.Tag)


	local running = true
	local attackId, phase, lastEco = 0, 1, nil
	local nextUse: { [string]: number } = {}
	local front = root.CFrame.LookVector
	local state: { [string]: any }? = nil
	local function groundOrigin()
		return root.Position - Vector3.yAxis * Config.Height
	end
	local function publish(value: { [string]: any }?)
		state = value
		figure:SetAttribute(Config.State, if state then HttpService:JSONEncode(state) else nil)
	end
	local function stop()
		running = false
		figure:SetAttribute("RelojWalking", false)
		if state then publish(nil) end
	end
	figure.Destroying:Once(stop)
	humanoid.Died:Once(function()
		if not running then return end
		stop()
		if publishDeath then publishDeath(groundOrigin()) end
		onDied(figure)
	end)

	local function waitUntil(deadline: number, expected: { [string]: any }?)
		while running and figure.Parent and humanoid.Health > 0 do
			if expected and state ~= expected then return false end
			local remaining = deadline - workspace:GetServerTimeNow()
			if remaining <= 0 then return true end
			task.wait(math.min(remaining, 0.12))
		end
		return false
	end

	local castParams = RaycastParams.new()
	castParams.FilterType = Enum.RaycastFilterType.Exclude
	castParams.RespectCanCollide = true
	local function approach(player: Player)
		local excluded: { Instance } = { figure }
		for _, other in Players:GetPlayers() do
			if other.Character then table.insert(excluded, other.Character) end
		end
		castParams.FilterDescendantsInstances = excluded
		local deadline = workspace:GetServerTimeNow() + Walk.maxApproach
		local speed = 0
		local pace = if phase == 2 then Walk.phaseTwoSpeed else Walk.speed
		figure:SetAttribute("RelojWalking", true)
		while running and figure.Parent and humanoid.Health > 0 do
			local dt = 0
			repeat dt += RunService.Heartbeat:Wait() until dt >= 1 / 32 or not running
			dt = math.min(dt, .08)
			if not running or not figure.Parent or humanoid.Health <= 0 then break end
			local now = workspace:GetServerTimeNow()
			local target = participant(player, isInRun, floorPosition)
			local here = groundOrigin()
			local offset = if target then Config.Flat(target.Position - here) else Vector3.zero
			local range = offset.Magnitude
			local remaining = math.min(math.max(0, range - Walk.stop), math.max(0, deadline - now) * pace)
			local desired = math.min(pace, remaining * 3.2)
			speed += math.clamp(desired - speed, -28 * dt, 20 * dt)
			if desired <= .01 and speed < .12 then break end
			local before = root.CFrame
			local facing = before.LookVector
			if range > .05 then
				local dir = offset.Unit
				local yaw = math.atan2(facing:Cross(dir).Y, facing:Dot(dir))
				facing = CFrame.fromAxisAngle(Vector3.yAxis, math.clamp(yaw, -3.8 * dt, 3.8 * dt))
					:VectorToWorldSpace(facing)
			end
			local facingTarget = if range > .05 then math.clamp(facing:Dot(offset.Unit), 0, 1) else 0
			local length = math.min(speed * dt * facingTarget, math.max(0, range - Walk.stop + .35))
			local nextPosition = CombatUtil.ClampToArena(before.Position + facing * length, Walk.arenaMargin)
			local travel = nextPosition - before.Position
			if travel.Magnitude > .0001 then
				local body = CFrame.lookAlong(here + Vector3.yAxis * 4, facing)
				local hit = workspace:Blockcast(body, Vector3.new(4.8, 6.5, 3.8), travel, castParams)
				if hit then
					nextPosition = before.Position + travel.Unit * math.max(0, hit.Distance - .18)
					speed = 0
				end
			end
			local moved = (nextPosition - before.Position).Magnitude > .002
			if not moved and (travel.Magnitude > .002 or now >= deadline + .3) then break end
			-- La raíz anclada arrastra el ensamblaje rígido con una sola escritura.
			root.CFrame = CFrame.lookAlong(nextPosition, facing)
		end
		if running and figure.Parent then figure:SetAttribute("RelojWalking", false) end
		front = root.CFrame.LookVector
	end

	local function attack(name: string, target: Target?)
		local move = Moves[name]
		local start = workspace:GetServerTimeNow() + 0.25
		local origin = groundOrigin()
		attackId += 1
		if target then
			local direction = Config.Flat(target.root.Position - origin)
			if direction.Magnitude > 0.01 then front = direction.Unit end
		end
		local bounds = CombatUtil.GetArenaBounds()
		local arena: { [string]: any } = { center = Config.Pack(bounds.Center), radius = bounds.Radius }
		if bounds.Shape == "Rect" then
			arena.halfX, arena.halfZ = bounds.HalfSizeX, bounds.HalfSizeZ
		end
		local cast: { [string]: any } = { id = attackId, move = name, start = start, origin = Config.Pack(origin),
			forward = Config.Pack(front), arena = arena }
		local function floorPoint(position: Vector3)
			return Config.Pack(Vector3.new(position.X, floorPosition.Y, position.Z))
		end
		if name == "Eco" and target then cast.a = floorPoint(target.root.Position) end
		if name == "Meteoros" then cast.meteors = meteorTargets(figure, arena, origin, candidates(isInRun, origin)) end
		if move.cooldown then nextUse[name] = start + move.cooldown end
		publish(cast)
		if name == "Eco" and target then
			if not waitUntil(start + assert(move.sample), cast) then return end
			local live = participant(target.player, isInRun, floorPosition)
			if not live or live ~= target.root then
				publish(nil)
				return
			end
			cast.b = floorPoint(live.Position)
			publish(cast)
		end
		for index, offset in move.hits do
			if not waitUntil(start + offset, cast) then return end
			-- Una entrada por jugador y exactamente una comprobación por impacto.
			for _, entry in candidates(isInRun, floorPosition) do
				if Config.Contains(cast, index, entry.root.Position) then
					CombatUtil.ApplyEnemyDamage(entry.hum, assert(move.damage)[index], "Special")
				end
			end
		end
		if waitUntil(start + move.duration, cast) then publish(nil) end
	end

	task.spawn(function()
		local orderOne = { "Pulso", "Segundero", "Pendulo" }
		local orderTwo = { "Eco", "Meteoros", "Medianoche", "Segundero", "Pendulo", "Eco", "Pulso" }
		local cursor, last = 1, nil
		if not waitUntil(workspace:GetServerTimeNow() + 2) then return end
		while running and figure.Parent and humanoid.Health > 0 do
			local options = candidates(isInRun, groundOrigin())
			if #options == 0 then
				task.wait(0.25)
				continue
			end
			if RunService:IsStudio() and figure:GetAttribute("RelojStudioAttack") == "Meteoros" then
				figure:SetAttribute("RelojStudioAttack", nil)
				attack("Meteoros", options[1])
				if not waitUntil(workspace:GetServerTimeNow() + .45) then break end
				continue
			end
			if phase == 1 and humanoid.Health <= Config.PhaseHealth then
				phase, cursor = 2, 1
				figure:SetAttribute("RelojPhase", phase)
				attack("Transicion", nil)
				if not waitUntil(workspace:GetServerTimeNow() + 0.45) then break end
				continue
			end
			if options[1].range > Walk.engage then
				approach(options[1].player)
				if not running or not figure.Parent or humanoid.Health <= 0 then break end
				if phase == 1 and humanoid.Health <= Config.PhaseHealth then continue end
				options = candidates(isInRun, groundOrigin())
				if #options == 0 then continue end
			end
			local order = if phase == 1 then orderOne else orderTwo
			local now = workspace:GetServerTimeNow()
			local range = options[1].range
			local selected, slot
			for offset = 0, #order - 1 do
				local index = (cursor + offset - 1) % #order + 1
				local name = order[index]
				local eligible = (name ~= "Pulso" or range <= 22) and (name ~= "Pendulo" or range <= 24)
					and (name ~= "Medianoche" or range <= 36)
				if eligible and now >= (nextUse[name] or 0) then
					if not selected or name ~= last then selected, slot = name, index end
					if name ~= last then break end
				end
			end
			if selected and slot then
				local target = options[1]
				if selected == "Segundero" then
					target = options[#options]
				elseif selected == "Eco" then
					table.sort(options, function(a: Target, b: Target) return a.player.UserId < b.player.UserId end)
					target = options[1]
					for _, option in options do
						if lastEco == nil or option.player.UserId > lastEco then target = option; break end
					end
					lastEco = target.player.UserId
				end
				cursor, last = slot % #order + 1, selected
				attack(selected :: string, target)
			end
			if not waitUntil(workspace:GetServerTimeNow() + (if selected then 0.45 else 0.25)) then break end
		end
	end)
	return figure
end

return BossRelojService
