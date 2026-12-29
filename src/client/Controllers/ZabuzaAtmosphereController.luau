--!strict
-- Atmósfera local de las nueve etapas. Se conserva el nombre del módulo para los proyectos de prueba.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local DEFAULT_BOSS_DENSITY = 0.54
local DEFAULT_BOSS_ROUND = 8
local FOG_TWEEN_DURATION = 0.55
local AUDIO_FADE_DURATION = 0.65

export type AnimalSoundSlot = {
	SoundId: string,
	Volume: number,
}

local ZabuzaAtmosphereController = {}

-- Slots vacíos listos para cargar SoundIds verificados más adelante
ZabuzaAtmosphereController.AnimalSounds = {
	Frogs = { SoundId = "", Volume = 0.35 },
	Crickets = { SoundId = "", Volume = 0.28 },
	SwampBirds = { SoundId = "", Volume = 0.25 },
	WaterLap = { SoundId = "", Volume = 0.22 },
} :: { [string]: AnimalSoundSlot }

local started = false
local ambienceFolder: Folder? = nil
local soundInstances: { [string]: Sound } = {}
local soundTweens: { [string]: Tween } = {}
local fogTween: Tween? = nil
local stageAttrConns: { RBXScriptConnection } = {}
local trackedStage: Model? = nil

local activeId: string? = nil
local savedAtmosphere: Atmosphere? = nil
local savedDensity: number? = nil
local dead = false
local serverRound = 1
local serverBossRound = DEFAULT_BOSS_ROUND

local function getOrCreateAtmosphere(): Atmosphere
	local atm = Lighting:FindFirstChildOfClass("Atmosphere")
	if not atm then
		atm = Instance.new("Atmosphere")
		atm.Parent = Lighting
	end
	return atm
end

local function ensureAmbienceSounds()
	if not ambienceFolder or not ambienceFolder.Parent then
		local existing = SoundService:FindFirstChild("ZabuzaSwampAmbience")
		if existing and existing:IsA("Folder") then
			ambienceFolder = existing
		else
			local folder = Instance.new("Folder")
			folder.Name = "ZabuzaSwampAmbience"
			folder.Parent = SoundService
			ambienceFolder = folder
		end
	end

	for key, slot in pairs(ZabuzaAtmosphereController.AnimalSounds) do
		local snd = soundInstances[key]
		if slot.SoundId ~= "" then
			if not snd or not snd.Parent then
				snd = Instance.new("Sound")
				snd.Name = "Swamp_" .. key
				snd.Looped = true
				snd.Volume = 0
				snd.Parent = ambienceFolder
				soundInstances[key] = snd
			end
			if snd.SoundId ~= slot.SoundId then
				snd.SoundId = slot.SoundId
			end
		elseif snd then
			snd:Stop()
			snd:Destroy()
			soundInstances[key] = nil
		end
	end
end

local function cancelSoundTween(key: string)
	local tw = soundTweens[key]
	if tw then
		tw:Cancel()
		soundTweens[key] = nil
	end
end

local function setAnimalAudioActive(active: boolean)
	ensureAmbienceSounds()
	for key, slot in pairs(ZabuzaAtmosphereController.AnimalSounds) do
		local snd = soundInstances[key]
		if snd and snd.Parent then
			cancelSoundTween(key)
			if active then
				if not snd.IsPlaying then
					snd:Play()
				end
				local tw = TweenService:Create(
					snd,
					TweenInfo.new(AUDIO_FADE_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Volume = slot.Volume }
				)
				soundTweens[key] = tw
				tw:Play()
			else
				local tw = TweenService:Create(
					snd,
					TweenInfo.new(AUDIO_FADE_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Volume = 0 }
				)
				soundTweens[key] = tw
				tw.Completed:Once(function(playbackState: Enum.PlaybackState)
					if playbackState == Enum.PlaybackState.Completed and snd.Parent and snd.Volume <= 0.01 then
						snd:Stop()
					end
				end)
				tw:Play()
			end
		end
	end
end

local function cancelFogTween()
	if fogTween then
		fogTween:Cancel()
		fogTween = nil
	end
end

