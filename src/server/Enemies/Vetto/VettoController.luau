--!strict
-- Controlador autoritativo de Vetto como Minijefe activo en Mazmorra de Maná (Black Clover).
-- Integra los 13 movimientos base publicados (Idle, Walk, Run, Strafe L/R, Dash, Backstep,
-- Turn, Hit Flinch, Stagger, Roar, Death) con los 3 ataques firma de VettoCombatService.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Configs = Shared:WaitForChild("Configs")
local VettoConfig = require(Configs:WaitForChild("VettoConfig"))
local MinibossBaseMotionConfig = require(Configs:WaitForChild("MinibossBaseMotionConfig"))

local Services = script.Parent.Parent.Parent:WaitForChild("Services")
local CombatUtil = require(Services:WaitForChild("Combat"):WaitForChild("CombatUtil"))
local NpcMovement = require(Services:WaitForChild("Npc"):WaitForChild("NpcMovement"))
local VettoCombatService = require(script.Parent:WaitForChild("VettoCombatService"))

export type SpawnOptions = {
	SpawnPosition: Vector3,
	Parent: Instance?,
	IsInRun: ((Player) -> boolean)?,
	OnDied: ((model: Model) -> ())?,
}

export type VettoInstance = {
	Model: Model,
	Humanoid: Humanoid,
	Destroy: () -> (),
}

local VettoController = {}

local function getAbilityRemote(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local r = remotes and remotes:FindFirstChild("AbilityEffect")
	return if r and r:IsA("RemoteEvent") then r else nil
end

local function createHealthBar(head: BasePart, title: string): Frame
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthGui"
	gui.Size = UDim2.new(0, 190, 0, 46)
	gui.StudsOffset = Vector3.new(0, 2.8, 0)
	gui.AlwaysOnTop = true
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = title
	nameLabel.TextColor3 = Color3.fromRGB(255, 195, 110)
	nameLabel.TextStrokeTransparency = 0.2
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.TextScaled = true
	nameLabel.Parent = gui

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 0.36, 0)
	bg.Position = UDim2.new(0, 0, 0.56, 0)
	bg.BackgroundColor3 = Color3.fromRGB(24, 18, 28)
	bg.BorderSizePixel = 0
	bg.Parent = gui

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(0, 4)
	bgCorner.Parent = bg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(220, 95, 35)
	fill.BorderSizePixel = 0
	fill.Parent = bg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 4)
	fillCorner.Parent = fill

	return fill
end

local function findGroundY(pos: Vector3, ignoreModel: Model): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { ignoreModel }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(pos + Vector3.new(0, 14, 0), Vector3.new(0, -60, 0), params)
	if hit then
		return hit.Position.Y
	end
	return pos.Y
end

