--!strict
-- Banda sonora dinámica en cliente para el combate contra Zabuza.
-- Fase 1 (combate base) -> crossfade suave a Fase 2 (Niebla Oculta / Kirigakure),
-- loop ambiental de niebla, filtro submarino en Prisión de Agua, stings de Intro/Victoria
-- y confirmación de daño recibido por el jugador local.
-- Ignora modelos en modo Galería (`GalleryMode == true`) para no sonar en el Lobby.

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local config = require(ReplicatedStorage.Shared.Configs.ZabuzaConfig)
local musicCfg = config.Music

local localPlayer = Players.LocalPlayer

-- Jerarquía de buses: SoundService -> Master -> { Music, Ambience, SFX_Boss, SFX_Impact }.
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
local musicGroup = getOrCreateSoundGroup(masterGroup, "Music")
local ambienceGroup = getOrCreateSoundGroup(masterGroup, "Ambience")
local bossSfxGroup = getOrCreateSoundGroup(masterGroup, "SFX_Boss")
local impactSfxGroup = getOrCreateSoundGroup(masterGroup, "SFX_Impact")

local function getOrCreateEqualizer(parent: SoundGroup, name: string): EqualizerSoundEffect
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("EqualizerSoundEffect") then
		return existing
	end
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Name = name
	eq.Enabled = false
	eq.LowGain = 0
	eq.MidGain = 0
	eq.HighGain = 0
	eq.Parent = parent
	return eq
end

local musicLowPass = getOrCreateEqualizer(musicGroup, "WaterPrisonLowPass")
local ambienceLowPass = getOrCreateEqualizer(ambienceGroup, "WaterPrisonLowPass")

local container = SoundService:FindFirstChild("ZabuzaMusic")
if not container then
	container = Instance.new("Folder")
	container.Name = "ZabuzaMusic"
	container.Parent = SoundService
end

local function createTrack(name: string, soundId: string, group: SoundGroup): Sound
	local existing = container:FindFirstChild(name)
	if existing and existing:IsA("Sound") then
		existing.SoundId = soundId
		existing.SoundGroup = group
		return existing
	end
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = soundId
	sound.Looped = true
	sound.Volume = 0
	sound.SoundGroup = group
	sound.Parent = container
	return sound
end

local function playOneShot2D(soundId: string, group: SoundGroup, volume: number, pitch: number, variation: number, ttl: number)
	if soundId == "" then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = volume
	sound.Looped = false
	sound.SoundGroup = group
	local var = math.clamp(variation, 0, 0.1)
	sound.PlaybackSpeed = pitch * (1 + (math.random() * 2 - 1) * var)
	sound.Parent = container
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
	Debris:AddItem(sound, ttl)
	sound:Play()
end

local phase1Track = createTrack("Phase1", musicCfg.Phase1, musicGroup)
local phase2Track = createTrack("Phase2", musicCfg.Phase2, musicGroup)
local phase2AmbienceTrack = createTrack("Phase2Ambience", config.Sounds.Kirigakure.AmbienceLoop, ambienceGroup)

local activeTweens: { [Sound]: Tween } = {}
local stopTokens: { [Sound]: number } = {}
local currentState: "None" | "Phase1" | "Phase2" = "None"

local function cancelTween(sound: Sound)
	local tw = activeTweens[sound]
	if tw then
		activeTweens[sound] = nil
		tw:Cancel()
	end
end

local function fadeTo(sound: Sound, targetVolume: number, duration: number, stopAtZero: boolean)
	cancelTween(sound)
	local token = (stopTokens[sound] or 0) + 1
	stopTokens[sound] = token

	if targetVolume > 0 and not sound.IsPlaying then
		sound.Volume = 0
		sound:Play()
	end

	local tween = TweenService:Create(
		sound,
		TweenInfo.new(math.max(0.05, duration), Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ Volume = targetVolume }
	)
	activeTweens[sound] = tween
	tween.Completed:Once(function()
		if activeTweens[sound] == tween then
			activeTweens[sound] = nil
		end
		if stopAtZero and stopTokens[sound] == token and targetVolume <= 0.001 then
			sound:Stop()
		end
	end)
	tween:Play()
end

local tracked: { [Instance]: boolean } = {}
local introPlayed: { [Instance]: boolean } = {}
local engaged: { [Instance]: boolean } = {}
local victoryPlayed: { [Instance]: boolean } = {}
local deathConns: { [Instance]: { RBXScriptConnection } } = {}

local function triggerVictoryFor(inst: Instance)
	if not engaged[inst] or victoryPlayed[inst] or inst:GetAttribute("GalleryMode") == true then
		return
	end
	victoryPlayed[inst] = true
	task.delay(0.55, function()
		playOneShot2D(musicCfg.VictorySting, musicGroup, musicCfg.VictoryVolume, 1.0, 0, 9.0)
	end)
