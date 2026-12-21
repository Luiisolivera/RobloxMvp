local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Config = require(ReplicatedStorage.Shared.Configs.BossRelojConfig)
local CombatUtil = require(script.Parent.Parent.Parent.Services.Combat.CombatUtil)
local meteorTargets = require(script.Parent.BossRelojMeteorTargets)
local Moves = Config.Moves
local BossRelojService = {}

local function footOffset(root, humanoid)
	local offset = root.Size.Y / 2 + humanoid.HipHeight
	if humanoid.RigType == Enum.HumanoidRigType.R6 then
		local leg = root.Parent:FindFirstChild("Left Leg")
		if leg and leg:IsA("BasePart") then offset += leg.Size.Y end
	end
	return offset
end

-- Interseca el anillo con el desplazamiento relativo entre dos muestras.
local function sweptVoidHit(cast, previous, current, oldTime, elapsed, feetOffset)
	local move = Moves.TajoVacio
	local a = previous - Config.VoidSweepCenter(cast, oldTime)
	local b = current - Config.VoidSweepCenter(cast, elapsed)
	local ceiling = move.height + move.thickness / 2 + feetOffset
	if a.Y > ceiling and b.Y > ceiling then return false end
	if a.Y > ceiling then a = a:Lerp(b, (a.Y - ceiling) / (a.Y - b.Y)) end
	if b.Y > ceiling then b = b:Lerp(a, (b.Y - ceiling) / (b.Y - a.Y)) end
	a, b = Config.Flat(a), Config.Flat(b)
	local segment = b - a
	local lengthSquared = segment:Dot(segment)
	local nearest = if lengthSquared > 0 then a + segment * math.clamp(-a:Dot(segment) / lengthSquared, 0, 1) else a
	return nearest.Magnitude <= move.outerRadius and math.max(a.Magnitude, b.Magnitude) >= move.innerRadius
end

local function participant(player, isInRun, floor)
	if not isInRun(player) or player:GetAttribute("InDungeon") ~= true then return end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if root and hum and hum.Health > 0 and not character:FindFirstChildOfClass("ForceField")
		and character:GetAttribute("Invulnerable") ~= true
		and math.abs(root.Position.Y - floor.Y) < 10 and CombatUtil.IsInsideArena(root.Position) then
		return root, hum
	end
end

local function candidates(isInRun, floor)
	local list = {}
	for _, player in Players:GetPlayers() do
		local root, hum = participant(player, isInRun, floor)
		if root then
			table.insert(list, { player = player, root = root, hum = hum, range = Config.Flat(root.Position - floor).Magnitude })
		end
	end
	table.sort(list, function(a, b)
		if a.range == b.range then return a.player.UserId < b.player.UserId end
		return a.range < b.range
	end)
	return list
end