local function buildVettoRig(spawnPos: Vector3, parent: Instance): (Model, BasePart, Humanoid, Frame)
	local template = ServerStorage:FindFirstChild("VettoRig")
	assert(template and template:IsA("Model"), "[VettoController] Falta ServerStorage.VettoRig")

	local model = template:Clone()
	model.Name = "BC_Vetto_MiniBoss"

	-- Quitar AnimationController para evitar conflicto con el Animator del Humanoid
	local oldAC = model:FindFirstChildOfClass("AnimationController")
	if oldAC then oldAC:Destroy() end

	local body = model:FindFirstChild("VettoBody")
	assert(body and body:IsA("BasePart"), "[VettoController] Falta VettoBody en VettoRig")

	-- Escalar usando la altura real Y de VettoBody (evita rotación de WorldPivot en GetBoundingBox)
	local scaleFactor = VettoConfig.ScaleHeight / math.max(0.1, body.Size.Y)
	model:ScaleTo(model:GetScale() * scaleFactor)

	local halfY = body.Size.Y * 0.5
	local hrpSize = Vector3.new(3.4, 4.0, 2.6)
	local groundY = findGroundY(spawnPos, model)

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Size = hrpSize
	hrp.Transparency = 1
	hrp.Anchored = false
	hrp.CanCollide = true
	hrp.CanTouch = true
	hrp.CanQuery = true
	hrp.RootPriority = 10
	hrp.CFrame = CFrame.new(spawnPos.X, groundY + halfY, spawnPos.Z)
	hrp.Parent = model

	-- Alinear VettoBody exactamente con HumanoidRootPart (ambos miran hacia -Z)
	body.Anchored = false
	body.CanCollide = false
	body.CanTouch = false
	body.CanQuery = false
	body.Massless = true
	body.CFrame = hrp.CFrame

	local bodyWeld = Instance.new("WeldConstraint")
	bodyWeld.Name = "VettoBodyWeld"
	bodyWeld.Part0 = hrp
	bodyWeld.Part1 = body
	bodyWeld.Parent = body

	-- Pieza invisible para barra de vida y referencias de cabeza
	local head = Instance.new("Part")
	head.Name = "Head"
	head.Size = Vector3.new(2, 2, 2)
	head.Transparency = 1
	head.Anchored = false
	head.CanCollide = false
	head.CanTouch = false
	head.CanQuery = false
	head.Massless = true
	head.CFrame = hrp.CFrame * CFrame.new(0, halfY * 0.72, 0)
	head.Parent = model

	local headWeld = Instance.new("WeldConstraint")
	headWeld.Part0 = hrp
	headWeld.Part1 = head
	headWeld.Parent = head

	local humanoid = Instance.new("Humanoid")
	humanoid.MaxHealth = VettoConfig.Health
	humanoid.Health = VettoConfig.Health
	humanoid.WalkSpeed = VettoConfig.WalkSpeed
	humanoid.HipHeight = math.max(0.5, halfY - hrpSize.Y * 0.5)
	humanoid.AutoRotate = false
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.Parent = model

	local animator = Instance.new("Animator")
	animator.Parent = humanoid

	-- Quitar scripts/valores innecesarios heredados de la galería
	for _, desc in model:GetDescendants() do
		if desc:IsA("BaseScript") then
			desc:Destroy()
		end
	end

	model.PrimaryPart = hrp
	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsBoss", true)
	model:SetAttribute("ArchetypeId", VettoConfig.ArchetypeId)
	model:SetAttribute("VettoCombatManaged", true)
	model:SetAttribute("VettoStudioAnim", "")
	model:SetAttribute("VettoStudioAnimSeq", 0)
	model:SetAttribute("GoldReward", VettoConfig.Rewards.Gold)
	model:SetAttribute("Phase", 1)

	local healthFill = createHealthBar(head, VettoConfig.ShortName)

	model.Parent = parent
	pcall(function()
		hrp:SetNetworkOwner(nil)
	end)

	return model, hrp, humanoid, healthFill
end

local function loadBaseTracks(humanoid: Humanoid): { [string]: AnimationTrack }
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local tracks: { [string]: AnimationTrack } = {}
	local vettoCfg = MinibossBaseMotionConfig.Characters.Vetto
	for name, animId in pairs(vettoCfg.AnimationIds) do
		local def = MinibossBaseMotionConfig.BaseLibrary[name]
		if def and string.match(animId, "^rbxassetid://%d+$") then
			local anim = Instance.new("Animation")
			anim.AnimationId = animId
			local ok, track = pcall(function()
				return (animator :: Animator):LoadAnimation(anim)
			end)
			anim:Destroy()
			if ok and track then
				track.Priority = def.Priority
				track.Looped = def.Looped
				tracks[name] = track
			end
		end
	end
	return tracks
end