end

local function clearDeathConns(inst: Instance)
	local conns = deathConns[inst]
	if conns then
		deathConns[inst] = nil
		for _, conn in conns do
			conn:Disconnect()
		end
	end
end

local function register(inst: Instance)
	if not inst:IsA("Model") then
		return
	end
	tracked[inst] = true
	clearDeathConns(inst)
	local conns: { RBXScriptConnection } = {}
	deathConns[inst] = conns

	local function hookHum(hum: Humanoid)
		table.insert(conns, hum.Died:Connect(function()
			triggerVictoryFor(inst)
		end))
	end

	local existingHum = inst:FindFirstChildOfClass("Humanoid")
	if existingHum then
		hookHum(existingHum)
	else
		local addedConn: RBXScriptConnection? = nil
		addedConn = inst.ChildAdded:Connect(function(child)
			if child:IsA("Humanoid") then
				if addedConn then
					addedConn:Disconnect()
					addedConn = nil
				end
				hookHum(child)
			end
		end)
		table.insert(conns, addedConn :: RBXScriptConnection)
	end
end

local function unregister(inst: Instance)
	if engaged[inst] and not victoryPlayed[inst] then
		local hum = inst:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health <= 0 then
			triggerVictoryFor(inst)
		end
	end
	clearDeathConns(inst)
	tracked[inst] = nil
	introPlayed[inst] = nil
	engaged[inst] = nil
	victoryPlayed[inst] = nil
end

for _, inst in CollectionService:GetTagged("ZabuzaR15") do
	register(inst)
end
CollectionService:GetInstanceAddedSignal("ZabuzaR15"):Connect(register)
CollectionService:GetInstanceRemovedSignal("ZabuzaR15"):Connect(unregister)

local function resolveCombatState(): ("None" | "Phase1" | "Phase2", Model?)
	local character = localPlayer.Character
	local playerRoot = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not playerRoot or not playerRoot:IsA("BasePart") then
		return "None", nil
	end

	local maxDist = musicCfg.MaxAudibleDistance
	local bestDist = math.huge
	local bestState: "None" | "Phase1" | "Phase2" = "None"
	local bestModel: Model? = nil

	for inst in tracked do
		if not inst.Parent or not inst:IsDescendantOf(workspace) then
			continue
		end
		if inst:GetAttribute("GalleryMode") == true then
			continue
		end
		local hum = inst:FindFirstChildOfClass("Humanoid")
		local root = inst:FindFirstChild("HumanoidRootPart")
		if hum and hum.Health <= 0 then
			triggerVictoryFor(inst)
			continue
		end
		if not hum or not root or not root:IsA("BasePart") then
			continue
		end
		local dist = (root.Position - playerRoot.Position).Magnitude
		if dist <= maxDist and dist < bestDist then
			bestDist = dist
			bestState = if inst:GetAttribute("ZabuzaPhase2") == true then "Phase2" else "Phase1"
			bestModel = inst :: Model
		end
	end

	return bestState, bestModel
end

local function applyState(nextState: "None" | "Phase1" | "Phase2", activeModel: Model?)
	if activeModel and not introPlayed[activeModel] then
		introPlayed[activeModel] = true
		engaged[activeModel] = true
		playOneShot2D(config.Sounds.Intro.Sting, bossSfxGroup, musicCfg.IntroVolume, 0.96, 0.03, 3.0)
	end

	if nextState == currentState then
		return
	end
	local prev = currentState
	currentState = nextState

	if nextState == "Phase1" then
		fadeTo(phase1Track, musicCfg.Phase1Volume, if prev == "Phase2" then musicCfg.CrossfadeSeconds else musicCfg.FadeInSeconds, false)
		fadeTo(phase2Track, 0, musicCfg.CrossfadeSeconds, true)
		fadeTo(phase2AmbienceTrack, 0, musicCfg.CrossfadeSeconds, true)
	elseif nextState == "Phase2" then
		fadeTo(phase2Track, musicCfg.Phase2Volume, if prev == "Phase1" then musicCfg.CrossfadeSeconds else musicCfg.FadeInSeconds, false)
		fadeTo(phase2AmbienceTrack, musicCfg.AmbienceVolume, musicCfg.CrossfadeSeconds, false)
		fadeTo(phase1Track, 0, musicCfg.CrossfadeSeconds, true)
	else
		fadeTo(phase1Track, 0, musicCfg.FadeOutSeconds, true)
		fadeTo(phase2Track, 0, musicCfg.FadeOutSeconds, true)
		fadeTo(phase2AmbienceTrack, 0, musicCfg.FadeOutSeconds, true)
	end
end

local duckTween: Tween? = nil
local isDucked = false