local function applyFogDensity(targetDensity: number)
	local atm = getOrCreateAtmosphere()
	cancelFogTween()
	local clamped = math.clamp(targetDensity, 0, 1)
	local tw = TweenService:Create(
		atm,
		TweenInfo.new(FOG_TWEEN_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Density = clamped }
	)
	fogTween = tw
	tw:Play()
end

local function disconnectStageAttrs()
	for _, conn in ipairs(stageAttrConns) do
		conn:Disconnect()
	end
	table.clear(stageAttrConns)
	trackedStage = nil
end

local function restore()
	disconnectStageAttrs()
	cancelFogTween()
	setAnimalAudioActive(false)
	if savedAtmosphere and savedAtmosphere.Parent and savedDensity then
		savedAtmosphere.Density = savedDensity
	end
	savedAtmosphere, savedDensity = nil, nil
end

local function evaluateAndApply()
	local stage = trackedStage
	if not stage or not stage.Parent or not activeId or dead then return end
	local roundNum = math.max(1, stage:GetAttribute("ActiveRound") or serverRound)
	local bossRound = stage:GetAttribute("BossRound") or serverBossRound
	local boss = stage:GetAttribute("IsBossRoom") == true or roundNum >= bossRound
	local before = (not boss) and (roundNum >= bossRound - 1)
	local state = stage:GetAttribute("BossFightState")
	local swamp = activeId == "Zabuza"
	local base = stage:GetAttribute("RoomDensity") or 0.3
	local target = if swamp then 0.3 + (roundNum - 1)*0.04 else base + 0.012*(roundNum-1)
	if boss then
		target = if swamp then stage:GetAttribute("BossAtmosphereDensity") or DEFAULT_BOSS_DENSITY else base
		if state=="Victory" then
			target=math.min(0.22,target*0.62)
		elseif state=="Phase2" then
			target=if swamp then 0.59 else target+0.055
		end
	end
	local atm = getOrCreateAtmosphere()
	if savedAtmosphere ~= atm then savedAtmosphere, savedDensity = atm, atm.Density end
	applyFogDensity(math.min(target,0.6))
	setAnimalAudioActive(swamp and not before and not boss)
end

local function syncStage()
	if not activeId or dead then restore() return end
	local stage = workspace:FindFirstChild(activeId .. "Stage")
	if not stage or not stage:IsA("Model") then restore() return end
	if trackedStage ~= stage then
		disconnectStageAttrs()
		trackedStage = stage
		for _,key in {"RoomDensity","ActiveRound","BossRound","IsBossRoom","BossAtmosphereDensity","BossFightState"} do
			table.insert(stageAttrConns,stage:GetAttributeChangedSignal(key):Connect(evaluateAndApply))
		end
	end
	evaluateAndApply()
end

function ZabuzaAtmosphereController.ApplyServerState(state: { [string]: any })
	local inArc = state.Phase ~= "Lobby" and state.InRun ~= false and state.UniverseId=="Naruto"
	local id = if inArc and type(state.ArcStageId)=="string" and state.ArcStageId~="" then state.ArcStageId else nil
	local round = tonumber(state.Round) or 1
	local total = tonumber(state.TotalRounds) or DEFAULT_BOSS_ROUND
	if id==activeId and round==serverRound and total==serverBossRound and trackedStage then return end
	activeId, serverRound, serverBossRound = id, round, total
	syncStage()
end

function ZabuzaAtmosphereController.Start()
	if started then return end
	started = true
	local player = Players.LocalPlayer
	local function watchChar(char: Model)
		local hum = char:WaitForChild("Humanoid",5)
		if not hum or not hum:IsA("Humanoid") or player.Character~=char then return end
		dead = hum.Health<=0
		syncStage()
		hum.Died:Once(function()
			if player.Character==char then
				dead = true
				restore()
			end
		end)
	end
	if player then
		player.CharacterAdded:Connect(watchChar)
		if player.Character then task.spawn(watchChar,player.Character) end
	end
	workspace.ChildAdded:Connect(function(child)
		if activeId and child.Name==activeId.."Stage" then syncStage() end
	end)
	workspace.ChildRemoved:Connect(function(child)
		if child==trackedStage then restore() end
	end)
end

return ZabuzaAtmosphereController