function VettoController.Spawn(options: SpawnOptions): VettoInstance
	local isInRun = options.IsInRun or function(_p: Player): boolean return true end
	local parent = options.Parent or workspace
	local model, hrp, humanoid, healthFill = buildVettoRig(options.SpawnPosition, parent)

	local tracks: { [string]: AnimationTrack } = {}
	local facing = NpcMovement.CreateFacing(hrp)
	local navigator = NpcMovement.CreateNavigator(model, humanoid, hrp, 2.2, VettoConfig.ScaleHeight, false)

	local alive = true
	local destroyed = false
	local phase = 1
	local busyAction = false -- true durante rugido, dash, backstep, stagger
	local currentLoco: AnimationTrack? = nil
	local connections: { RBXScriptConnection } = {}

	local lastDash = 0
	local lastBackstep = 0
	local lastStagger = -VettoConfig.StaggerImmunity
	local poiseDamageLog: { { Time: number, Amount: number } } = {}
	local prevHp = humanoid.Health
	local activeDrive: LinearVelocity? = nil

	local function stopDrive()
		if activeDrive then
			activeDrive:Destroy()
			activeDrive = nil
		end
	end

	local function stopLocomotion()
		if currentLoco then
			pcall(function() currentLoco:Stop(0.12) end)
			currentLoco = nil
		end
	end

	local motionSequence = 0
	local function playBaseOnce(name: string, _fadeIn: number?): AnimationTrack?
		if not alive then return nil end
		motionSequence += 1
		local sequence = motionSequence
		local def = MinibossBaseMotionConfig.BaseLibrary[name]
		if not def then return nil end
		model:SetAttribute("VettoMotionStart", workspace:GetServerTimeNow())
		model:SetAttribute("VettoMotion", name)
		task.delay(def.DurationSeconds, function()
			if model.Parent and motionSequence == sequence and not VettoCombatService.IsAttacking(model) then
				model:SetAttribute("VettoMotion", "")
			end
		end)
		return nil
	end

	local function updateLocomotion(isStrafingDir: number?)
		if not alive or busyAction or VettoCombatService.IsAttacking(model) then
			return
		end
		local vel = hrp.AssemblyLinearVelocity
		local planarSpeed = Vector2.new(vel.X, vel.Z).Magnitude
		local desiredName = "Idle_Combat"
		if isStrafingDir and isStrafingDir ~= 0 then
			desiredName = if isStrafingDir < 0 then "Strafe_Left" else "Strafe_Right"
		elseif planarSpeed >= 0.6 then
			desiredName = if planarSpeed > 13.5 then "Run_Predator" else "Walk_Stalk"
		end
		local track = tracks[desiredName]
		if not track then return end
		if currentLoco ~= track then
			if currentLoco then currentLoco:Stop(0.15) end
			currentLoco = track
			track:Play(0.15)
		end
		if desiredName == "Idle_Combat" then
			track:AdjustSpeed(1)
		else
			local base = if desiredName == "Run_Predator" then 16 else 10
			track:AdjustSpeed(math.clamp(planarSpeed / base, 0.55, 1.9))
		end
	end

	local function findNearestTarget(): (Model?, BasePart?, number)
		local nearestChar: Model? = nil
		local nearestRoot: BasePart? = nil
		local nearestDist = math.huge

		for _, player in Players:GetPlayers() do
			if isInRun(player) then
				local ch = player.Character
				local r = ch and ch:FindFirstChild("HumanoidRootPart")
				local h = ch and ch:FindFirstChildOfClass("Humanoid")
				if ch and r and r:IsA("BasePart") and h and h.Health > 0 then
					if CombatUtil.IsInsideArena(r.Position, 24) then
						local d = CombatUtil.FlatDistance(r.Position, hrp.Position)
						if d < nearestDist then
							nearestDist = d
							nearestChar = ch
							nearestRoot = r
						end
					end
				end
			end
		end

		local alliesFolder = workspace:FindFirstChild("ActiveAllies")
		if alliesFolder then
			for _, ally in alliesFolder:GetChildren() do
				if ally:IsA("Model") then
					local r = ally:FindFirstChild("HumanoidRootPart")
					local h = ally:FindFirstChildOfClass("Humanoid")
					if r and r:IsA("BasePart") and h and h.Health > 0 then
						local d = CombatUtil.FlatDistance(r.Position, hrp.Position)
						if d < nearestDist then
							nearestDist = d
							nearestChar = ally
							nearestRoot = r
						end
					end
				end
			end
		end

		return nearestChar, nearestRoot, nearestDist
	end

	local function faceTargetPos(pos: Vector3)
		local dir = Vector3.new(pos.X - hrp.Position.X, 0, pos.Z - hrp.Position.Z)
		if dir.Magnitude > 0.1 then
			NpcMovement.Face(facing, dir.Unit)
		end
	end

	local function fireEnrageVfx()
		local r = getAbilityRemote()
		if r then
			r:FireAllClients("VettoEnrage", {
				Model = model,
				CFrame = hrp.CFrame,
				Scale = VettoConfig.ScaleHeight / 10,
			})
		end
	end

	local function doDash(dir: Vector3, speed: number, duration: number, animName: string)
		busyAction = true
		stopLocomotion()
		navigator.Stop()
		if animName == "Dash_Burst" then
			NpcMovement.Face(facing, dir)
		end
		playBaseOnce(animName, 0.08)

		stopDrive()
		local drive = CombatUtil.CreateHorizontalDrive(hrp, "VettoDashDrive")
		activeDrive = drive

		local elapsed = 0
		while alive and elapsed < duration do
			local nextPos = hrp.Position + dir * (speed * 0.05)
			if not CombatUtil.IsInsideArena(nextPos, -2) then
				break
			end
			drive.PlaneVelocity = Vector2.new(dir.X * speed, dir.Z * speed)
			elapsed += RunService.Heartbeat:Wait()
		end
		stopDrive()
		busyAction = false
	end

	local function enterPhase2()
		if phase >= 2 or not alive then return end
		phase = 2
		model:SetAttribute("Phase", 2)
		VettoCombatService.InterruptAttack(model, "Phase2")
		busyAction = true
		stopDrive()
		stopLocomotion()
		navigator.Stop()
		humanoid.WalkSpeed = VettoConfig.EnragedWalkSpeed
		fireEnrageVfx()
		playBaseOnce("Roar_Enrage", 0.1)
		task.wait(VettoConfig.Phase2RoarDuration)
		busyAction = false
	end

	local function doStagger()
		if not alive then return end
		lastStagger = os.clock()
		VettoCombatService.InterruptAttack(model, "Stagger")
		busyAction = true
		stopDrive()
		stopLocomotion()
		navigator.Stop()
		model:SetAttribute("Staggered", true)
		playBaseOnce("Stagger_Knee", 0.1)
		task.wait(VettoConfig.StaggerDuration)
		if model.Parent then
			model:SetAttribute("Staggered", false)
		end
		busyAction = false
	end

	local pendingPhase2 = false
	local pendingStagger = false

	-- Barra de vida, poise/stagger y transición a Fase 2
	table.insert(connections, humanoid.HealthChanged:Connect(function(newHp: number)
		local ratio = math.clamp(newHp / math.max(1, humanoid.MaxHealth), 0, 1)
		healthFill.Size = UDim2.fromScale(ratio, 1)

		local deltaDmg = prevHp - newHp
		prevHp = newHp
		if not alive or newHp <= 0 then return end

		if deltaDmg > 0 then
			local now = os.clock()
			table.insert(poiseDamageLog, { Time = now, Amount = deltaDmg })
			local totalRecent = 0
			for i = #poiseDamageLog, 1, -1 do
				if now - poiseDamageLog[i].Time > VettoConfig.PoiseWindow then
					table.remove(poiseDamageLog, i)
				else
					totalRecent += poiseDamageLog[i].Amount
				end
			end

			if deltaDmg >= VettoConfig.HeavyHitInterruptDamage and not busyAction then
				playBaseOnce("Hit_PoiseFlinch", 0.06)
			end

			if totalRecent >= VettoConfig.PoiseBreakDamage and (now - lastStagger) >= VettoConfig.StaggerImmunity then
				table.clear(poiseDamageLog)
				pendingStagger = true
			end
		end

		if phase == 1 and ratio <= VettoConfig.Phase2HealthRatio then
			pendingPhase2 = true
		end
	end))

	local function cleanup()
		if destroyed then return end
		destroyed = true
		alive = false
		VettoCombatService.InterruptAttack(model, "Destroy")
		stopDrive()
		stopLocomotion()
		navigator.Destroy()
		facing:Destroy()
		for _, c in connections do
			pcall(function() c:Disconnect() end)
		end
		table.clear(connections)
		for _, t in pairs(tracks) do
			pcall(function() t:Stop(0.1) end)
			pcall(function() t:Destroy() end)
		end
		table.clear(tracks)
	end

	table.insert(connections, humanoid.Died:Connect(function()
		if not alive then return end
		alive = false
		VettoCombatService.InterruptAttack(model, "Death")
		stopDrive()
		stopLocomotion()
		navigator.Stop()
		facing.Enabled = false
		hrp.Anchored = true
		alive = true
		playBaseOnce("Death_Collapse", 0.1)
		alive = false
		if options.OnDied then
			options.OnDied(model)
		end
		task.delay(VettoConfig.DeathCleanupDelay, function()
			cleanup()
			if model.Parent then
				model:Destroy()
			end
		end)
	end))

	table.insert(connections, model.Destroying:Connect(cleanup))

	-- Actualización suave de locomoción
	table.insert(connections, RunService.Heartbeat:Connect(function()
		if not alive then return end
		if not busyAction and not VettoCombatService.IsAttacking(model) then
			updateLocomotion(nil)
		end
	end))

	-- Bucle principal de IA agresiva de Minijefe
	task.spawn(function()
		-- Rugido de presentación al aparecer en la Mazmorra de Maná
		busyAction = true
		local introChar, introRoot = findNearestTarget()
		if introRoot then
			faceTargetPos(introRoot.Position)
		end
		fireEnrageVfx()
		playBaseOnce("Roar_Enrage", 0.12)
		task.wait(VettoConfig.IntroRoarDuration)
		busyAction = false

		local strafeSign = 1
		while alive and model.Parent and humanoid.Health > 0 do
			if pendingPhase2 then
				pendingPhase2 = false
				enterPhase2()
				continue
			end
			if pendingStagger then
				pendingStagger = false
				doStagger()
				continue
			end

			local now = os.clock()
			local stunnedUntil = (model:GetAttribute("StunnedUntil") :: number?) or 0
			local displacedUntil = (model:GetAttribute("DisplacedUntil") :: number?) or 0
			if now < stunnedUntil or now < displacedUntil then
				navigator.Stop()
				task.wait(0.1)
				continue
			end

			if VettoCombatService.IsAttacking(model) then
				navigator.Stop()
				local _, tRoot = findNearestTarget()
				if tRoot and model:GetAttribute("ActiveAttack") ~= "Attack_MythicalBeast" then
					faceTargetPos(tRoot.Position)
				end
				task.wait(0.08)
				continue
			end

			local speedMult = math.clamp((model:GetAttribute("SpeedMult") :: number?) or 1, 0.2, 1.8)
			local baseSpd = if phase >= 2 then VettoConfig.EnragedWalkSpeed else VettoConfig.WalkSpeed
			humanoid.WalkSpeed = baseSpd * speedMult

			local targetChar, targetRoot, dist = findNearestTarget()
			if not targetChar or not targetRoot then
				navigator.Stop()
				task.wait(0.25)
				continue
			end

			faceTargetPos(targetRoot.Position)
			local flatDelta = Vector3.new(targetRoot.Position.X - hrp.Position.X, 0, targetRoot.Position.Z - hrp.Position.Z)
			local dir = if flatDelta.Magnitude > 0.1 then flatDelta.Unit else Vector3.new(0, 0, -1)

			-- 1. En Fase 2: priorizar Magia de Bestia Mítica si está disponible y en rango
			if phase >= 2
				and dist <= VettoConfig.Attacks.MythicalBeast.Range
				and VettoCombatService.GetRemainingCooldown(model, "Attack_MythicalBeast") <= 0 then
				navigator.Stop()
				stopLocomotion()
				faceTargetPos(targetRoot.Position)
				if VettoCombatService.ExecuteAttack(model, "Attack_MythicalBeast", isInRun) then
					task.wait(VettoConfig.Attacks.MythicalBeast.TotalDuration + (if phase >= 2 then VettoConfig.EnragedRecoveryTime else VettoConfig.RecoveryTime))
					continue
				end
			end

			-- 2. Rango cuerpo a cuerpo: alternar Maldición al Contacto (alto daño) y Garra de Oso
			if dist <= VettoConfig.Attacks.BeastMagic.Range then
				navigator.Stop()
				stopLocomotion()
				faceTargetPos(targetRoot.Position)

				local chosenAttack: string? = nil
				if VettoCombatService.GetRemainingCooldown(model, "Attack_CurseGrip") <= 0 then
					chosenAttack = "Attack_CurseGrip"
				elseif VettoCombatService.GetRemainingCooldown(model, "Attack_BeastMagic") <= 0 then
					chosenAttack = "Attack_BeastMagic"
				end

				if chosenAttack then
					local dur = if chosenAttack == "Attack_CurseGrip"
						then VettoConfig.Attacks.CurseGrip.TotalDuration
						else VettoConfig.Attacks.BeastMagic.TotalDuration
					if VettoCombatService.ExecuteAttack(model, chosenAttack, isInRun) then
						local rec = if phase >= 2 then VettoConfig.EnragedRecoveryTime else VettoConfig.RecoveryTime
						task.wait(dur + rec * 0.3)
						-- Tras golpear en Fase 2 ocasionalmente retroceder con Backstep_Evade
						if alive and not VettoCombatService.IsAttacking(model) and phase >= 2
							and (os.clock() - lastBackstep) >= VettoConfig.BackstepCooldown then
							lastBackstep = os.clock()
							doDash(-dir, VettoConfig.BackstepSpeed, VettoConfig.BackstepDuration, "Backstep_Evade")
						else
							task.wait(rec * 0.5)
						end
						continue
					end
				else
					-- Mientras espera enfriamientos, rodear al jugador en guardia (Strafe)
					local right = dir:Cross(Vector3.yAxis)
					local strafeTarget = CombatUtil.ClampToArena(hrp.Position + right * (strafeSign * 10), 4)
					strafeSign = -strafeSign
					updateLocomotion(strafeSign)
					navigator.Go(strafeTarget, targetChar)
					task.wait(VettoConfig.StrafeDuration * 0.65)
					continue
				end
			end

			-- 3. Rango medio/largo: Dash_Burst explosivo para cerrar distancia
			if dist >= VettoConfig.DashRangeMin
				and dist <= VettoConfig.DashRangeMax
				and (now - lastDash) >= VettoConfig.DashCooldown then
				lastDash = now
				doDash(dir, VettoConfig.DashSpeed, VettoConfig.DashDuration, "Dash_Burst")
				continue
			end

			-- 4. Persecución activa (Walk_Stalk cerca, Run_Predator lejos)
			humanoid.WalkSpeed = (if dist > VettoConfig.RunThresholdDistance then baseSpd else VettoConfig.StalkSpeed) * speedMult
			navigator.Go(targetRoot.Position, targetChar)
			task.wait(0.18)
		end
	end)

	return {
		Model = model,
		Humanoid = humanoid,
		Destroy = function()
			cleanup()
			if model.Parent then
				model:Destroy()
			end
		end,
	}
end

return VettoController