function BossRelojService.Spawn(floorPosition, parent, onDied, isInRun, publishDeath)
	local asset = ServerStorage:WaitForChild("BossRelojAsset")
	local figure = assert(asset:FindFirstChild("BossReloj_Estudio"), "Falta el modelo del reloj"):Clone()
	local staff = assert(asset:FindFirstChild("ArmaReloj"), "Falta el báculo del reloj"):Clone()
	figure.Name = "JefeDelReloj"
	local root = assert(figure.PrimaryPart, "Falta la raíz del jefe")
	local fist = assert(figure:FindFirstChild("FistR"), "Falta la mano del jefe")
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
	for name, position in { Tip = Vector3.new(0, -10.7, 0), Crystal = Vector3.new(0, -6.7, -0.25) } do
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
	local attackId, phase = 0, 1
	local nextUse = {}
	local front = root.CFrame.LookVector
	local state
	local function groundOrigin()
		return root.Position - Vector3.yAxis * Config.Height
	end
	local function publish(value)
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

	local function waitUntil(deadline, expected)
		while running and figure.Parent and humanoid.Health > 0 do
			if expected and state ~= expected then return false end
			local remaining = deadline - workspace:GetServerTimeNow()
			if remaining <= 0 then return true end
			task.wait(math.min(remaining, 0.12))
		end
		return false
	end

	local function sweepVoid(cast)
		local move = Moves.TajoVacio
		local finish = Config.VoidSweepDuration(cast)
		local previous = {}
		local struck = {}
		local elapsed = workspace:GetServerTimeNow() - cast.start
		while running and figure.Parent and humanoid.Health > 0 and state == cast do
			for _, player in Players:GetPlayers() do
				local characterRoot, hum = participant(player, isInRun, floorPosition)
				local earlier = previous[player]
				if characterRoot and not struck[player] then
					local position = characterRoot.Position
					previous[player] = { root = characterRoot, position = position, time = elapsed }
					if elapsed >= move.launch then
						local oldPosition = position
						if earlier and earlier.root == characterRoot then
							oldPosition = earlier.position
							if earlier.time < move.launch and elapsed > earlier.time then
								oldPosition = oldPosition:Lerp(position, (move.launch - earlier.time) / (elapsed - earlier.time))
							end
						end
						local oldTime = if earlier and earlier.root == characterRoot then earlier.time else elapsed
						if sweptVoidHit(cast, oldPosition, position, oldTime, elapsed, footOffset(characterRoot, hum)) then
							struck[player] = true
							hum:TakeDamage(move.damage)
							characterRoot.Parent:SetAttribute("RelojTajoImpacto", workspace:GetServerTimeNow())
						end
					end
				else
					previous[player] = nil
				end
			end
			if elapsed >= finish then break end
			RunService.Heartbeat:Wait()
			elapsed = workspace:GetServerTimeNow() - cast.start
		end
		if waitUntil(cast.start + finish + move.fade, cast) then publish(nil) end
	end

	local function attack(name, target)
		local move = Moves[name]
		local origin = groundOrigin()
		attackId += 1
		if target then
			local direction = Config.Flat(target.root.Position - origin)
			if direction.Magnitude > 0.01 then front = direction.Unit end
		end
		local bounds = CombatUtil.GetArenaBounds()
		local arena = { center = Config.Pack(bounds.Center), radius = bounds.Radius }
		if bounds.Shape == "Rect" then
			arena.halfX, arena.halfZ = bounds.HalfSizeX, bounds.HalfSizeZ
		end
		local sweep
		if name == "TajoVacio" then
			local offset = 4.5
			local limit = move.range
			-- Busca el último centro dentro de la arena sobre la dirección fijada al apuntar.
			if not Config.InArena(arena, origin + front * limit) then
				local lower, upper = 0, limit
				for _ = 1, 12 do
					local middle = (lower + upper) / 2
					if Config.InArena(arena, origin + front * middle) then lower = middle else upper = middle end
				end
				limit = lower
			end
			offset = math.min(offset, limit)
			sweep = { offset = offset, range = math.max(.1, limit - offset) }
			root.CFrame = CFrame.lookAlong(root.Position, front)
		end
		local start = workspace:GetServerTimeNow() + .25
		local cast = { id = attackId, move = name, start = start, origin = Config.Pack(origin), sweep = sweep,
			forward = Config.Pack(front), arena = arena }
		if name == "Meteoros" then cast.meteors = meteorTargets(figure, arena, origin, candidates(isInRun, origin)) end
		if move.cooldown then nextUse[name] = start + move.cooldown end
		publish(cast)
		if sweep then
			sweepVoid(cast)
			return
		end
		for index, offset in move.hits do
			if not waitUntil(start + offset, cast) then return end
			-- Una entrada por jugador y exactamente una comprobación por impacto.
			for _, entry in candidates(isInRun, floorPosition) do
				if Config.Contains(cast, index, entry.root.Position) then
					entry.hum:TakeDamage(move.damage[index])
				end
			end
		end
		if waitUntil(start + move.duration, cast) then publish(nil) end
	end

	task.spawn(function()
		local order = { "TajoVacio", "Meteoros" }
		local cursor = 1
		if not waitUntil(workspace:GetServerTimeNow() + 2) then return end
		while running and figure.Parent and humanoid.Health > 0 do
			local options = candidates(isInRun, groundOrigin())
			if #options == 0 then
				task.wait(0.25)
				continue
			end
			local forced = if RunService:IsStudio() then figure:GetAttribute("RelojStudioAttack") else nil
			if forced == "Meteoros" or forced == "TajoVacio" then
				figure:SetAttribute("RelojStudioAttack", nil)
				attack(forced, options[1])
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
			local now = workspace:GetServerTimeNow()
			local selected
			for offset = 0, #order - 1 do
				local index = (cursor + offset - 1) % #order + 1
				local name = order[index]
				if now >= (nextUse[name] or 0) then
					selected = name
					cursor = index % #order + 1
					break
				end
			end
			if selected then attack(selected, options[1]) end
			if not waitUntil(workspace:GetServerTimeNow() + (if selected then 0.45 else 0.25)) then break end
		end
	end)
	return figure
end

return BossRelojService
