--!strict
-- Controlador centralizado de Audio y SFX en cliente.
-- Prioriza sonidos subidos por el equipo en ReplicatedStorage.Assets.Audio.<Nombre>
-- y usa un catálogo fallback liviano para feedback inmediato sin errores si faltan pistas.
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio).

local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local AudioController = {}

type SoundSpec = {
	SoundId: string,
	Volume: number,
	Pitch: number,
	PitchJitter: number?,
	IsUI: boolean?,
}

-- Catálogo fallback de SFX (se reemplaza automáticamente si existe un Sound homónimo en ReplicatedStorage.Assets.Audio)
local SFX_CATALOG: { [string]: SoundSpec } = {
	BasicCast = { SoundId = "rbxassetid://9120386436", Volume = 0.22, Pitch = 1.05, PitchJitter = 0.08 },
	SkillCast = { SoundId = "rbxassetid://9120386436", Volume = 0.34, Pitch = 0.90, PitchJitter = 0.06 },
	UltimateCast = { SoundId = "rbxassetid://9120386436", Volume = 0.48, Pitch = 0.68, PitchJitter = 0.04 },
	Hit = { SoundId = "rbxassetid://9120386436", Volume = 0.25, Pitch = 1.25, PitchJitter = 0.10 },
	CritHit = { SoundId = "rbxassetid://9120386436", Volume = 0.36, Pitch = 1.45, PitchJitter = 0.06 },
	Dash = { SoundId = "rbxassetid://9120386436", Volume = 0.28, Pitch = 1.35, PitchJitter = 0.06 },
	Dodge = { SoundId = "rbxassetid://9120386436", Volume = 0.28, Pitch = 1.60, PitchJitter = 0.05 },
	Revive = { SoundId = "rbxassetid://9120386436", Volume = 0.45, Pitch = 1.15, PitchJitter = 0.02 },
	LevelUp = { SoundId = "rbxassetid://9120386436", Volume = 0.38, Pitch = 1.30, PitchJitter = 0.02, IsUI = true },
	ShopBuy = { SoundId = "rbxassetid://9120386436", Volume = 0.30, Pitch = 1.40, PitchJitter = 0.03, IsUI = true },
	ShopReroll = { SoundId = "rbxassetid://9120386436", Volume = 0.28, Pitch = 1.20, PitchJitter = 0.04, IsUI = true },
	RoomClear = { SoundId = "rbxassetid://9120386436", Volume = 0.42, Pitch = 1.10, PitchJitter = 0.02, IsUI = true },
	BossAlert = { SoundId = "rbxassetid://9120386436", Volume = 0.50, Pitch = 0.60, PitchJitter = 0.01, IsUI = true },
	Victory = { SoundId = "rbxassetid://9120386436", Volume = 0.45, Pitch = 1.22, PitchJitter = 0.0, IsUI = true },
	Defeat = { SoundId = "rbxassetid://9120386436", Volume = 0.42, Pitch = 0.55, PitchJitter = 0.0, IsUI = true },
	ButtonClick = { SoundId = "rbxassetid://9120386436", Volume = 0.16, Pitch = 1.50, PitchJitter = 0.03, IsUI = true },
}

local masterGroup: SoundGroup? = nil
local sfxGroup: SoundGroup? = nil
local uiGroup: SoundGroup? = nil
local musicGroup: SoundGroup? = nil

local currentMusic: Sound? = nil
local currentMusicName = ""
local isMuted = false
local initialized = false

local function getOrCreateGroup(name: string, parent: Instance, volume: number): SoundGroup
	local existing = parent:FindFirstChild(name)
	if existing and existing:IsA("SoundGroup") then
		return existing
	end
	local g = Instance.new("SoundGroup")
	g.Name = name
	g.Volume = volume
	g.Parent = parent
	return g
end

local function getAudioFolder(): Folder?
	local assets = ReplicatedStorage:FindFirstChild("Assets")
	if not assets then
		return nil
	end
	local audio = assets:FindFirstChild("Audio")
	if audio and audio:IsA("Folder") then
		return audio
	end
	return nil
