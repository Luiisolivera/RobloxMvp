--!strict
-- Animación en cliente para Zabuza R15 (15 piezas + Weapon/Kubikiribōchō).
-- Lee los clips JSON empaquetados en `ReplicatedStorage.GalleryModels.ZabuzaR15`
-- (`Walk_Agile`, `Run_Ninja`, `HeavySpinSlash`) y los aplica vía `Motor6D.Transform`.
-- Incluye feedback de combate en cliente: pasos sincronizados, hit-confirm, gruñidos y stun.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local config = require(ReplicatedStorage.Shared.Configs.ZabuzaConfig)
local source = ReplicatedStorage:WaitForChild("GalleryModels"):WaitForChild("ZabuzaR15")

-- Buses de audio compartidos: SoundService -> Master -> { SFX_Boss, SFX_Impact }.
local function getOrCreateSoundGroup(parent: Instance, name: string): SoundGroup
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local group = Instance.new("SoundGroup")
	group.Name = name
	group.Volume = 1
	group.Parent = parent
	return group
end

local masterGroup = getOrCreateSoundGroup(SoundService, "Master")
local bossSfxGroup = getOrCreateSoundGroup(masterGroup, "SFX_Boss")
local impactSfxGroup = getOrCreateSoundGroup(masterGroup, "SFX_Impact")

local function playModelSound(
	parentPart: BasePart,
	soundId: string,
	group: SoundGroup,
	volume: number,
	pitch: number,
	variation: number,
	minDist: number,
	maxDist: number
)
	if soundId == "" or not parentPart.Parent then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.Looped = false
	sound.SoundGroup = group
	local var = math.clamp(variation, 0, 0.1)
	sound.PlaybackSpeed = pitch * (1 + (math.random() * 2 - 1) * var)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = minDist
	sound.RollOffMaxDistance = maxDist
	sound.Parent = parentPart
	local cleaned = false
	local function cleanup()
		if cleaned then
			return
		end
		cleaned = true
		if sound.Parent then
			sound:Destroy()
		end
	end
	sound.Ended:Once(cleanup)
	sound.Stopped:Once(cleanup)
	Debris:AddItem(sound, 4.0)
	sound:Play()
end

-- Frames de apoyo de los pies según `art/Bosses/Zabuza/Motion/MotionManifest.json` (0-indexed en `index`).
local WALK_STEP_FRAMES = { 1, 21 }
local RUN_STEP_FRAMES = { 1, 13 }

local function crossedStepFrame(prevIndex: number, curIndex: number, cycleLen: number, targets: { number }): number?
	if prevIndex < 0 then
		return nil
	end
	for _, target in targets do
		local hit = if curIndex >= prevIndex
			then (prevIndex < target and target <= curIndex)
			else (prevIndex < target and target < cycleLen) or target <= curIndex
		if hit then
			return target
		end
	end
	return nil
end

type Clip = { { CFrame } }
local clips: { [string]: Clip } = {}
local loadingClips: { [string]: boolean } = {}

local function loadClip(name: string): Clip
	while loadingClips[name] do
		task.wait()
	end
	if clips[name] then
		return clips[name]
	end
	loadingClips[name] = true
	local ok, result = pcall(function(): Clip
		local rows = HttpService:JSONDecode((source:WaitForChild(name) :: StringValue).Value)
		local clip: Clip = {}
		for i, row in ipairs(rows) do
			local frame: { CFrame } = {}
			for j, p in ipairs(row) do
				frame[j] = CFrame.new(p[1], p[2], p[3], p[4], p[5], p[6], p[7])
			end
			clip[i] = frame
			if i % 40 == 0 then
				task.wait()
			end
		end
		return clip
	end)
	loadingClips[name] = nil
	if not ok then
		error(result, 0)
	end
	clips[name] = result
	return result
end

local active: { [Instance]: boolean } = {}

