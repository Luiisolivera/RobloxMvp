--!strict
-- Banda sonora dinámica en cliente para la batalla contra Kimimaro.
-- Fase 1 (Japanese Shamisen Battle Samurai Rising Blade) -> crossfade suave a Fase 2 (Last Stand of the Shogun),
-- stings de Intro/Victoria, EQ de claridad para que no opaque los SFX y ducking dinámico en impactos grandes.
-- Ignora modelos en modo Galería (`GalleryMode == true`) para no sonar en el Lobby.

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local config = require(ReplicatedStorage.Shared.Configs.KimimaroConfig)
local musicCfg = config.Music

local localPlayer = Players.LocalPlayer

-- Jerarquía de buses aislada para no interferir con ZabuzaMusic ni otros jefes:
-- SoundService -> Master -> Music -> KimimaroMusic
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
local kimimaroMusicGroup = getOrCreateSoundGroup(musicGroup, "KimimaroMusic")
local impactSfxGroup = getOrCreateSoundGroup(masterGroup, "SFX_Impact")

-- Hueco sutil en EQ para abrir el rango donde viven los huesos, cortes y flamas.
local function ensureClarityEqualizer(group: SoundGroup)
	local existing = group:FindFirstChild("CombatClarityPocket")
	if existing and existing:IsA("EqualizerSoundEffect") then
		existing.LowGain = -1.5
		existing.MidGain = -2.8
		existing.HighGain = -1.5
		existing.Enabled = true
		return
	end
	local eq = Instance.new("EqualizerSoundEffect")
	eq.Name = "CombatClarityPocket"
	eq.LowGain = -1.5
	eq.MidGain = -2.8
	eq.HighGain = -1.5
	eq.Enabled = true
	eq.Parent = group
end

ensureClarityEqualizer(kimimaroMusicGroup)

local container = SoundService:FindFirstChild("KimimaroMusic")
if not container then
	container = Instance.new("Folder")
	container.Name = "KimimaroMusic"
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

local function playOneShot2D(
	soundId: string,
	group: SoundGroup,
	volume: number,
	pitch: number,
	variation: number,
	ttl: number,
	fadeOutStart: number?,
	fadeOutDuration: number?
)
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

	if fadeOutStart and fadeOutDuration and fadeOutStart > 0 and fadeOutDuration > 0 then
		task.delay(fadeOutStart, function()
			if cleaned or not sound.Parent then
				return
			end
			local tw = TweenService:Create(
				sound,
				TweenInfo.new(fadeOutDuration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
				{ Volume = 0 }
			)
			tw:Play()
			task.delay(fadeOutDuration, cleanup)
		end)
	end
end

local phase1Track = createTrack("Phase1", musicCfg.Phase1, kimimaroMusicGroup)
local phase2Track = createTrack("Phase2", musicCfg.Phase2, kimimaroMusicGroup)

-- Precarga silenciosa de todos los tracks y stings de batalla.
task.spawn(function()
	local ids = { musicCfg.Phase1, musicCfg.Phase2, musicCfg.IntroSting, musicCfg.VictorySting }
	local tempFolder = Instance.new("Folder")
	tempFolder.Name = "_KimimaroMusicPreload"
	tempFolder.Parent = SoundService
	local tempSounds: { Instance } = {}
	for _, id in ids do
		if typeof(id) == "string" and id ~= "" then
			local s = Instance.new("Sound")
			s.SoundId = id
			s.Volume = 0
			s.Parent = tempFolder
			table.insert(tempSounds, s)
		end
	end
	if #tempSounds > 0 then
		pcall(ContentProvider.PreloadAsync, ContentProvider, tempSounds)
	end
	tempFolder:Destroy()
end)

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
	fadeTo(phase1Track, 0, musicCfg.FadeOutSeconds, true)
	fadeTo(phase2Track, 0, musicCfg.FadeOutSeconds, true)
	currentState = "None"
	task.delay(0.55, function()
		playOneShot2D(musicCfg.VictorySting, kimimaroMusicGroup, musicCfg.VictoryVolume, 1.0, 0, 9.0)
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

for _, inst in CollectionService:GetTagged("KimimaroR15") do
	register(inst)
end
CollectionService:GetInstanceAddedSignal("KimimaroR15"):Connect(register)
CollectionService:GetInstanceRemovedSignal("KimimaroR15"):Connect(unregister)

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
			bestState = if inst:GetAttribute("KimimaroPhase2") == true then "Phase2" else "Phase1"
			bestModel = inst :: Model
		end
	end

	return bestState, bestModel
end

local function applyState(nextState: "None" | "Phase1" | "Phase2", activeModel: Model?)
	if activeModel and not introPlayed[activeModel] then
		introPlayed[activeModel] = true
		engaged[activeModel] = true
		-- Fade-out suave a los 2.5..3.3 s para que no pise la entrada del shamisen.
		playOneShot2D(musicCfg.IntroSting, kimimaroMusicGroup, musicCfg.IntroVolume, 1.0, 0.02, 4.0, 2.5, 0.8)
	end

	if nextState == currentState then
		return
	end
	local prev = currentState
	currentState = nextState

	if nextState == "Phase1" then
		fadeTo(phase1Track, musicCfg.Phase1Volume, if prev == "Phase2" then musicCfg.CrossfadeSeconds else musicCfg.FadeInSeconds, false)
		fadeTo(phase2Track, 0, musicCfg.CrossfadeSeconds, true)
	elseif nextState == "Phase2" then
		fadeTo(phase2Track, musicCfg.Phase2Volume, if prev == "Phase1" then musicCfg.CrossfadeSeconds else musicCfg.FadeInSeconds, false)
		fadeTo(phase1Track, 0, musicCfg.CrossfadeSeconds, true)
	else
		fadeTo(phase1Track, 0, musicCfg.FadeOutSeconds, true)
		fadeTo(phase2Track, 0, musicCfg.FadeOutSeconds, true)
	end
end

-- Ducking dinámico independiente para remates y Bosque de Huesos.
local duckTween: Tween? = nil
local isDucked = false

local function updateDuck()
	local duckUntil = SoundService:GetAttribute("KimimaroMusicDuckUntil")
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
		kimimaroMusicGroup,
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

SoundService:GetAttributeChangedSignal("KimimaroMusicDuckUntil"):Connect(updateDuck)

-- Confirmación sutil de daño recibido por el jugador local durante el combate.
local charConns: { RBXScriptConnection } = {}
local lastPlayerHitAt = 0

local function bindCharacter(character: Model)
	for _, conn in charConns do
		conn:Disconnect()
	end
	table.clear(charConns)

	local function hookHumanoid(hum: Humanoid)
		local lastHp = hum.Health
		table.insert(charConns, hum.HealthChanged:Connect(function(hp)
			local now = os.clock()
			if hp < lastHp
				and hp > 0
				and currentState ~= "None"
				and now - lastPlayerHitAt >= 0.22 then
				lastPlayerHitAt = now
				playOneShot2D(config.Sounds.Combat.PlayerHit, impactSfxGroup, 0.36, 1.0, 0.06, 1.5)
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
end

if localPlayer.Character then
	bindCharacter(localPlayer.Character)
end
localPlayer.CharacterAdded:Connect(bindCharacter)

-- Chequeo ligero cada 0.15 s para transición de fase y ducking dinámico.
task.spawn(function()
	while true do
		local nextState, activeModel = resolveCombatState()
		applyState(nextState, activeModel)
		updateDuck()
		task.wait(0.15)
	end
end)
