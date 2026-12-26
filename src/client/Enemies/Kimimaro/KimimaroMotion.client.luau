--!strict
-- Animación en cliente para Kimimaro R15 (15 piezas).
-- Lee los clips JSON empaquetados en `ReplicatedStorage.GalleryModels.KimimaroR15`
-- (`Walk_Agile`, `Run_Ninja`, `WillowDance`, `CamelliaDance`, `TenFingerBullets`, `BrackenDance`) y los aplica vía `Motor6D.Transform`.
-- Escala la velocidad del ataque activo con `KimimaroAttackSpeed` o el valor en `KimimaroConfig`.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local config = require(ReplicatedStorage.Shared.Configs.KimimaroConfig)
local source = ReplicatedStorage:WaitForChild("GalleryModels"):WaitForChild("KimimaroR15")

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
	maxDist: number,
	maxDuration: number?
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
	Debris:AddItem(sound, if maxDuration and maxDuration > 0 then maxDuration + 0.25 else 4.0)
	sound:Play()
	if maxDuration and maxDuration > 0 then
		local fadeDur = math.clamp(0.14, 0.04, maxDuration * 0.5)
		task.delay(math.max(0, maxDuration - fadeDur), function()
			if not cleaned and sound.Parent then
				TweenService:Create(
					sound,
					TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Volume = 0 }
				):Play()
			end
		end)
		task.delay(maxDuration, function()
			if not cleaned then
				if sound.Parent then
					sound:Stop()
				end
				cleanup()
			end
		end)
	end
end

local LOWER_BODY_JOINTS: { [string]: boolean } = {
	LeftHip = true,
	LeftKnee = true,
	LeftAnkle = true,
	RightHip = true,
	RightKnee = true,
	RightAnkle = true,
}

local RECOVERY_LEG_BLEND_FRAME: { [string]: number } = {
	WillowDance = 64,
	CamelliaDance = 82,
	TenFingerBullets = 80,
	BrackenDance = 92,
}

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
	local willow = loadClip("WillowDance")
	local camellia = loadClip("CamelliaDance")
	local tenFinger = loadClip("TenFingerBullets")
	local bracken = loadClip("BrackenDance")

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

	-- Destello breve marfil al recibir daño, hit-confirm, gruñido y sonido de stun.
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
					if (delta >= 40 and now - lastGruntAt >= 1.5) or (now - lastGruntAt >= 2.8) then
						lastGruntAt = now
						playModelSound(root, config.Sounds.Combat.BossGrunt, bossSfxGroup, 0.40, 1.04, 0.06, 28, 175)
					end
				end
				if not hitFlash then
					local hl = Instance.new("Highlight")
					hl.Name = "KimimaroHitFlash"
					hl.FillColor = Color3.fromRGB(255, 250, 233)
					hl.FillTransparency = 0.38
					hl.OutlineColor = Color3.fromRGB(221, 209, 184)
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
					playModelSound(root, config.Sounds.Combat.Stun, bossSfxGroup, 0.50, 1.08, 0.04, 42, 195, 0.75)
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
		if not root:IsDescendantOf(workspace) or not model:HasTag("KimimaroR15") then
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
		local breath = math.sin(elapsed * 2.2)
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

		local start = model:GetAttribute("KimimaroCast")
		local cancelAt = model:GetAttribute("KimimaroCancelAt")
		local clipName = model:GetAttribute("KimimaroCastClip")
		local activeClip = if clipName == "BrackenDance"
			then bracken
			elseif clipName == "TenFingerBullets"
			then tenFinger
			elseif clipName == "CamelliaDance"
			then camellia
			else willow
		local defaultAtkSpeed = if clipName == "BrackenDance"
			then config.BrackenDanceSpeed
			elseif clipName == "TenFingerBullets"
			then config.TenFingerSpeed
			elseif clipName == "CamelliaDance"
			then config.CamelliaDanceSpeed
			else config.WillowDanceSpeed
		local rawAtkSpeed = model:GetAttribute("KimimaroAttackSpeed")
		local atkSpeed = math.clamp(if typeof(rawAtkSpeed) == "number" then rawAtkSpeed else defaultAtkSpeed, 0.25, 3.0)
		local hum = cachedHum
		local cancelled = typeof(cancelAt) == "number" and typeof(start) == "number" and cancelAt >= start
		local dead = hum ~= nil and hum.Health <= 0
		local cast = if typeof(start) == "number" and not cancelled and not dead
			then math.max(0, (os.clock() - start) * 30 * atkSpeed)
			else math.huge

		-- Pasos sincronizados con locomoción.
		local camera = workspace.CurrentCamera
		if not mode
			and weight > 0.35
			and cast >= #activeClip
			and hum and hum.Health > 0
			and camera and (root.Position - camera.CFrame.Position).Magnitude <= 145 then
			local stepTargets = if isSprint then RUN_STEP_FRAMES else WALK_STEP_FRAMES
			local hitFrame = crossedStepFrame(lastStepIndex, index, #cycle, stepTargets)
			local now = os.clock()
			if hitFrame and now - lastStepAt >= 0.16 then
				lastStepAt = now
				local stepId = if isSprint then config.Sounds.Movement.StepRun else config.Sounds.Movement.StepWalk
				local baseVol = if isSprint then 0.28 else 0.20
				local basePitch = if isSprint then 1.08 else 1.00
				playModelSound(root, stepId, bossSfxGroup, baseVol, basePitch, 0.08, 18, 145)
			end
		end
		lastStepIndex = index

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
			end
			local pose = rest:Lerp(a:Lerp(b, frame - index), weight)
			if cast < #activeClip then
				local k = math.floor(cast)
				local curPose = activeClip[k + 1][i]
				local nextPose = if k + 2 <= #activeClip then activeClip[k + 2][i] else curPose
				local blend = math.clamp(math.min(cast + 1, #activeClip - cast) / 4, 0, 1)
				-- Mientras corre/avanza sacando la espada en CamelliaDance, conserva la zancada en piernas.
				if clipName == "CamelliaDance" and cast < 36 and weight > 0.20 and LOWER_BODY_JOINTS[joint.Name] then
					blend *= math.clamp((cast - 30) / 6, 0, 1)
				end
				-- Al salir de cualquier ataque y empezar a correr, mezcla rápido las piernas hacia Run_Ninja.
				local recFrame = if typeof(clipName) == "string" then RECOVERY_LEG_BLEND_FRAME[clipName] else nil
				if recFrame and cast >= recFrame and weight > 0.15 and LOWER_BODY_JOINTS[joint.Name] then
					blend *= math.clamp(1 - (cast - recFrame) / 4, 0, 1)
				end
				pose = pose:Lerp(curPose:Lerp(nextPose, cast - k), blend)
			end
			joint.Transform = pose
		end
	end)
end

CollectionService:GetInstanceAddedSignal("KimimaroR15"):Connect(animate)
for _, model in CollectionService:GetTagged("KimimaroR15") do
	task.spawn(animate, model)
end

-- Precarga escalonada de clips en segundo plano para evitar tirones al aparecer Kimimaro.
task.spawn(function()
	task.wait(1.2)
	for _, clipName in { "Walk_Agile", "Run_Ninja", "WillowDance", "CamelliaDance", "TenFingerBullets", "BrackenDance" } do
		pcall(loadClip, clipName)
		task.wait()
	end
end)