local function animate(model: Instance)
	if active[model] then
		return
	end
	active[model] = true
	local root = model:WaitForChild("HumanoidRootPart", 8)
	if not root or not root:IsA("BasePart") then
		active[model] = nil
		return
	end

	local walk = loadClip("Walk_Agile")
	local sprint = loadClip("Run_Ninja")
	local attack = loadClip("HeavySpinSlash")
	local silent = loadClip("SilentKill")
	local prison = loadClip("WaterPrison")
	local dragon = loadClip("WaterDragon")

	if not model.Parent or not root.Parent then
		active[model] = nil
		return
	end

	local joints: { [number]: Motor6D } = {}
	local function bind(child: Instance)
		if child:IsA("Motor6D") then
			local i = child:GetAttribute("PoseIndex")
			if typeof(i) == "number" then
				joints[i] = child
			end
		end
	end
	local added = model.DescendantAdded:Connect(bind)
	for _, child in model:GetDescendants() do
		bind(child)
	end

	-- Destello breve de impacto (hit-flash), hit-confirm y gruñidos en combate real.
	local hitFlash: Highlight? = nil
	local healthConn: RBXScriptConnection? = nil
	local humAddedConn: RBXScriptConnection? = nil
	local stunConn: RBXScriptConnection? = nil
	local flashSeq = 0
	local lastHitSfxAt = 0
	local lastGruntAt = 0
	local lastStunSfxAt = 0
	local lastStunAttr = if typeof(model:GetAttribute("StunnedUntil")) == "number"
		then model:GetAttribute("StunnedUntil") :: number
		else 0
	local cachedHum: Humanoid? = nil

	local function hookHitFlash(hum: Humanoid)
		if healthConn or model:GetAttribute("GalleryMode") then
			return
		end
		local lastHp = hum.Health
		healthConn = hum.HealthChanged:Connect(function(hp)
			if hp < lastHp and not model:GetAttribute("GalleryMode") and model.Parent then
				local delta = lastHp - hp
				local now = os.clock()
				if hp > 0 and root.Parent then
					if now - lastHitSfxAt >= 0.08 then
						lastHitSfxAt = now
						playModelSound(root, config.Sounds.Combat.BossHit, impactSfxGroup, 0.36, 1.0, 0.08, 24, 160)
					end
					if (delta >= 45 and now - lastGruntAt >= 1.5) or (now - lastGruntAt >= 2.8) then
						lastGruntAt = now
						playModelSound(root, config.Sounds.Combat.BossGrunt, bossSfxGroup, 0.42, 0.94, 0.06, 28, 175)
					end
				end
				if not hitFlash then
					local hl = Instance.new("Highlight")
					hl.Name = "ZabuzaHitFlash"
					hl.FillColor = Color3.fromRGB(220, 248, 255)
					hl.FillTransparency = 0.35
					hl.OutlineColor = Color3.fromRGB(129, 206, 233)
					hl.OutlineTransparency = 0.15
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.Adornee = model
					hl.Parent = model
					hitFlash = hl
				end
				hitFlash.Enabled = true
				flashSeq += 1
				local token = flashSeq
				task.delay(0.11, function()
					if flashSeq == token and hitFlash and hitFlash.Parent then
						hitFlash.Enabled = false
					end
				end)
			end
			lastHp = hp
		end)
	end

	local existingHum = model:FindFirstChildOfClass("Humanoid")
	if existingHum then
		cachedHum = existingHum
		hookHitFlash(existingHum)
	elseif not model:GetAttribute("GalleryMode") then
		humAddedConn = model.ChildAdded:Connect(function(child)
			if child:IsA("Humanoid") then
				cachedHum = child
				hookHitFlash(child)
			end
		end)
	end

	if not model:GetAttribute("GalleryMode") then
		stunConn = model:GetAttributeChangedSignal("StunnedUntil"):Connect(function()
			if model:GetAttribute("GalleryMode") then
				return
			end
			local stunnedUntil = model:GetAttribute("StunnedUntil")
			if stunnedUntil == nil then
				lastStunAttr = 0
				return
			end
			if typeof(stunnedUntil) == "number" and stunnedUntil > lastStunAttr then
				lastStunAttr = stunnedUntil
				local now = os.clock()
				if now - lastStunSfxAt >= 0.60 and root.Parent then
					lastStunSfxAt = now
					playModelSound(root, config.Sounds.Combat.Stun, bossSfxGroup, 0.52, 1.05, 0.04, 42, 195)
				end
			end
		end)
	end

	local phase, weight, elapsed = 0, 0, 0
	local lastCycleIsSprint = false
	local lastStepIndex = -1
	local lastStepAt = 0
	local update: RBXScriptConnection
	update = RunService.PreSimulation:Connect(function(dt)
		if not root:IsDescendantOf(workspace) or not model:HasTag("ZabuzaR15") then
			added:Disconnect()
			if healthConn then
				healthConn:Disconnect()
			end
			if humAddedConn then
				humAddedConn:Disconnect()
			end
			if stunConn then
				stunConn:Disconnect()
			end
			if hitFlash then
				hitFlash:Destroy()
			end
			update:Disconnect()
			active[model] = nil
			return
		end
		elapsed += dt
		local breath = math.sin(elapsed * 2.15)
		local mode = model:GetAttribute("GalleryMode")
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		if mode then
			speed = if mode == 3 then 13 elseif mode == 2 then 6 else 0
		end
		local isSprint = speed > 10
		local cycle = if isSprint then sprint else walk
		if isSprint ~= lastCycleIsSprint then
			lastCycleIsSprint = isSprint
			lastStepIndex = -1
		end
		phase = (phase + dt * 30 / #cycle) % 1
		local frame = phase * #cycle
		local index = math.floor(frame)
		weight += (math.clamp(speed / 4, 0, 1) - weight) * (1 - math.exp(-14 * dt))

		local start = model:GetAttribute("ZabuzaCast")
		local variant = model:GetAttribute("ZabuzaAttackVariant")
		local isPrison = variant == "WaterPrison"
		local isDragon = variant == "WaterDragon"
		local isSilent = variant == "SilentKill" or model:GetAttribute("ZabuzaSilent") == true
		local attackClip = if isDragon then dragon elseif isPrison then prison elseif isSilent then silent else attack
		local cast = if typeof(start) == "number" then math.max(0, (os.clock() - start) * 30) else math.huge

		-- Pasos sincronizados con la locomoción (más sigilosos en Fase 2 / Niebla Oculta).
		local hum = cachedHum
		local camera = workspace.CurrentCamera
		if not mode
			and weight > 0.35
			and cast >= #attackClip
			and hum and hum.Health > 0
			and camera and (root.Position - camera.CFrame.Position).Magnitude <= 145 then
			local stepTargets = if isSprint then RUN_STEP_FRAMES else WALK_STEP_FRAMES
			local hitFrame = crossedStepFrame(lastStepIndex, index, #cycle, stepTargets)
			local now = os.clock()
			if hitFrame and now - lastStepAt >= 0.16 then
				lastStepAt = now
				local stealthMult = if model:GetAttribute("ZabuzaPhase2") == true then 0.45 else 1.0
				local stepId = if isSprint then config.Sounds.Movement.StepRun else config.Sounds.Movement.StepWalk
				local baseVol = if isSprint then 0.30 else 0.22
				local basePitch = if isSprint then 1.06 else 0.98
				playModelSound(root, stepId, bossSfxGroup, baseVol * stealthMult, basePitch, 0.08, 18, 145)
			end
		end
		lastStepIndex = index

		-- En Prisión de Agua sostenemos suavemente la pose F19..F24 mientras la esfera esté activa.
		if isPrison and typeof(start) == "number" then
			local prisonUntil = model:GetAttribute("ZabuzaPrisonUntil")
			local holding = typeof(prisonUntil) == "number" and workspace:GetServerTimeNow() < prisonUntil
			if holding and cast > 19 then
				cast = 19 + ((cast - 19) % 5)
			elseif not holding and typeof(prisonUntil) == "number" and prisonUntil == 0 then
				local releaseStart = model:GetAttribute("ZabuzaPrisonReleaseAt")
				if typeof(releaseStart) == "number" then
					cast = 26 + math.max(0, (os.clock() - releaseStart) * 30)
				end
			end
		end

		for i, joint in joints do
			if not joint.Parent then
				joints[i] = nil
				continue
			end
			local a = cycle[index + 1][i]
			local b = cycle[(index + 1) % #cycle + 1][i]
			local rest = CFrame.identity
			if joint.Name == "Waist" then
				rest = CFrame.Angles(breath * 0.015, 0, 0)
			elseif joint.Name == "Neck" then
				rest = CFrame.Angles(-breath * 0.01, 0, 0)
			elseif joint.Name == "LeftShoulder" then
				rest = CFrame.Angles(0, 0, 1.38)
			elseif joint.Name == "RightShoulder" then
				rest = CFrame.Angles(0, 0, -1.34)
			elseif joint.Name == "WeaponGrip" then
				-- La empuñadura queda fija y la hoja pasa por detrás sin tocar el suelo.
				rest = walk[1][i] * CFrame.Angles(0, math.rad(-19), 0)
			end
			local pose = rest:Lerp(a:Lerp(b, frame - index), weight)
			if cast < #attackClip then
				local k = math.floor(cast)
				local curPose = attackClip[k + 1][i]
				local nextPose = if k + 2 <= #attackClip then attackClip[k + 2][i] else curPose
				local blend = math.clamp(math.min(cast + 1, #attackClip - cast) / 4, 0, 1)
				pose = pose:Lerp(curPose:Lerp(nextPose, cast - k), blend)
			end
			joint.Transform = pose
		end
	end)
end

CollectionService:GetInstanceAddedSignal("ZabuzaR15"):Connect(animate)
for _, model in CollectionService:GetTagged("ZabuzaR15") do
	task.spawn(animate, model)
end

-- Precarga escalonada de clips en segundo plano para evitar tirones al aparecer Zabuza.
task.spawn(function()
	task.wait(0.8)
	for _, clipName in { "Walk_Agile", "Run_Ninja", "HeavySpinSlash", "SilentKill", "WaterPrison", "WaterDragon" } do
		pcall(loadClip, clipName)
		task.wait()
	end
end)