local function updateDuck()
	local duckUntil = SoundService:GetAttribute("ZabuzaMusicDuckUntil")
	local shouldDuck = typeof(duckUntil) == "number" and os.clock() < duckUntil
	if shouldDuck == isDucked then
		return
	end
	isDucked = shouldDuck
	if duckTween then
		duckTween:Cancel()
		duckTween = nil
	end
	local targetVol = if shouldDuck then musicCfg.DuckVolumeMultiplier else 1.0
	local dur = if shouldDuck then musicCfg.DuckAttackSeconds else musicCfg.DuckReleaseSeconds
	local tw = TweenService:Create(
		musicGroup,
		TweenInfo.new(math.max(0.04, dur), Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ Volume = targetVol }
	)
	duckTween = tw
	tw.Completed:Once(function()
		if duckTween == tw then
			duckTween = nil
		end
	end)
	tw:Play()
end

SoundService:GetAttributeChangedSignal("ZabuzaMusicDuckUntil"):Connect(updateDuck)

-- Filtro submarino dinámico (`EqualizerSoundEffect`) cuando el jugador está atrapado en Prisión de Agua.
local isSubmerged = false
local eqTweens: { [EqualizerSoundEffect]: Tween } = {}
local eqTokens: { [EqualizerSoundEffect]: number } = {}

local function tweenEqualizer(eq: EqualizerSoundEffect, enabled: boolean, low: number, mid: number, high: number, duration: number)
	local prev = eqTweens[eq]
	if prev then
		eqTweens[eq] = nil
		prev:Cancel()
	end
	local token = (eqTokens[eq] or 0) + 1
	eqTokens[eq] = token
	if enabled then
		eq.Enabled = true
	end
	local tw = TweenService:Create(
		eq,
		TweenInfo.new(math.max(0.04, duration), Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ LowGain = low, MidGain = mid, HighGain = high }
	)
	eqTweens[eq] = tw
	tw.Completed:Once(function()
		if eqTweens[eq] == tw then
			eqTweens[eq] = nil
		end
		if not enabled and eqTokens[eq] == token then
			eq.Enabled = false
		end
	end)
	tw:Play()
end

local function updateUnderwaterFilter()
	local character = localPlayer.Character
	local shouldSubmerge = character ~= nil and character:GetAttribute("ZabuzaWaterPrison") == true
	if shouldSubmerge == isSubmerged then
		return
	end
	isSubmerged = shouldSubmerge
	if shouldSubmerge then
		tweenEqualizer(musicLowPass, true, 2, -8, -20, 0.18)
		tweenEqualizer(ambienceLowPass, true, 2, -8, -20, 0.18)
	else
		tweenEqualizer(musicLowPass, false, 0, 0, 0, 0.25)
		tweenEqualizer(ambienceLowPass, false, 0, 0, 0, 0.25)
	end
end

-- Conexiones del personaje local para filtro instantáneo y sonido de impacto recibido.
local charConns: { RBXScriptConnection } = {}
local lastPlayerHitAt = 0

local function bindCharacter(character: Model)
	for _, conn in charConns do
		conn:Disconnect()
	end
	table.clear(charConns)

	table.insert(charConns, character:GetAttributeChangedSignal("ZabuzaWaterPrison"):Connect(updateUnderwaterFilter))

	local function hookHumanoid(hum: Humanoid)
		local lastHp = hum.Health
		table.insert(charConns, hum.HealthChanged:Connect(function(hp)
			local now = os.clock()
			if hp < lastHp
				and hp > 0
				and currentState ~= "None"
				and character:GetAttribute("ZabuzaWaterPrison") ~= true
				and now - lastPlayerHitAt >= 0.20 then
				lastPlayerHitAt = now
				playOneShot2D(config.Sounds.Combat.PlayerHit, impactSfxGroup, 0.42, 1.0, 0.06, 1.5)
			end
			lastHp = hp
		end))
	end

	local existingHum = character:FindFirstChildOfClass("Humanoid")
	if existingHum then
		hookHumanoid(existingHum)
	else
		local addedConn: RBXScriptConnection? = nil
		addedConn = character.ChildAdded:Connect(function(child)
			if child:IsA("Humanoid") then
				if addedConn then
					addedConn:Disconnect()
					addedConn = nil
				end
				hookHumanoid(child)
			end
		end)
		table.insert(charConns, addedConn :: RBXScriptConnection)
	end

	updateUnderwaterFilter()
end

if localPlayer.Character then
	bindCharacter(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(bindCharacter)

-- Chequeo ligero cada 0.15 s para transición de música, ambiente, filtro submarino y ducking.
task.spawn(function()
	while true do
		local nextState, activeModel = resolveCombatState()
		applyState(nextState, activeModel)
		updateDuck()
		updateUnderwaterFilter()
		task.wait(0.15)
	end
end)