end

function AudioController.Init()
	if initialized then
		return
	end
	initialized = true
	masterGroup = getOrCreateGroup("SD_AudioMaster", SoundService, 1.0)
	sfxGroup = getOrCreateGroup("SD_SFX", masterGroup :: SoundGroup, 0.85)
	uiGroup = getOrCreateGroup("SD_UI", masterGroup :: SoundGroup, 0.80)
	musicGroup = getOrCreateGroup("SD_Music", masterGroup :: SoundGroup, 0.42)
end

function AudioController.IsMuted(): boolean
	return isMuted
end

function AudioController.SetMuted(muted: boolean)
	isMuted = muted
	if masterGroup then
		masterGroup.Volume = if muted then 0 else 1.0
	end
end

function AudioController.ToggleMute(): boolean
	AudioController.SetMuted(not isMuted)
	return isMuted
end

function AudioController.PlaySFX(name: string, position: Vector3?)
	if not initialized then
		AudioController.Init()
	end
	if isMuted then
		return
	end

	local spec = SFX_CATALOG[name]
	local audioFolder = getAudioFolder()
	local customTemplate = audioFolder and audioFolder:FindFirstChild(name)

	local sound: Sound
	local cleanupTarget: Instance

	if customTemplate and customTemplate:IsA("Sound") then
		sound = customTemplate:Clone()
	elseif spec then
		sound = Instance.new("Sound")
		sound.SoundId = spec.SoundId
		sound.Volume = spec.Volume
		local jitter = spec.PitchJitter or 0
		sound.PlaybackSpeed = math.max(0.25, spec.Pitch + (math.random() * 2 - 1) * jitter)
	else
		return
	end

	sound.SoundGroup = if spec and spec.IsUI then uiGroup else sfxGroup

	if position and workspace.Terrain then
		local attachment = Instance.new("Attachment")
		attachment.Name = "SD_SFX_" .. name
		attachment.WorldPosition = position
		attachment.Parent = workspace.Terrain
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 12
		sound.RollOffMaxDistance = 95
		sound.Parent = attachment
		cleanupTarget = attachment
	else
		sound.Parent = SoundService
		cleanupTarget = sound
	end

	local ok = pcall(function()
		sound:Play()
	end)
	if not ok then
		cleanupTarget:Destroy()
		return
	end
	Debris:AddItem(cleanupTarget, 4)
end

-- Gestiona música ambiental por fase (solo reproduce si existe la pista Music_<Fase> en ReplicatedStorage.Assets.Audio)
function AudioController.SetMusicPhase(phase: string)
	if not initialized then
		AudioController.Init()
	end
	local trackName = if phase == "Boss"
		then "Music_Boss"
		elseif phase == "Combat" then "Music_Combat"
		elseif phase == "Shop" then "Music_Shop"
		else "Music_Lobby"

	if currentMusicName == trackName then
		return
	end
	currentMusicName = trackName

	local prev = currentMusic
	if prev then
		local fadeOut = TweenService:Create(prev, TweenInfo.new(0.8), { Volume = 0 })
		fadeOut:Play()
		fadeOut.Completed:Connect(function()
			prev:Stop()
			prev:Destroy()
		end)
		currentMusic = nil
	end

	local audioFolder = getAudioFolder()
	local template = audioFolder and audioFolder:FindFirstChild(trackName)
	if not template or not template:IsA("Sound") then
		return
	end

	local nextSound = template:Clone()
	local targetVol = if template.Volume > 0 then template.Volume else 0.4
	nextSound.Looped = true
	nextSound.Volume = 0
	nextSound.SoundGroup = musicGroup
	nextSound.Parent = SoundService
	currentMusic = nextSound

	pcall(function()
		nextSound:Play()
	end)
	TweenService:Create(nextSound, TweenInfo.new(0.9), { Volume = targetVol }):Play()
end

return AudioController
