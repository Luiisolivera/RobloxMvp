--!strict
-- Efectos visuales anime capa por capa + audio limpio para "Danza del Sauce" (Kimimaro) v2.
-- Usa mallas 3D blancas `EditableMesh` (`KimimaroVFXShapes`) con capas de respaldo tinta oscuro,
-- huesos largos paralelos alineados al puño exacto (±X), estelas blancas `Trail` en brazos,
-- seguimiento EN VIVO del torso de Kimimaro y limpieza inmediata al morir o cancelar.

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local spr = require(ReplicatedStorage.ThirdParty.spr)
local config = require(ReplicatedStorage.Shared.Configs.KimimaroConfig)
local arena = require(ReplicatedStorage.Shared.ArenaMath)
local primitives = require(script.Parent.Parent.VFXPrimitives)
local shapes = require(script.Parent.KimimaroVFXShapes)

type EffectScope = primitives.EffectScope

local KimimaroVFX = {}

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
local kimimaroSfxGroup = getOrCreateSoundGroup(bossSfxGroup, "KimimaroSFX")
kimimaroSfxGroup.Volume = 0.85

-- Compresor suave compartido para controlar picos al apilar capas sin opacar entre sí ni tapar la música.
do
	local existingComp = kimimaroSfxGroup:FindFirstChild("CombatGlueCompressor")
	local comp: CompressorSoundEffect
	if existingComp and existingComp:IsA("CompressorSoundEffect") then
		comp = existingComp
	else
		comp = Instance.new("CompressorSoundEffect")
		comp.Name = "CombatGlueCompressor"
		comp.Parent = kimimaroSfxGroup
	end
	comp.Threshold = -9
	comp.Ratio = 2.6
	comp.Attack = 0.012
	comp.Release = 0.14
	comp.GainMakeup = 0
	comp.Enabled = true
end

local function signalMusicDuck(durationSeconds: number, preview: boolean)
	if preview or durationSeconds <= 0 then
		return
	end
	local untilTime = os.clock() + durationSeconds
	local current = SoundService:GetAttribute("KimimaroMusicDuckUntil")
	if typeof(current) ~= "number" or untilTime > current then
		SoundService:SetAttribute("KimimaroMusicDuckUntil", untilTime)
	end
end

-- Precarga silenciosa de todos los sonidos activos de Kimimaro para evitar retrasos/cortes en el primer ataque.
task.spawn(function()
	local ids: { string } = {}
	local seen: { [string]: boolean } = {}
	local function collect(tbl: { [any]: any })
		for _, v in tbl do
			if typeof(v) == "string" and v ~= "" and string.find(v, "rbxassetid://", 1, true) == 1 then
				if not seen[v] then
					seen[v] = true
					table.insert(ids, v)
				end
			elseif typeof(v) == "table" then
				collect(v)
			end
		end
	end
	collect(config.Sounds)
	if #ids == 0 then
		return
	end
	local tempFolder = Instance.new("Folder")
	tempFolder.Name = "_KimimaroAudioPreload"
	tempFolder.Parent = SoundService
	local tempSounds: { Instance } = table.create(#ids)
	for i, id in ids do
		local s = Instance.new("Sound")
		s.SoundId = id
		s.Volume = 0
		s.Parent = tempFolder
		tempSounds[i] = s
	end
	pcall(ContentProvider.PreloadAsync, ContentProvider, tempSounds)
	tempFolder:Destroy()
end)

type AttackSoundOptions = {
	Volume: number?,
	Pitch: number?,
	Variation: number?,
	MaxConcurrent: number?,
	MinDistance: number?,
	MaxDistance: number?,
	Group: SoundGroup?,
	MaxDuration: number?,
	FadeOut: number?,
}

local activeAudioVoices: { [string]: number } = {}

local function getKimimaroAudioFolder(): Folder
	local existing = workspace:FindFirstChild("KimimaroAudioFX")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "KimimaroAudioFX"
	folder.Parent = workspace
	return folder
end

-- Reproduce audio desacoplado de `clearKimimaroEffect` / `scope:Destroy()` para que ningún sonido ya disparado se corte a medias.
local function playAttackSound(position: Vector3, id: string, options: AttackSoundOptions?): Sound?
	if id == "" then
		return nil
	end
	local opts: AttackSoundOptions = options or {}
	local maxConc = opts.MaxConcurrent or 5
	local count = activeAudioVoices[id] or 0
	if count >= maxConc then
		return nil
	end

	local holder = Instance.new("Part")
	holder.Name = "KimimaroSFX"
	holder.Size = Vector3.one * 0.05
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Position = position
	holder.Parent = getKimimaroAudioFolder()

	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = opts.Volume or 1
	sound.Looped = false
	sound.SoundGroup = if opts.Group and opts.Group ~= bossSfxGroup then opts.Group else kimimaroSfxGroup
	local variation = math.clamp(opts.Variation or 0, 0, 0.1)
	sound.PlaybackSpeed = (opts.Pitch or 1) * (1 + (math.random() * 2 - 1) * variation)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = opts.MinDistance or 60
	sound.RollOffMaxDistance = opts.MaxDistance or 230
	sound.Parent = holder

	activeAudioVoices[id] = count + 1
	local active = true
	local function releaseVoice()
		if not active then
			return
		end
		active = false
		local left = (activeAudioVoices[id] or 1) - 1
		activeAudioVoices[id] = if left > 0 then left else nil
	end
	local function finish()
		if not active then
			return
		end
		releaseVoice()
		if holder.Parent then
			holder:Destroy()
		end
	end

	holder.Destroying:Once(releaseVoice)
	sound.Ended:Once(finish)
	sound.Stopped:Once(finish)
	Debris:AddItem(holder, 12)
	sound:Play()

	if opts.MaxDuration and opts.MaxDuration > 0 then
		local maxDur = opts.MaxDuration
		local fadeDur = math.clamp(opts.FadeOut or 0.30, 0.06, maxDur * 0.6)
		task.spawn(function()
			if not sound.IsLoaded then
				local waitStart = os.clock()
				while active and sound.Parent and not sound.IsLoaded and (os.clock() - waitStart) < 0.8 do
					task.wait(0.03)
				end
			end
			if not active or not sound.Parent then
				return
			end
			local lead = math.max(0, maxDur - fadeDur)
			if lead > 0 then
				task.wait(lead)
			end
			if not active or not sound.Parent then
				return
			end
			local fade = TweenService:Create(
				sound,
				TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Volume = 0 }
			)
			fade:Play()
			task.wait(fadeDur)
			if not active then
				return
			end
			if sound.Parent then
				sound:Stop()
			end
			finish()
		end)
	end

	return sound
end

local UP = Vector3.yAxis
local WHITE = Color3.fromRGB(255, 255, 255)
local IVORY = Color3.fromRGB(255, 251, 236)
local BONE = Color3.fromRGB(221, 209, 184)
local LAVENDER = Color3.fromRGB(214, 192, 255)
local VIOLET_RIM = Color3.fromRGB(122, 92, 188)
local VIOLET_INK = Color3.fromRGB(54, 40, 84)
local ICE_BLUE = Color3.fromRGB(175, 226, 255)
local FLAME_BLUE = Color3.fromRGB(58, 148, 255)
local DEEP_BLUE = Color3.fromRGB(20, 62, 145)
local INK = Color3.fromRGB(36, 31, 43)
local INK_GREY = Color3.fromRGB(70, 66, 82)
local DUST = Color3.fromRGB(52, 48, 60)
local SMOKE_TEX = "rbxasset://textures/particles/smoke_main.dds"
local SPARK_TEX = "rbxasset://textures/particles/sparkles_main.dds"

local function isCasterStopped(caster: Model?, startStun: number, startDisplaced: number): boolean
	if not caster then
		return false
	end
	if not caster.Parent or not caster:IsDescendantOf(workspace) then
		return true
	end
	local hum = caster:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health <= 0 then
		return true
	end
	local stunned = caster:GetAttribute("StunnedUntil")
	if typeof(stunned) == "number" and stunned > startStun then
		return true
	end
	local displaced = caster:GetAttribute("DisplacedUntil")
	if typeof(displaced) == "number" and displaced > startDisplaced then
		return true
	end
	return false
end

local function liveRootCF(caster: Model?, fallback: CFrame): CFrame
	if caster and caster.PrimaryPart and caster.PrimaryPart.Parent then
		return caster.PrimaryPart.CFrame
	end
	return fallback
end

local function liveFloorPos(caster: Model?, fallbackPose: CFrame, groundOffset: number): Vector3
	local cf = liveRootCF(caster, fallbackPose)
	return Vector3.new(cf.Position.X, cf.Position.Y - groundOffset, cf.Position.Z)
end

-- Ajuste visual de altura al suelo real (ej. montículo musgoso en Kimimaro_Z5) sin tocar hitboxes del servidor.
local function resolveVisualFloorY(pos: Vector3, fallbackY: number): number
	local excluded: { Instance } = {}
	for _, folderName in { "ActiveEnemies", "ActiveAllies", "ClientVFX", "KimimaroAudioFX" } do
		local folder = workspace:FindFirstChild(folderName)
		if folder then
			table.insert(excluded, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(excluded, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = excluded
	local hit = workspace:Raycast(Vector3.new(pos.X, fallbackY + 12, pos.Z), Vector3.new(0, -18, 0), params)
	if hit and hit.Position.Y >= fallbackY - 0.5 and hit.Position.Y <= fallbackY + 6.5 then
		return hit.Position.Y
	end
	return fallbackY
end

local function styleLayer(part: MeshPart, color: Color3, neon: boolean, transparency: number, parent: Instance, scope: EffectScope)
	part.Color = color
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Transparency = if part:GetAttribute("FallbackInvisible") == true then 1 else transparency
	part.Parent = parent
	scope:Add(part)
end

local function makePointLight(scope: EffectScope, parent: Instance, range: number, brightness: number, color: Color3): PointLight
	local light = Instance.new("PointLight")
	light.Range = range
	light.Brightness = brightness
	light.Color = color
	light.Shadows = false
	light.Parent = parent
	scope:Add(light)
	return light
end

-- Huesos largos paralelos saliendo exactamente del puño de cada brazo de bloque (±X)
-- + estela blanca pura `Trail` para marcar los cortes durante el combo.
local function spawnArmBoneBladesAndTrails(scope: EffectScope, caster: Model, retractDelay: number)
	local handSpecs: { { Name: string, Wrist: string, OutDir: Vector3 } } = {
		{ Name = "LeftHand", Wrist = "LeftWristRigAttachment", OutDir = Vector3.new(1, 0, 0) },
		{ Name = "RightHand", Wrist = "RightWristRigAttachment", OutDir = Vector3.new(-1, 0, 0) },
	}

	local extValue = Instance.new("NumberValue")
	extValue.Name = "WillowBoneExtension"
	extValue.Value = 0.05
	extValue.Parent = caster
	scope:Add(extValue)

	type SpikeEntry = {
		Weld: Weld,
		BasePos: Vector3,
		Dir: Vector3,
		Length: number,
		Mesh: SpecialMesh,
		Part: BasePart,
	}
	local spikes: { SpikeEntry } = {}
	local trails: { Trail } = {}

	local function createSpike(hand: BasePart, basePos: Vector3, outDir: Vector3, length: number, thickness: number, name: string)
		local spike = Instance.new("WedgePart")
		spike.Name = name
		spike.Material = Enum.Material.SmoothPlastic
		spike.Color = IVORY
		spike.Size = Vector3.new(thickness, length, thickness * 0.72)
		spike.CanCollide = false
		spike.CanQuery = false
		spike.CanTouch = false
		spike.Massless = true
		spike.CastShadow = false
		spike:SetAttribute("KimimaroTempBone", true)
		spike.Parent = caster
		scope:Add(spike)

		-- Eje +Y de la cuña hacia `outDir` (±X)
		local right = outDir:Cross(Vector3.zAxis).Unit
		local look = right:Cross(outDir).Unit
		local rotCF = CFrame.fromMatrix(Vector3.zero, right, outDir, look)

		local weld = Instance.new("Weld")
		weld.Name = name .. "Weld"
		weld.Part0 = hand
		weld.Part1 = spike
		weld.C0 = CFrame.new(basePos) * rotCF
		weld.Parent = spike
		scope:Add(weld)

		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Wedge
		mesh.Scale = Vector3.new(1, 0.08, 1)
		mesh.Parent = spike

		table.insert(spikes, {
			Weld = weld,
			BasePos = basePos,
			Dir = outDir,
			Length = length,
			Mesh = mesh,
			Part = spike,
		})
	end

	for _, info in handSpecs do
		local hand = caster:FindFirstChild(info.Name)
		if not hand or not hand:IsA("BasePart") then
			continue
		end
		local wrist = hand:FindFirstChild(info.Wrist)
		local wristPos = if wrist and wrist:IsA("Attachment") then wrist.Position else (-info.OutDir * 1.55)
		-- Exactamente desde el extremo del puño de bloque (antes de la hoja base larga)
		local fistBase = wristPos + info.OutDir * 0.48
		createSpike(hand, fistBase + Vector3.new(0, 0, 0.24), info.OutDir, config.BoneBladeLength, 0.22, "WillowBonePrimary")
		createSpike(hand, fistBase + Vector3.new(0, 0, -0.24), info.OutDir, config.BoneBladeSecondaryLength, 0.18, "WillowBoneSecondary")

		-- Estela blanca pura `Trail` a lo largo del hueso de cada brazo
		local a0 = Instance.new("Attachment")
		a0.Position = fistBase + info.OutDir * 0.8
		a0.Parent = hand
		local a1 = Instance.new("Attachment")
		a1.Position = fistBase + info.OutDir * (config.BoneBladeLength + 0.5)
		a1.Parent = hand
		scope:Add(a0)
		scope:Add(a1)

		local tr = Instance.new("Trail")
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.Texture = ""
		tr.FaceCamera = true
		tr.Lifetime = 0.16
		tr.MinLength = 0.08
		tr.Color = ColorSequence.new(WHITE, IVORY)
		tr.LightEmission = 1.0
		tr.Brightness = 3.2
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.0),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		tr.Parent = hand
		scope:Add(tr)
		table.insert(trails, tr)
	end

	local conn = RunService.RenderStepped:Connect(function()
		if scope.Destroyed then
			return
		end
		local e = math.clamp(extValue.Value, 0.02, 1.25)
		for _, sp in spikes do
			if sp.Part.Parent and sp.Weld.Parent then
				local rotOnly = sp.Weld.C0 - sp.Weld.C0.Position
				local shift = sp.BasePos + sp.Dir * (sp.Length * 0.45 * e)
				sp.Weld.C0 = CFrame.new(shift) * rotOnly
				sp.Mesh.Scale = Vector3.new(1, e, 1)
			end
		end
	end)
	scope:Add(conn)

	spr.target(extValue, 0.60, 18, { Value = 1.0 })
	scope:Delay(retractDelay, function()
		if not scope.Destroyed then
			for _, tr in trails do
				if tr.Parent then
					tr.Enabled = false
				end
			end
			if extValue.Parent then
				spr.target(extValue, 0.85, 10, { Value = 0.04 })
			end
		end
	end)
end

-- Capa de pétalos/astillas blancas 3D volando radialmente (exacto a 00:01.000 y 00:03.500–00:03.917)
local function spawnBonePetalVolley(
	scope: EffectScope,
	parent: Instance,
	origin: Vector3,
	count: number,
	minDist: number,
	maxDist: number,
	duration: number,
	scale: number,
	flatBias: number
)
	type Petal = { Part: MeshPart, Dir: Vector3, Dist: number, StartLen: number }
	local petals: { Petal } = {}
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2 + (math.random() - 0.5) * 0.35
		local elev = (math.random() * 2 - 1) * (1 - flatBias)
		local dir = Vector3.new(math.cos(ang), elev * 0.65, math.sin(ang)).Unit
		local p = shapes.Clone("BonePetal")
		local baseLen = 0.8 + math.random() * 0.9
		p.Size = Vector3.new(0.22 * scale, 0.10 * scale, 1.35 * scale * baseLen)
		styleLayer(p, WHITE, true, 0.0, parent, scope)
		local startPos = origin + dir * 1.1
		p.CFrame = CFrame.lookAt(startPos, startPos + dir)
		table.insert(petals, {
			Part = p,
			Dir = dir,
			Dist = minDist + math.random() * (maxDist - minDist),
			StartLen = baseLen,
		})
	end

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			for _, pt in petals do
				if pt.Part.Parent then
					pt.Part:Destroy()
				end
			end
			return
		end
		local ease = 1 - (1 - alpha) * (1 - alpha)
		local fade = math.clamp((alpha - 0.35) / 0.65, 0, 1)
		for _, pt in petals do
			if pt.Part.Parent then
				local pos = origin + pt.Dir * (1.1 + pt.Dist * ease)
				pt.Part.CFrame = CFrame.lookAt(pos, pos + pt.Dir)
				pt.Part.Size = Vector3.new(
					0.24 * scale * (1 - alpha * 0.72),
					0.10 * scale * (1 - alpha * 0.72),
					1.35 * scale * pt.StartLen * (1 - alpha * 0.55)
				)
				pt.Part.Transparency = fade
			end
		end
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Estrella anime de 10 puntas en 2 capas (frente blanco Neon + respaldo tinta oscuro)
local function spawnStarburst(
	scope: EffectScope,
	parent: Instance,
	origin: Vector3,
	facingCF: CFrame,
	startSize: number,
	endSize: number,
	duration: number
)
	local front = shapes.Clone("Starburst10")
	local back = shapes.Clone("Starburst10")
	styleLayer(front, WHITE, true, 0.0, parent, scope)
	styleLayer(back, INK, false, 0.15, parent, scope)

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if front.Parent then front:Destroy() end
			if back.Parent then back:Destroy() end
			return
		end
		local ease = 1 - (1 - alpha) * (1 - alpha) * (1 - alpha)
		local s = startSize + (endSize - startSize) * ease
		front.Size = Vector3.new(s, s, 0.12)
		back.Size = Vector3.new(s * 1.15, s * 1.15, 0.10)
		local spin = CFrame.Angles(0, 0, alpha * 0.35)
		local base = CFrame.new(origin) * (facingCF - facingCF.Position) * spin
		front.CFrame = base
		back.CFrame = base * CFrame.new(0, 0, 0.18)
		local fade = math.clamp((alpha - 0.30) / 0.70, 0, 1)
		front.Transparency = fade
		back.Transparency = 0.15 + fade * 0.85
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Onda radial dentada manga en 2 capas (frente blanco Neon + respaldo gris-tinta)
local function spawnJaggedBurst(
	scope: EffectScope,
	parent: Instance,
	caster: Model?,
	fallbackPose: CFrame,
	yOffset: number,
	startSize: number,
	endSize: number,
	duration: number,
	flatOnGround: boolean
)
	local front = shapes.Clone("JaggedBurst")
	local back = shapes.Clone("JaggedBurst")
	if flatOnGround then
		styleLayer(front, DUST, false, 0.38, parent, scope)
		styleLayer(back, INK, false, 0.52, parent, scope)
	else
		styleLayer(front, WHITE, true, 0.08, parent, scope)
		styleLayer(back, INK_GREY, false, 0.25, parent, scope)
	end

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if front.Parent then front:Destroy() end
			if back.Parent then back:Destroy() end
			return
		end
		local ease = 1 - (1 - alpha) * (1 - alpha)
		local s = startSize + (endSize - startSize) * ease
		local rootCF = liveRootCF(caster, fallbackPose)
		front.Size = Vector3.new(s, s, 0.14)
		back.Size = Vector3.new(s * 1.18, s * 1.18, 0.12)
		if flatOnGround then
			local base = CFrame.new(rootCF.Position.X, rootCF.Position.Y + yOffset, rootCF.Position.Z)
				* CFrame.Angles(math.pi * 0.5, 0, alpha * 3.8)
			front.CFrame = base
			back.CFrame = base * CFrame.new(0, 0, 0.08)
			front.Transparency = 0.38 + alpha * 0.62
			back.Transparency = 0.52 + alpha * 0.48
		else
			local cam = workspace.CurrentCamera
			local facing = if cam then CFrame.lookAt(rootCF.Position, cam.CFrame.Position) else rootCF
			local base = CFrame.new(rootCF.Position + Vector3.new(0, yOffset, 0))
				* (facing - facing.Position) * CFrame.Angles(0, 0, alpha * 0.25)
			front.CFrame = base
			back.CFrame = base * CFrame.new(0, 0, 0.35)
			local fade = math.clamp((alpha - 0.22) / 0.78, 0, 1)
			front.Transparency = 0.08 + fade * 0.92
			back.Transparency = 0.25 + fade * 0.75
		end
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Media luna de corte blanco multi-estriada con respaldo tinta oscuro siguiendo el torso en vivo
local function spawnCrescentSweep(
	scope: EffectScope,
	parent: Instance,
	caster: Model?,
	fallbackPose: CFrame,
	yOffset: number,
	tiltRad: number,
	startYaw: number,
	endYaw: number,
	duration: number,
	scale: number
)
	local core = shapes.Clone("CrescentSlash")
	local rim = shapes.Clone("CrescentSlash")
	local coreBaseSize = core.Size
	local centerOff = (core:GetAttribute("ShapeCenterOffset") :: Vector3?) or Vector3.zero
	core.Size = coreBaseSize * scale
	rim.Size = coreBaseSize * (scale * 1.06)
	styleLayer(core, WHITE, true, 0.0, parent, scope)
	styleLayer(rim, INK, false, 0.22, parent, scope)

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if core.Parent then core:Destroy() end
			if rim.Parent then rim:Destroy() end
			return
		end
		local ease = 1 - (1 - alpha) * (1 - alpha)
		local rootCF = liveRootCF(caster, fallbackPose)
		local yaw = startYaw + (endYaw - startYaw) * ease
		local pivot = CFrame.new(rootCF.Position + Vector3.new(0, yOffset, 0))
			* (rootCF - rootCF.Position)
			* CFrame.Angles(0, yaw, tiltRad)
		core.CFrame = pivot * CFrame.new(centerOff * scale)
		rim.CFrame = pivot * CFrame.new(centerOff * (scale * 1.06)) * CFrame.new(0, -0.14, 0)
		local fade = math.clamp((alpha - 0.36) / 0.64, 0, 1)
		core.Transparency = fade
		rim.Transparency = 0.22 + fade * 0.78
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Doble anillo ciclón 360° blanco puro + respaldo tinta oscuro (fiel a 00:03.333–00:03.833)
local function spawnCycloneRings(
	scope: EffectScope,
	parent: Instance,
	caster: Model?,
	fallbackPose: CFrame,
	duration: number
)
	local specs = {
		{ Y = 0.35, TiltX = math.rad(14), TiltZ = math.rad(-10), Spin = 13.0, Color = WHITE, Neon = true, Scale = 1.00, Alpha0 = 0.0 },
		{ Y = -0.20, TiltX = math.rad(-12), TiltZ = math.rad(12), Spin = -11.5, Color = WHITE, Neon = true, Scale = 0.94, Alpha0 = 0.06 },
		{ Y = -0.12, TiltX = math.rad(11), TiltZ = math.rad(-8), Spin = 12.2, Color = INK, Neon = false, Scale = 1.07, Alpha0 = 0.30 },
	}
	local layers: { { Part: MeshPart, Spec: any } } = {}
	for _, s in specs do
		local p = shapes.Clone("CycloneRing")
		p.Size = p.Size * s.Scale
		styleLayer(p, s.Color, s.Neon, s.Alpha0, parent, scope)
		table.insert(layers, { Part = p, Spec = s })
	end

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		local alpha = math.clamp(elapsed / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			for _, l in layers do
				if l.Part.Parent then l.Part:Destroy() end
			end
			return
		end
		local rootCF = liveRootCF(caster, fallbackPose)
		local fade = math.clamp((alpha - 0.34) / 0.66, 0, 1)
		for _, l in layers do
			local s = l.Spec
			l.Part.CFrame = CFrame.new(rootCF.Position + Vector3.new(0, s.Y, 0))
				* CFrame.Angles(s.TiltX, elapsed * s.Spin, s.TiltZ)
			l.Part.Transparency = s.Alpha0 + (1 - s.Alpha0) * fade
		end
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Anillo plano nítido en el suelo para el telégrafo de 7 studs y el aviso de pausa vulnerable
local function spawnFlatGroundRing(
	scope: EffectScope,
	parent: Instance,
	caster: Model?,
	fallbackPose: CFrame,
	groundOffset: number,
	color: Color3,
	startScale: number,
	endScale: number,
	duration: number,
	alpha0: number
)
	local ring = shapes.Clone("FlatRing")
	local baseSize = ring.Size
	styleLayer(ring, color, true, alpha0, parent, scope)

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if ring.Parent then ring:Destroy() end
			return
		end
		local s = startScale + (endScale - startScale) * alpha
		ring.Size = Vector3.new(baseSize.X * s, baseSize.Y, baseSize.Z * s)
		local floor = liveFloorPos(caster, fallbackPose, groundOffset)
		ring.CFrame = CFrame.new(floor + UP * 0.12)
		ring.Transparency = alpha0 + (1 - alpha0) * alpha
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Helpers visuales exclusivos de "Danza de la Camelia" (paleta blanco-lila/violeta fiel al video).
local function spawnCamelliaAuraAndRibbons(
	scope: EffectScope,
	caster: Model,
	disableAt: number,
	ribbonStopAt: number
)
	local root = caster.PrimaryPart
	if not root or not root.Parent then
		return
	end

	-- Aura ascendente de energía blanco-lila (partículas suaves, nunca esferas 3D).
	local bodyAura = Instance.new("ParticleEmitter")
	bodyAura.Name = "CamelliaBodyAura"
	bodyAura.Texture = SMOKE_TEX
	bodyAura.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.45, LAVENDER),
		ColorSequenceKeypoint.new(1, VIOLET_RIM),
	})
	bodyAura.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.8),
		NumberSequenceKeypoint.new(0.55, 3.4),
		NumberSequenceKeypoint.new(1, 0.8),
	})
	bodyAura.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.85),
		NumberSequenceKeypoint.new(0.35, 0.48),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	bodyAura.Lifetime = NumberRange.new(0.55, 0.85)
	bodyAura.Rate = 18
	bodyAura.Speed = NumberRange.new(1.5, 3.2)
	bodyAura.SpreadAngle = Vector2.new(35, 35)
	bodyAura.Rotation = NumberRange.new(-180, 180)
	bodyAura.RotSpeed = NumberRange.new(-45, 45)
	bodyAura.Acceleration = Vector3.new(0, 11, 0)
	bodyAura.LightEmission = 0.72
	bodyAura.LightInfluence = 0.15
	bodyAura.LockedToPart = false
	bodyAura.Parent = root
	scope:Add(bodyAura)

	-- Chispas/estrellitas diminutas ascendentes alrededor de la silueta.
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "CamelliaSparkles"
	sparkles.Texture = SPARK_TEX
	sparkles.Color = ColorSequence.new(WHITE, LAVENDER)
	sparkles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.28),
		NumberSequenceKeypoint.new(0.5, 0.42),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	sparkles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.2),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	sparkles.Lifetime = NumberRange.new(0.45, 0.75)
	sparkles.Rate = 14
	sparkles.Speed = NumberRange.new(1.8, 4.0)
	sparkles.SpreadAngle = Vector2.new(55, 55)
	sparkles.Rotation = NumberRange.new(-180, 180)
	sparkles.RotSpeed = NumberRange.new(-140, 140)
	sparkles.Acceleration = Vector3.new(0, 7, 0)
	sparkles.LightEmission = 1.0
	sparkles.Brightness = 2.4
	sparkles.LockedToPart = false
	sparkles.Parent = root
	scope:Add(sparkles)

	-- Dos cintas helicoidales blanco-lila orbitando el torso durante la extracción/desenvaine.
	type RibbonEntry = { A0: Attachment, A1: Attachment, Trail: Trail, Phase: number, Speed: number }
	local ribbons: { RibbonEntry } = {}
	for i = 1, 2 do
		local a0 = Instance.new("Attachment")
		a0.Name = "CamelliaRibbonA" .. tostring(i)
		a0.Parent = root
		local a1 = Instance.new("Attachment")
		a1.Name = "CamelliaRibbonB" .. tostring(i)
		a1.Parent = root
		scope:Add(a0)
		scope:Add(a1)

		local tr = Instance.new("Trail")
		tr.Name = "CamelliaRibbonTrail" .. tostring(i)
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.FaceCamera = true
		tr.Lifetime = 0.24
		tr.MinLength = 0.05
		tr.Color = ColorSequence.new(WHITE, LAVENDER)
		tr.LightEmission = 0.9
		tr.Brightness = 2.6
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.14),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		tr.Parent = root
		scope:Add(tr)
		table.insert(ribbons, {
			A0 = a0,
			A1 = a1,
			Trail = tr,
			Phase = (i - 1) * math.pi,
			Speed = if i == 1 then 6.8 else 6.1,
		})
	end

	local start = os.clock()
	local ribbonsActive = true
	local orbitConn: RBXScriptConnection? = nil
	orbitConn = RunService.RenderStepped:Connect(function()
		if scope.Destroyed or not ribbonsActive or not root.Parent then
			if orbitConn then
				orbitConn:Disconnect()
			end
			return
		end
		local t = os.clock() - start
		for _, r in ribbons do
			local ang = t * r.Speed + r.Phase
			local radius = 2.65
			local y = math.sin(t * 3.4 + r.Phase) * 1.45 + 0.15
			local center = Vector3.new(math.cos(ang) * radius, y, math.sin(ang) * radius)
			r.A0.Position = center + Vector3.new(0, -0.34, 0)
			r.A1.Position = center + Vector3.new(0, 0.34, 0)
		end
	end)
	if orbitConn then
		scope:Add(orbitConn)
	end

	scope:Delay(ribbonStopAt, function()
		ribbonsActive = false
		if orbitConn then
			orbitConn:Disconnect()
		end
		for _, r in ribbons do
			if r.Trail.Parent then
				r.Trail.Enabled = false
			end
		end
	end)

	scope:Delay(disableAt, function()
		if bodyAura.Parent then
			bodyAura.Enabled = false
		end
		if sparkles.Parent then
			sparkles.Enabled = false
		end
	end)
end

local function spawnCamelliaBoneSwordAndTrail(
	scope: EffectScope,
	caster: Model,
	pullDelay: number,
	trailStartDelay: number,
	trailEndDelay: number,
	retractDelay: number
)
	local rightHand = caster:FindFirstChild("RightHand")
	if not rightHand or not rightHand:IsA("BasePart") then
		return
	end
	local outDir = Vector3.new(-1, 0, 0)
	local wrist = rightHand:FindFirstChild("RightWristRigAttachment")
	local wristPos = if wrist and wrist:IsA("Attachment") then wrist.Position else (-outDir * 1.55)
	local fistBase = wristPos + outDir * 0.45

	local swordLen = config.CamelliaSwordLength
	local sword = Instance.new("WedgePart")
	sword.Name = "CamelliaBoneSword"
	sword.Material = Enum.Material.SmoothPlastic
	sword.Color = IVORY
	sword.Size = Vector3.new(0.28, swordLen, 0.16)
	sword.CanCollide = false
	sword.CanQuery = false
	sword.CanTouch = false
	sword.Massless = true
	sword.CastShadow = false
	sword:SetAttribute("KimimaroTempBone", true)
	sword.Parent = caster
	scope:Add(sword)

	local right = outDir:Cross(Vector3.zAxis).Unit
	local look = right:Cross(outDir).Unit
	local rotCF = CFrame.fromMatrix(Vector3.zero, right, outDir, look)

	local weld = Instance.new("Weld")
	weld.Name = "CamelliaBoneSwordWeld"
	weld.Part0 = rightHand
	weld.Part1 = sword
	weld.C0 = CFrame.new(fistBase) * rotCF
	weld.Parent = sword
	scope:Add(weld)

	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Wedge
	mesh.Scale = Vector3.new(1, 0.05, 1)
	mesh.Parent = sword

	-- Estela blanco-lila a lo largo de la hoja de hueso.
	local a0 = Instance.new("Attachment")
	a0.Position = fistBase + outDir * 0.75
	a0.Parent = rightHand
	local a1 = Instance.new("Attachment")
	a1.Position = fistBase + outDir * (swordLen + 0.35)
	a1.Parent = rightHand
	scope:Add(a0)
	scope:Add(a1)

	local bladeTrail = Instance.new("Trail")
	bladeTrail.Name = "CamelliaSwordTrail"
	bladeTrail.Attachment0 = a0
	bladeTrail.Attachment1 = a1
	bladeTrail.FaceCamera = true
	bladeTrail.Lifetime = 0.20
	bladeTrail.MinLength = 0.06
	bladeTrail.Color = ColorSequence.new(WHITE, LAVENDER)
	bladeTrail.LightEmission = 1.0
	bladeTrail.Brightness = 3.0
	bladeTrail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	bladeTrail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	bladeTrail.Enabled = false
	bladeTrail.Parent = rightHand
	scope:Add(bladeTrail)

	local extValue = Instance.new("NumberValue")
	extValue.Name = "CamelliaBoneExtension"
	extValue.Value = 0.05
	extValue.Parent = caster
	scope:Add(extValue)

	local conn = RunService.RenderStepped:Connect(function()
		if scope.Destroyed or not sword.Parent or not weld.Parent then
			return
		end
		local e = math.clamp(extValue.Value, 0.02, 1.15)
		local shift = fistBase + outDir * (swordLen * 0.46 * e)
		weld.C0 = CFrame.new(shift) * rotCF
		mesh.Scale = Vector3.new(1, e, 1)
	end)
	scope:Add(conn)

	scope:Delay(pullDelay, function()
		if not scope.Destroyed and extValue.Parent then
			spr.target(extValue, 0.65, 14, { Value = 1.0 })
		end
	end)
	scope:Delay(trailStartDelay, function()
		if not scope.Destroyed and bladeTrail.Parent then
			bladeTrail.Enabled = true
		end
	end)
	scope:Delay(trailEndDelay, function()
		if bladeTrail.Parent then
			bladeTrail.Enabled = false
		end
	end)
	scope:Delay(retractDelay, function()
		if not scope.Destroyed and extValue.Parent then
			spr.target(extValue, 0.85, 10, { Value = 0.04 })
		end
	end)
end

-- Destello estrellado de 3 capas (blanco puro + halo lila + respaldo violeta oscuro).
local function spawnCamelliaStarburst(
	scope: EffectScope,
	parent: Instance,
	origin: Vector3,
	facingCF: CFrame,
	startSize: number,
	endSize: number,
	duration: number
)
	local front = shapes.Clone("Starburst10")
	local halo = shapes.Clone("Starburst10")
	local back = shapes.Clone("Starburst10")
	styleLayer(front, WHITE, true, 0.0, parent, scope)
	styleLayer(halo, LAVENDER, true, 0.12, parent, scope)
	styleLayer(back, VIOLET_INK, false, 0.20, parent, scope)

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if front.Parent then front:Destroy() end
			if halo.Parent then halo:Destroy() end
			if back.Parent then back:Destroy() end
			return
		end
		local ease = 1 - (1 - alpha) * (1 - alpha) * (1 - alpha)
		local s = startSize + (endSize - startSize) * ease
		front.Size = Vector3.new(s, s, 0.12)
		halo.Size = Vector3.new(s * 1.18, s * 1.18, 0.11)
		back.Size = Vector3.new(s * 1.30, s * 1.30, 0.10)
		local spin = CFrame.Angles(0, 0, alpha * 0.30)
		local base = CFrame.new(origin) * (facingCF - facingCF.Position) * spin
		front.CFrame = base
		halo.CFrame = base * CFrame.Angles(0, 0, 0.16) * CFrame.new(0, 0, 0.10)
		back.CFrame = base * CFrame.new(0, 0, 0.22)
		local fade = math.clamp((alpha - 0.28) / 0.72, 0, 1)
		front.Transparency = fade
		halo.Transparency = 0.12 + fade * 0.88
		back.Transparency = 0.20 + fade * 0.80
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Gran media luna de 245° en 3 capas (blanco + halo lila + respaldo violeta oscuro).
local function spawnCamelliaCrescentSweep(
	scope: EffectScope,
	parent: Instance,
	caster: Model?,
	fallbackPose: CFrame,
	yOffset: number,
	tiltXRad: number,
	tiltZRad: number,
	startYaw: number,
	endYaw: number,
	duration: number,
	scale: number
)
	local core = shapes.Clone("CamelliaCrescent")
	local halo = shapes.Clone("CamelliaCrescent")
	local rim = shapes.Clone("CamelliaCrescent")
	local baseSize = core.Size
	local centerOff = (core:GetAttribute("ShapeCenterOffset") :: Vector3?) or Vector3.zero
	core.Size = baseSize * scale
	halo.Size = baseSize * (scale * 1.06)
	rim.Size = baseSize * (scale * 1.12)
	styleLayer(core, WHITE, true, 0.0, parent, scope)
	styleLayer(halo, LAVENDER, true, 0.14, parent, scope)
	styleLayer(rim, VIOLET_INK, false, 0.30, parent, scope)

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if core.Parent then core:Destroy() end
			if halo.Parent then halo:Destroy() end
			if rim.Parent then rim:Destroy() end
			return
		end
		local ease = 1 - (1 - alpha) * (1 - alpha)
		local rootCF = liveRootCF(caster, fallbackPose)
		local yaw = startYaw + (endYaw - startYaw) * ease
		local pivot = CFrame.new(rootCF.Position + Vector3.new(0, yOffset, 0))
			* (rootCF - rootCF.Position)
			* CFrame.Angles(tiltXRad, yaw, tiltZRad)
		core.CFrame = pivot * CFrame.new(centerOff * scale)
		halo.CFrame = pivot * CFrame.new(centerOff * (scale * 1.06)) * CFrame.new(0, -0.06, 0)
		rim.CFrame = pivot * CFrame.new(centerOff * (scale * 1.12)) * CFrame.new(0, -0.16, 0)
		local fade = math.clamp((alpha - 0.34) / 0.66, 0, 1)
		core.Transparency = fade
		halo.Transparency = 0.14 + fade * 0.86
		rim.Transparency = 0.30 + fade * 0.70
	end)
	if conn then
		scope:Add(conn)
	end
end


-- Ráfaga de chispas lila-blancas + humo residual violeta suave respetando el presupuesto del scope.
local function emitCamelliaSparkBurst(
	scope: EffectScope,
	at: Attachment,
	count: number,
	speed: number,
	scale: number
)
	primitives.EmitBurst(scope, at, {
		Name = "CamelliaImpactSparks",
		Texture = SPARK_TEX,
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.45, LAVENDER),
			ColorSequenceKeypoint.new(1, VIOLET_RIM),
		}),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.42 * scale),
			NumberSequenceKeypoint.new(0.55, 0.24 * scale),
			NumberSequenceKeypoint.new(1, 0.0),
		}),
		Life = 0.36,
		Count = count,
		Speed = speed,
		Brightness = 3.0,
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.0),
			NumberSequenceKeypoint.new(0.65, 0.25),
			NumberSequenceKeypoint.new(1, 1.0),
		}),
	})
	primitives.EmitBurst(scope, at, {
		Name = "CamelliaImpactMist",
		Texture = SMOKE_TEX,
		Color = ColorSequence.new(LAVENDER, VIOLET_INK),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.1 * scale),
			NumberSequenceKeypoint.new(1, 3.6 * scale),
		}),
		Life = 0.52,
		Count = math.max(4, math.floor(count * 0.28)),
		Speed = speed * 0.32,
		Brightness = 0.85,
		Acceleration = Vector3.new(0, 4.5, 0),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.52),
			NumberSequenceKeypoint.new(0.5, 0.72),
			NumberSequenceKeypoint.new(1, 1.0),
		}),
	})
end

-- === Helpers exclusivos de "Diez Dedos Perforantes" (Teshi Sendan) ===
local function rotateDirXZ(forward: Vector3, angleDeg: number): Vector3
	local f = Vector3.new(forward.X, 0, forward.Z)
	f = if f.Magnitude > 1e-4 then f.Unit else Vector3.new(0, 0, -1)
	local rad = math.rad(angleDeg)
	local c = math.cos(rad)
	local s = math.sin(rad)
	return Vector3.new(f.X * c - f.Z * s, 0, f.X * s + f.Z * c).Unit
end

local function getTenFingerMuzzlePos(caster: Model?, fallbackPose: CFrame, fwd: Vector3): Vector3
	if caster then
		local lh = caster:FindFirstChild("LeftHand")
		local rh = caster:FindFirstChild("RightHand")
		local sum = Vector3.zero
		local count = 0
		if lh and lh:IsA("BasePart") then
			local lw = lh:FindFirstChild("LeftWristRigAttachment")
			local base = if lw and lw:IsA("Attachment") then lw.Position else Vector3.new(-1.55, 0, 0)
			sum += lh.CFrame:PointToWorldSpace(base + Vector3.new(0.56, 0, 0))
			count += 1
		end
		if rh and rh:IsA("BasePart") then
			local rw = rh:FindFirstChild("RightWristRigAttachment")
			local base = if rw and rw:IsA("Attachment") then rw.Position else Vector3.new(1.55, 0, 0)
			sum += rh.CFrame:PointToWorldSpace(base + Vector3.new(-0.56, 0, 0))
			count += 1
		end
		if count > 0 then
			return sum / count
		end
	end
	local cf = liveRootCF(caster, fallbackPose)
	return cf.Position + fwd * 2.4 + Vector3.new(0, 0.45, 0)
end

-- Destello estrellado de 3 capas en blanco puro + flama azul + contorno azul profundo.
local function spawnBlueFlameStarburst(
	scope: EffectScope,
	parent: Instance,
	origin: Vector3,
	facingCF: CFrame,
	startSize: number,
	endSize: number,
	duration: number
)
	local front = shapes.Clone("Starburst10")
	local halo = shapes.Clone("Starburst10")
	local back = shapes.Clone("Starburst10")
	styleLayer(front, WHITE, true, 0.0, parent, scope)
	styleLayer(halo, FLAME_BLUE, true, 0.14, parent, scope)
	styleLayer(back, DEEP_BLUE, false, 0.22, parent, scope)

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if scope.Destroyed or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			if front.Parent then front:Destroy() end
			if halo.Parent then halo:Destroy() end
			if back.Parent then back:Destroy() end
			return
		end
		local ease = 1 - (1 - alpha) * (1 - alpha) * (1 - alpha)
		local s = startSize + (endSize - startSize) * ease
		front.Size = Vector3.new(s, s, 0.12)
		halo.Size = Vector3.new(s * 1.18, s * 1.18, 0.11)
		back.Size = Vector3.new(s * 1.30, s * 1.30, 0.10)
		local spin = CFrame.Angles(0, 0, alpha * 0.30)
		local base = CFrame.new(origin) * (facingCF - facingCF.Position) * spin
		front.CFrame = base
		halo.CFrame = base * CFrame.Angles(0, 0, 0.16) * CFrame.new(0, 0, 0.10)
		back.CFrame = base * CFrame.new(0, 0, 0.22)
		local fade = math.clamp((alpha - 0.28) / 0.72, 0, 1)
		front.Transparency = fade
		halo.Transparency = 0.14 + fade * 0.86
		back.Transparency = 0.22 + fade * 0.78
	end)
	if conn then
		scope:Add(conn)
	end
end

-- Aura blanca combinada con flama azul natural + orbes incandescentes en ambas puntas de mano.
local function spawnTenFingerAuraAndTips(
	scope: EffectScope,
	caster: Model,
	chargeDelay: number,
	pulseDelays: { number },
	disableAt: number
)
	local root = caster.PrimaryPart
	local emitters: { ParticleEmitter } = {}
	if root and root.Parent then
		-- Capa 1: Aura blanca suave ascendente alrededor de la silueta.
		local whiteAura = Instance.new("ParticleEmitter")
		whiteAura.Name = "TenFingerWhiteAura"
		whiteAura.Texture = SMOKE_TEX
		whiteAura.Color = ColorSequence.new(WHITE, ICE_BLUE)
		whiteAura.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.0),
			NumberSequenceKeypoint.new(0.5, 3.8),
			NumberSequenceKeypoint.new(1, 0.8),
		})
		whiteAura.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.86),
			NumberSequenceKeypoint.new(0.38, 0.48),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		whiteAura.Lifetime = NumberRange.new(0.55, 0.88)
		whiteAura.Rate = 18
		whiteAura.Speed = NumberRange.new(1.5, 3.2)
		whiteAura.SpreadAngle = Vector2.new(36, 36)
		whiteAura.Rotation = NumberRange.new(-180, 180)
		whiteAura.RotSpeed = NumberRange.new(-50, 50)
		whiteAura.Acceleration = Vector3.new(0, 10, 0)
		whiteAura.LightEmission = 0.80
		whiteAura.LightInfluence = 0.12
		whiteAura.LockedToPart = false
		whiteAura.Enabled = false
		whiteAura.Parent = root
		scope:Add(whiteAura)
		table.insert(emitters, whiteAura)

		-- Capa 2: Lenguas de flama azul natural (núcleo blanco caliente -> celeste -> azul vivo -> azul profundo).
		local blueFlame = Instance.new("ParticleEmitter")
		blueFlame.Name = "TenFingerBlueFlame"
		blueFlame.Texture = SMOKE_TEX
		blueFlame.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.28, ICE_BLUE),
			ColorSequenceKeypoint.new(0.64, FLAME_BLUE),
			ColorSequenceKeypoint.new(1, DEEP_BLUE),
		})
		blueFlame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.4),
			NumberSequenceKeypoint.new(0.42, 2.4),
			NumberSequenceKeypoint.new(1, 0.25),
		})
		blueFlame.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.72),
			NumberSequenceKeypoint.new(0.32, 0.30),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		blueFlame.Lifetime = NumberRange.new(0.35, 0.60)
		blueFlame.Rate = 22
		blueFlame.Speed = NumberRange.new(2.0, 4.2)
		blueFlame.SpreadAngle = Vector2.new(28, 28)
		blueFlame.Rotation = NumberRange.new(-180, 180)
		blueFlame.RotSpeed = NumberRange.new(-75, 75)
		blueFlame.Acceleration = Vector3.new(0, 18, 0)
		blueFlame.LightEmission = 0.94
		blueFlame.Brightness = 2.4
		blueFlame.LightInfluence = 0.05
		blueFlame.LockedToPart = false
		blueFlame.Enabled = false
		blueFlame.Parent = root
		scope:Add(blueFlame)
		table.insert(emitters, blueFlame)

		-- Capa 3: Brasas/chispas blanco-azules ascendentes.
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "TenFingerSparkles"
		sparkles.Texture = SPARK_TEX
		sparkles.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.5, ICE_BLUE),
			ColorSequenceKeypoint.new(1, FLAME_BLUE),
		})
		sparkles.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.5, 0.44),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		sparkles.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.7, 0.22),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		sparkles.Lifetime = NumberRange.new(0.45, 0.72)
		sparkles.Rate = 14
		sparkles.Speed = NumberRange.new(1.8, 4.0)
		sparkles.SpreadAngle = Vector2.new(52, 52)
		sparkles.Rotation = NumberRange.new(-180, 180)
		sparkles.RotSpeed = NumberRange.new(-140, 140)
		sparkles.Acceleration = Vector3.new(0, 10, 0)
		sparkles.LightEmission = 1.0
		sparkles.Brightness = 2.6
		sparkles.LockedToPart = false
		sparkles.Enabled = false
		sparkles.Parent = root
		scope:Add(sparkles)
		table.insert(emitters, sparkles)
	end

	type OrbPair = { Core: Part, Halo: Part }
	local orbs: { OrbPair } = {}
	local handSpecs: { { Name: string, Wrist: string, OutDir: Vector3 } } = {
		{ Name = "LeftHand", Wrist = "LeftWristRigAttachment", OutDir = Vector3.new(1, 0, 0) },
		{ Name = "RightHand", Wrist = "RightWristRigAttachment", OutDir = Vector3.new(-1, 0, 0) },
	}
	for _, info in handSpecs do
		local hand = caster:FindFirstChild(info.Name)
		if not hand or not hand:IsA("BasePart") then
			continue
		end
		local wrist = hand:FindFirstChild(info.Wrist)
		local wristPos = if wrist and wrist:IsA("Attachment") then wrist.Position else (-info.OutDir * 1.55)
		local fistTip = wristPos + info.OutDir * 0.56

		local function makeOrb(name: string, color: Color3, alpha: number): Part
			local p = Instance.new("Part")
			p.Name = name
			p.Shape = Enum.PartType.Ball
			p.Material = Enum.Material.Neon
			p.Color = color
			p.Transparency = alpha
			p.Size = Vector3.one * 0.05
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			p.CastShadow = false
			p.Parent = hand
			scope:Add(p)

			local w = Instance.new("Weld")
			w.Part0 = hand
			w.Part1 = p
			w.C0 = CFrame.new(fistTip)
			w.Parent = p
			scope:Add(w)
			return p
		end

		local core = makeOrb("TenFingerTipCore", WHITE, 0.05)
		local halo = makeOrb("TenFingerTipHalo", FLAME_BLUE, 0.52)
		table.insert(orbs, { Core = core, Halo = halo })

		-- Pequeña flama azul-blanca brotando en la punta de cada mano.
		local tipAtt = Instance.new("Attachment")
		tipAtt.Name = "TenFingerTipFlameAtt"
		tipAtt.Position = fistTip
		tipAtt.Parent = hand
		scope:Add(tipAtt)

		local tipFlame = Instance.new("ParticleEmitter")
		tipFlame.Name = "TenFingerTipFlame"
		tipFlame.Texture = SMOKE_TEX
		tipFlame.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.42, ICE_BLUE),
			ColorSequenceKeypoint.new(1, FLAME_BLUE),
		})
		tipFlame.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.5, 0.75),
			NumberSequenceKeypoint.new(1, 0.10),
		})
		tipFlame.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		tipFlame.Lifetime = NumberRange.new(0.18, 0.30)
		tipFlame.Rate = 10
		tipFlame.Speed = NumberRange.new(1.0, 2.4)
		tipFlame.SpreadAngle = Vector2.new(30, 30)
		tipFlame.Acceleration = Vector3.new(0, 9, 0)
		tipFlame.LightEmission = 0.96
		tipFlame.Brightness = 2.4
		tipFlame.LockedToPart = false
		tipFlame.Enabled = false
		tipFlame.Parent = tipAtt
		scope:Add(tipFlame)
		table.insert(emitters, tipFlame)
	end

	scope:Delay(chargeDelay, function()
		if scope.Destroyed then return end
		for _, em in emitters do
			if em.Parent then
				em.Enabled = true
			end
		end
		for _, orb in orbs do
			if orb.Core.Parent then
				spr.target(orb.Core, 0.65, 16, { Size = Vector3.one * 0.72 })
			end
			if orb.Halo.Parent then
				spr.target(orb.Halo, 0.65, 14, { Size = Vector3.one * 1.42 })
			end
		end
	end)

	for _, t in pulseDelays do
		scope:Delay(t, function()
			if scope.Destroyed then return end
			for _, orb in orbs do
				if orb.Core.Parent then
					orb.Core.Size = Vector3.one * 1.15
					spr.target(orb.Core, 0.70, 16, { Size = Vector3.one * 0.76 })
				end
				if orb.Halo.Parent then
					orb.Halo.Size = Vector3.one * 2.15
					spr.target(orb.Halo, 0.70, 14, { Size = Vector3.one * 1.45 })
				end
			end
		end)
	end

	scope:Delay(disableAt, function()
		for _, em in emitters do
			if em.Parent then
				em.Enabled = false
			end
		end
		for _, orb in orbs do
			if orb.Core.Parent then
				spr.target(orb.Core, 0.85, 10, { Size = Vector3.one * 0.04, Transparency = 1.0 })
			end
			if orb.Halo.Parent then
				spr.target(orb.Halo, 0.85, 10, { Size = Vector3.one * 0.04, Transparency = 1.0 })
			end
		end
	end)
end

-- Telégrafo de abanico en suelo (3 carriles nítidos: extremo izq, centro, extremo der) para cámara isométrica.
local function spawnTenFingerGroundFan(
	scope: EffectScope,
	parent: Instance,
	caster: Model?,
	fallbackPose: CFrame,
	groundOffset: number,
	anglesDeg: { number },
	range: number,
	duration: number
)
	if #anglesDeg == 0 then
		return
	end
	local cf = liveRootCF(caster, fallbackPose)
	local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	fwd = if fwd.Magnitude > 1e-4 then fwd.Unit else Vector3.new(0, 0, -1)
	local floorOrigin = liveFloorPos(caster, fallbackPose, groundOffset)
	local fanColor = ColorSequence.new(ICE_BLUE, FLAME_BLUE)

	local teleAngles: { number } = { anglesDeg[1], 0, anglesDeg[#anglesDeg] }
	for _, ang in teleAngles do
		local dir = rotateDirXZ(fwd, ang)
		primitives.GroundTelegraph(
			scope,
			parent,
			floorOrigin,
			floorOrigin + dir * range,
			1.65,
			duration,
			fanColor
		)
	end
end

-- Disparo visual de una ráfaga de 5 balas de hueso con espiral blanca, estela recta y fogonazo manga.
local function spawnTenFingerVolleyFX(
	scope: EffectScope,
	parent: Instance,
	caster: Model?,
	fallbackPose: CFrame,
	anglesDeg: { number },
	bulletSpeed: number,
	range: number,
	scale: number,
	isFinisher: boolean,
	distances: {number}?,
	launchAt: number?
)
	local cf = liveRootCF(caster, fallbackPose)
	local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	fwd = if fwd.Magnitude > 1e-4 then fwd.Unit else Vector3.new(0, 0, -1)
	local muzzlePos = if distances then fallbackPose.Position else getTenFingerMuzzlePos(caster, fallbackPose, fwd)

	-- Fogonazo estrellado blanco + flama azul + agujas + luz en el origen del disparo.
	local flashAt = primitives.CreateAnchor(scope, parent, "TenFingerMuzzle", muzzlePos)
	local light = makePointLight(
		scope,
		flashAt,
		if isFinisher then 18 else 14,
		if isFinisher then 4.6 else 3.8,
		ICE_BLUE
	)
	spr.target(light, 0.94, 8, { Range = 0, Brightness = 0 })

	local cam = workspace.CurrentCamera
	local facing = if cam then CFrame.lookAt(muzzlePos, cam.CFrame.Position) else CFrame.lookAt(muzzlePos, muzzlePos + fwd)
	spawnBlueFlameStarburst(
		scope,
		parent,
		muzzlePos,
		facing,
		if isFinisher then 1.0 else 0.7,
		if isFinisher then 7.2 else 5.6,
		if isFinisher then 0.24 else 0.20
	)
	spawnBonePetalVolley(
		scope,
		parent,
		muzzlePos,
		if isFinisher then 12 else 8,
		2.0,
		if isFinisher then 6.2 else 4.8,
		0.22,
		0.72 * scale,
		0.25
	)

	type BulletFX = {
		Bullet: MeshPart,
		Outline: MeshPart,
		FlameInner: MeshPart,
		FlameOuter: MeshPart,
		Spiral: MeshPart,
		Trail: Trail,
		WhitePuff: ParticleEmitter,
		Puff: ParticleEmitter,
		Origin: Vector3,
		Dir: Vector3,
		Limit: number,
		SpinSign: number,
		BaseBulletSize: Vector3,
		BaseFlameInnerSize: Vector3,
		BaseFlameOuterSize: Vector3,
		BaseSpiralSize: Vector3,
		Finished: boolean,
	}
	local yStaggers = { 0.32, -0.18, 0.08, -0.24, 0.28 }
	local projectiles: { BulletFX } = {}

	for i, ang in anglesDeg do
		local limit = if distances then distances[i] else range
		if limit <= 0 then continue end
		local dir = rotateDirXZ(fwd, ang)
		local rightVec = dir:Cross(UP)
		rightVec = if rightVec.Magnitude > 1e-4 then rightVec.Unit else Vector3.xAxis
		local lateral = ((i - (#anglesDeg + 1) * 0.5) * 0.68)
		local yOff = yStaggers[((i - 1) % #yStaggers) + 1]
		local startPos = muzzlePos + rightVec * (if distances then 0 else lateral) + Vector3.new(0, yOff, 0)

		-- Capa 1: bala de hueso esculpida y texturizada (4.5 studs).
		local bullet = shapes.Clone("BoneBullet")
		local bSize = bullet.Size * scale
		bullet.Size = bSize
		bullet.Color = if bullet.TextureContent ~= Content.none then WHITE else IVORY
		bullet.Material = if bullet.TextureContent ~= Content.none then Enum.Material.SmoothPlastic else Enum.Material.Limestone
		bullet.Transparency = 0
		bullet.DoubleSided = false
		bullet.Parent = parent
		scope:Add(bullet)

		-- Capa 2: contorno tinta anime (inverted hull).
		local outline = shapes.Clone("BoneBulletOutline")
		outline.Size = outline.Size * scale
		outline.DoubleSided = false
		styleLayer(outline, INK, false, 0.0, parent, scope)

		-- Capa 3: manto interno de aura blanca pegado a toda la bala.
		local flameInner = shapes.Clone("BoneFlameShell")
		local fiSize = flameInner.Size * scale
		flameInner.Size = fiSize
		styleLayer(flameInner, WHITE, true, 0.36, parent, scope)

		-- Capa 4: manto externo de flama azul envolviendo el cuerpo y extendiéndose hacia la cola.
		local flameOuter = shapes.Clone("BoneFlameShell")
		local foSize = flameOuter.Size * (scale * Vector3.new(1.30, 1.30, 1.14))
		flameOuter.Size = foSize
		styleLayer(flameOuter, FLAME_BLUE, true, 0.54, parent, scope)

		-- Capa 5: espiral celeste + estela ancha + doble emisor (aura blanca + flama azul).
		local spiral = shapes.Clone("BoneSpiral")
		local sSize = spiral.Size * scale
		spiral.Size = sSize
		styleLayer(spiral, ICE_BLUE, true, 0.32, parent, scope)

		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0.36 * scale, 1.85 * scale)
		a0.Parent = bullet
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, -0.36 * scale, 1.85 * scale)
		a1.Parent = bullet
		scope:Add(a0)
		scope:Add(a1)

		local tr = Instance.new("Trail")
		tr.Name = "TenFingerSpeedTrail"
		tr.Attachment0 = a0
		tr.Attachment1 = a1
		tr.FaceCamera = true
		tr.Lifetime = 0.30
		tr.MinLength = 0.06
		tr.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.42, ICE_BLUE),
			ColorSequenceKeypoint.new(1, FLAME_BLUE),
		})
		tr.LightEmission = 1.0
		tr.Brightness = 2.8
		tr.WidthScale = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.68 * scale),
			NumberSequenceKeypoint.new(1, 0.0),
		})
		tr.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.12),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		tr.Parent = bullet
		scope:Add(tr)

		local whitePuff = Instance.new("ParticleEmitter")
		whitePuff.Name = "TenFingerBulletWhiteAura"
		whitePuff.Texture = SMOKE_TEX
		whitePuff.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(1, ICE_BLUE),
		})
		whitePuff.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75 * scale),
			NumberSequenceKeypoint.new(0.45, 1.55 * scale),
			NumberSequenceKeypoint.new(1, 0.25 * scale),
		})
		whitePuff.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.30),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		whitePuff.Lifetime = NumberRange.new(0.14, 0.22)
		whitePuff.Rate = 24
		whitePuff.Speed = NumberRange.new(0.5, 1.4)
		whitePuff.SpreadAngle = Vector2.new(28, 28)
		whitePuff.Rotation = NumberRange.new(-180, 180)
		whitePuff.Acceleration = Vector3.new(0, 2.5, 0)
		whitePuff.LightEmission = 1.0
		whitePuff.Brightness = 2.6
		whitePuff.LockedToPart = false
		whitePuff.Parent = bullet
		scope:Add(whitePuff)

		local puff = Instance.new("ParticleEmitter")
		puff.Name = "TenFingerBulletBlueFlame"
		puff.Texture = SMOKE_TEX
		puff.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.25, ICE_BLUE),
			ColorSequenceKeypoint.new(0.62, FLAME_BLUE),
			ColorSequenceKeypoint.new(1, DEEP_BLUE),
		})
		puff.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.05 * scale),
			NumberSequenceKeypoint.new(0.45, 2.05 * scale),
			NumberSequenceKeypoint.new(1, 0.30 * scale),
		})
		puff.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.40),
			NumberSequenceKeypoint.new(1, 1.0),
		})
		puff.Lifetime = NumberRange.new(0.20, 0.34)
		puff.Rate = 24
		puff.Speed = NumberRange.new(0.8, 2.2)
		puff.SpreadAngle = Vector2.new(36, 36)
		puff.Rotation = NumberRange.new(-180, 180)
		puff.Acceleration = Vector3.new(0, 6.5, 0)
		puff.LightEmission = 0.95
		puff.Brightness = 2.3
		puff.LockedToPart = false
		puff.Parent = bullet
		scope:Add(puff)

		-- Luz dinámica central de la ráfaga para bañar el suelo con resplandor azul-blanco.
		if i == 3 then
			makePointLight(scope, bullet, 14, 2.4, ICE_BLUE)
		end

		local lookCF = CFrame.lookAt(startPos, startPos + dir)
		bullet.CFrame = lookCF
		outline.CFrame = lookCF
		flameInner.CFrame = lookCF * CFrame.new(0, 0, 0.35 * scale)
		flameOuter.CFrame = lookCF * CFrame.new(0, 0, 0.55 * scale)
		spiral.CFrame = lookCF

		table.insert(projectiles, {
			Bullet = bullet,
			Outline = outline,
			FlameInner = flameInner,
			FlameOuter = flameOuter,
			Spiral = spiral,
			Trail = tr,
			WhitePuff = whitePuff,
			Puff = puff,
			Origin = startPos,
			Dir = dir,
			Limit = limit,
			SpinSign = if i % 2 == 0 then 1 else -1,
			BaseBulletSize = bSize,
			BaseFlameInnerSize = fiSize,
			BaseFlameOuterSize = foSize,
			BaseSpiralSize = sSize,
			Finished = false,
		})
	end

	local flightDuration = math.max(0.12, range / math.max(10, bulletSpeed))
	local start = os.clock() - (if launchAt then math.max(0, workspace:GetServerTimeNow() - launchAt) else 0)
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		if scope.Destroyed then
			if conn then conn:Disconnect() end
			for _, pr in projectiles do
				if pr.Bullet.Parent then pr.Bullet:Destroy() end
				if pr.Outline.Parent then pr.Outline:Destroy() end
				if pr.FlameInner.Parent then pr.FlameInner:Destroy() end
				if pr.FlameOuter.Parent then pr.FlameOuter:Destroy() end
				if pr.Spiral.Parent then pr.Spiral:Destroy() end
			end
			return
		end
		for idx, pr in projectiles do
			if pr.Finished then
				continue
			end
			local dist = math.min(pr.Limit, elapsed * bulletSpeed)
			local done = dist >= pr.Limit
			local pos = pr.Origin + pr.Dir * dist
			local baseCF = CFrame.lookAt(pos, pos + pr.Dir)
			local spinCF = baseCF * CFrame.Angles(0, 0, elapsed * 18 * pr.SpinSign)
			if pr.Bullet.Parent then
				pr.Bullet.CFrame = spinCF
			end
			if pr.Outline.Parent then
				pr.Outline.CFrame = spinCF
			end
			if pr.FlameInner.Parent then
				local flickerIn = 1 + 0.07 * math.sin(elapsed * 32 + idx)
				pr.FlameInner.Size = pr.BaseFlameInnerSize * flickerIn
				pr.FlameInner.CFrame = baseCF
					* CFrame.new(0, 0, 0.35 * scale)
					* CFrame.Angles(0, 0, elapsed * 26 * pr.SpinSign)
			end
			if pr.FlameOuter.Parent then
				local flickerOut = 1 + 0.09 * math.cos(elapsed * 26 + idx * 1.3)
				pr.FlameOuter.Size = pr.BaseFlameOuterSize * flickerOut
				pr.FlameOuter.CFrame = baseCF
					* CFrame.new(0, 0, 0.55 * scale)
					* CFrame.Angles(0, 0, -elapsed * 22 * pr.SpinSign)
			end
			if pr.Spiral.Parent then
				pr.Spiral.CFrame = baseCF * CFrame.Angles(0, 0, -elapsed * 34 * pr.SpinSign)
			end
			if done then
				pr.Finished = true
				if pr.Trail.Parent then pr.Trail.Enabled = false end
				if pr.WhitePuff.Parent then pr.WhitePuff.Enabled = false end
				if pr.Puff.Parent then pr.Puff.Enabled = false end
				if pr.Bullet.Parent then pr.Bullet.Transparency = 1 end
				if pr.Outline.Parent then pr.Outline.Transparency = 1 end
				if pr.FlameInner.Parent then pr.FlameInner.Transparency = 1 end
				if pr.FlameOuter.Parent then pr.FlameOuter.Transparency = 1 end
				if pr.Spiral.Parent then pr.Spiral.Transparency = 1 end
				-- El fin de la trayectoria no confirma un impacto en combate.
				if not distances then
					local endCam = workspace.CurrentCamera
					local endFacing = if endCam
						then CFrame.lookAt(pos, endCam.CFrame.Position)
						else baseCF
					spawnBlueFlameStarburst(scope, parent, pos, endFacing, 0.45, 3.2 * scale, 0.16)
					spawnBonePetalVolley(scope, parent, pos, 3, 0.9, 2.5, 0.22, 0.55 * scale, 0.35)
				end
				scope:Delay(0.32, function()
					if pr.Bullet.Parent then pr.Bullet:Destroy() end
					if pr.Outline.Parent then pr.Outline:Destroy() end
					if pr.FlameInner.Parent then pr.FlameInner:Destroy() end
					if pr.FlameOuter.Parent then pr.FlameOuter:Destroy() end
					if pr.Spiral.Parent then pr.Spiral:Destroy() end
				end)
			end
		end
		if elapsed >= flightDuration and conn then
			conn:Disconnect()
		end
	end)
	if conn then
		scope:Add(conn)
	end
end

-- === Helpers exclusivos de "Danza del Helecho" (Sawarabi no Mai) ===
-- Fuego blanco puro SOLO en la punta de la mano derecha (sin aura en el cuerpo).
local function spawnBrackenRightHandFire(
	scope: EffectScope,
	caster: Model,
	igniteDelay: number,
	extinguishDelay: number
)
	local rightHand = caster:FindFirstChild("RightHand")
	if not rightHand or not rightHand:IsA("BasePart") then
		return
	end
	local wrist = rightHand:FindFirstChild("RightWristRigAttachment")
	local wristPos = if wrist and wrist:IsA("Attachment") then wrist.Position else Vector3.new(1.55, 0, 0)
	local tipPos = wristPos + Vector3.new(-0.56, 0, 0)

	local tipAtt = Instance.new("Attachment")
	tipAtt.Name = "BrackenFireTip"
	tipAtt.Position = tipPos
	tipAtt.Parent = rightHand
	scope:Add(tipAtt)

	local core = Instance.new("Part")
	core.Name = "BrackenFireCore"
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.Neon
	core.Color = WHITE
	core.Transparency = 0.05
	core.Size = Vector3.one * 0.05
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.Massless = true
	core.CastShadow = false
	core.Parent = rightHand
	scope:Add(core)

	local weld = Instance.new("Weld")
	weld.Part0 = rightHand
	weld.Part1 = core
	weld.C0 = CFrame.new(tipPos)
	weld.Parent = core
	scope:Add(weld)

	local flame = Instance.new("ParticleEmitter")
	flame.Name = "BrackenWhiteFlame"
	flame.Texture = SMOKE_TEX
	flame.Color = ColorSequence.new(WHITE, IVORY)
	flame.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.9),
		NumberSequenceKeypoint.new(0.45, 2.1),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	flame.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.14),
		NumberSequenceKeypoint.new(0.65, 0.34),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	flame.Lifetime = NumberRange.new(0.35, 0.55)
	flame.Rate = 28
	flame.Speed = NumberRange.new(1.6, 3.2)
	flame.SpreadAngle = Vector2.new(26, 26)
	flame.Rotation = NumberRange.new(-180, 180)
	flame.RotSpeed = NumberRange.new(-65, 65)
	flame.Acceleration = Vector3.new(0, 14, 0)
	flame.LightEmission = 1.0
	flame.Brightness = 2.6
	flame.LockedToPart = false
	flame.Enabled = false
	flame.Parent = tipAtt
	scope:Add(flame)

	local embers = Instance.new("ParticleEmitter")
	embers.Name = "BrackenWhiteEmbers"
	embers.Texture = SPARK_TEX
	embers.Color = ColorSequence.new(WHITE)
	embers.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.24),
		NumberSequenceKeypoint.new(0.6, 0.30),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	embers.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.06),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	embers.Lifetime = NumberRange.new(0.45, 0.72)
	embers.Rate = 16
	embers.Speed = NumberRange.new(2.2, 4.5)
	embers.SpreadAngle = Vector2.new(38, 38)
	embers.Acceleration = Vector3.new(0, 10, 0)
	embers.LightEmission = 1.0
	embers.Brightness = 3.0
	embers.LockedToPart = false
	embers.Enabled = false
	embers.Parent = tipAtt
	scope:Add(embers)

	local light = makePointLight(scope, tipAtt, 0, 0, WHITE)

	scope:Delay(igniteDelay, function()
		if scope.Destroyed then return end
		if flame.Parent then flame.Enabled = true end
		if embers.Parent then embers.Enabled = true end
		if core.Parent then
			spr.target(core, 0.65, 16, { Size = Vector3.one * 0.95 })
		end
		if light.Parent then
			spr.target(light, 0.72, 12, { Range = 14, Brightness = 3.4 })
		end
	end)

	scope:Delay(extinguishDelay, function()
		if flame.Parent then flame.Enabled = false end
		if embers.Parent then embers.Enabled = false end
		if core.Parent then
			spr.target(core, 0.85, 10, { Size = Vector3.one * 0.04, Transparency = 1.0 })
		end
		if light.Parent then
			spr.target(light, 0.90, 9, { Range = 0, Brightness = 0 })
		end
	end)
end

-- Grietas radiales blancas + respaldo tinta oscuro que actúan como telégrafo en suelo.
-- Si `bounds` está presente, recorta `targetScale` para que las grietas no desborden los muros.
local function clampCracksScaleToBounds(
	floorPos: Vector3,
	baseSize: Vector3,
	requestedScale: number,
	bounds: config.ArenaBounds?
): number
	if not bounds then
		return requestedScale
	end
	local halfSpan = math.max(baseSize.X, baseSize.Z) * 0.5
	if halfSpan <= 0.1 then
		return requestedScale
	end
	local margin = math.huge
	if bounds.Shape == "Rect" then
		local dx = math.abs(floorPos.X - bounds.Center.X)
		local dz = math.abs(floorPos.Z - bounds.Center.Z)
		margin = math.min((bounds.HalfSizeX or 0) - dx, (bounds.HalfSizeZ or 0) - dz)
	elseif bounds.Shape == "Circle" then
		local d = floorPos - bounds.Center
		local dist = math.sqrt(d.X * d.X + d.Z * d.Z)
		margin = (bounds.Radius or 0) - dist
	end
	if margin == math.huge then
		return requestedScale
	end
	return math.min(requestedScale, math.max(0.20, (margin - 0.5) / halfSpan))
end

local function spawnBrackenGroundCracks(
	scope: EffectScope,
	parent: Instance,
	floorPos: Vector3,
	expandDur: number,
	fadeDelay: number,
	fadeDur: number,
	maxScale: number?,
	bounds: config.ArenaBounds?
)
	local core = shapes.Clone("GroundCracks")
	local shadow = shapes.Clone("GroundCracks")
	local baseSize = core.Size
	local centerOff = (core:GetAttribute("ShapeCenterOffset") :: Vector3?) or Vector3.zero
	local targetScale = clampCracksScaleToBounds(floorPos, baseSize, maxScale or 1.0, bounds)
	styleLayer(core, WHITE, true, 0.08, parent, scope)
	styleLayer(shadow, INK, false, 0.28, parent, scope)

	local start = os.clock()
	local conn: RBXScriptConnection? = nil
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		if scope.Destroyed or elapsed >= fadeDelay + fadeDur then
			if conn then conn:Disconnect() end
			if core.Parent then core:Destroy() end
			if shadow.Parent then shadow:Destroy() end
			return
		end
		local expAlpha = math.clamp(elapsed / math.max(0.08, expandDur), 0, 1)
		local ease = 1 - (1 - expAlpha) * (1 - expAlpha) * (1 - expAlpha)
		local s = (0.08 + 0.92 * ease) * targetScale
		core.Size = Vector3.new(baseSize.X * s, baseSize.Y, baseSize.Z * s)
		shadow.Size = Vector3.new(baseSize.X * (s * 1.03), baseSize.Y, baseSize.Z * (s * 1.03))
		core.CFrame = CFrame.new(floorPos + Vector3.new(centerOff.X * s, 0.14, centerOff.Z * s))
		shadow.CFrame = CFrame.new(floorPos + Vector3.new(centerOff.X * s * 1.03, 0.11, centerOff.Z * s * 1.03))

		if elapsed >= fadeDelay then
			local f = math.clamp((elapsed - fadeDelay) / math.max(0.1, fadeDur), 0, 1)
			core.Transparency = 0.08 + 0.92 * f
			shadow.Transparency = 0.28 + 0.72 * f
		end
	end)
	if conn then
		scope:Add(conn)
	end
end

-- Erupción dirigida imponente directamente bajo la hitbox de cada héroe (exige Dash en 0.52 s).
local function spawnBrackenTargetZoneFX(
	scope: EffectScope,
	parent: Instance,
	zoneFloorPos: Vector3,
	radius: number,
	telegraphDur: number,
	holdDur: number,
	preview: boolean,
	bounds: config.ArenaBounds?
)
	local sfx = config.Sounds.Bracken
	local ringScale = radius / 6.75

	-- === Telégrafo nítido de peligro (anillo exterior fijo + anillo interior contrayéndose + grietas) ===
	local outerRing = shapes.Clone("FlatRing")
	local innerRing = shapes.Clone("FlatRing")
	local baseRingSize = outerRing.Size
	outerRing.Size = Vector3.new(baseRingSize.X * ringScale, baseRingSize.Y, baseRingSize.Z * ringScale)
	outerRing.CFrame = CFrame.new(zoneFloorPos + UP * 0.16)
	styleLayer(outerRing, WHITE, true, 0.12, parent, scope)

	local warnColor = Color3.fromRGB(255, 215, 225)
	innerRing.Size = outerRing.Size
	innerRing.CFrame = CFrame.new(zoneFloorPos + UP * 0.18)
	styleLayer(innerRing, warnColor, true, 0.18, parent, scope)

	local crackScale = radius / 22.0
	spawnBrackenGroundCracks(scope, parent, zoneFloorPos, telegraphDur, telegraphDur + holdDur * 0.85, 0.48, crackScale, bounds)

	local warnAt = primitives.CreateAnchor(scope, parent, "BrackenTargetWarn", zoneFloorPos + UP * 0.35)
	playAttackSound(zoneFloorPos + UP * 0.35, sfx.CrackSpread, {
		Volume = 0.58, Pitch = 1.18, Variation = 0.05, MaxConcurrent = 5,
		MinDistance = 62, MaxDistance = 230, Group = bossSfxGroup,
		MaxDuration = 0.72, FadeOut = 0.22,
	})
	primitives.EmitBurst(scope, warnAt, {
		Name = "BrackenWarnSparks",
		Texture = SPARK_TEX,
		Color = ColorSequence.new(WHITE, warnColor),
		Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.32),
			NumberSequenceKeypoint.new(1, 0.0),
		}),
		Life = 0.42,
		Count = 10,
		Speed = 10,
		Brightness = 2.8,
		Acceleration = Vector3.new(0, 12, 0),
	})

	local teleStart = os.clock()
	local teleConn: RBXScriptConnection? = nil
	teleConn = RunService.RenderStepped:Connect(function()
		local a = math.clamp((os.clock() - teleStart) / math.max(0.08, telegraphDur), 0, 1)
		if scope.Destroyed or a >= 1 then
			if teleConn then teleConn:Disconnect() end
			if outerRing.Parent then outerRing:Destroy() end
			if innerRing.Parent then innerRing:Destroy() end
			return
		end
		local s = ringScale * (1 - a * 0.82)
		innerRing.Size = Vector3.new(baseRingSize.X * s, baseRingSize.Y, baseRingSize.Z * s)
		outerRing.Transparency = 0.12 + math.sin(a * math.pi * 6) * 0.08
	end)
	if teleConn then
		scope:Add(teleConn)
	end

	-- === Erupción imponente (7 púas gigantes 14-19 studs + 3 tallos de doble nudillo) ===
	scope:Delay(telegraphDur, function()
		if scope.Destroyed then return end
		local eruptPos = zoneFloorPos + UP * 0.5
		local eruptAt = primitives.CreateAnchor(scope, parent, "BrackenTargetErupt", eruptPos)
		signalMusicDuck(0.65, preview)
		if sfx.CustomZoneErupt ~= "" then
			playAttackSound(eruptPos, sfx.CustomZoneErupt, {
				Volume = 0.92, Pitch = 0.98, Variation = 0.05, MaxConcurrent = 5,
				MinDistance = 76, MaxDistance = 260, Group = bossSfxGroup,
			})
		else
			playAttackSound(eruptPos, sfx.WaveErupt, {
				Volume = 0.82, Pitch = 0.92, Variation = 0.05, MaxConcurrent = 6,
				MinDistance = 72, MaxDistance = 250, Group = bossSfxGroup,
			})
			playAttackSound(eruptPos, sfx.WaveRock, {
				Volume = 0.72, Pitch = 0.90, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 74, MaxDistance = 255, Group = bossSfxGroup,
			})
			playAttackSound(eruptPos, sfx.WaveRumble, {
				Volume = 0.62, Pitch = 0.96, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 68, MaxDistance = 245, Group = bossSfxGroup,
			})
		end
		if not preview then
			primitives.CameraImpulse(scope, zoneFloorPos, 0.95, 17, 0.022, 0.28)
		end

		local zoneCF = CFrame.new(zoneFloorPos + UP * 2.9)
		spawnJaggedBurst(scope, parent, nil, zoneCF, -2.74, 2.8, radius * 2.1, 0.36, true)
		spawnFlatGroundRing(scope, parent, nil, zoneCF, 2.9, WHITE, ringScale * 0.35, ringScale * 1.45, 0.38, 0.10)

		primitives.EmitBurst(scope, eruptAt, {
			Name = "BrackenTargetDust",
			Texture = SMOKE_TEX,
			Color = ColorSequence.new(Color3.fromRGB(220, 214, 206), Color3.fromRGB(96, 90, 96)),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.0),
				NumberSequenceKeypoint.new(1, 5.8),
			}),
			Life = 0.62,
			Count = 12,
			Speed = 14,
			Brightness = 0.70,
			Acceleration = Vector3.new(0, 7, 0),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.38),
				NumberSequenceKeypoint.new(1, 1.0),
			}),
		})
		spawnBonePetalVolley(scope, parent, zoneFloorPos + UP * 1.2, 8, 2.4, 7.5, 0.38, 1.05, 0.25)

		type ClusterBone = {
			Main: MeshPart,
			Outline: MeshPart,
			CenterOff: Vector3,
			BasePos: Vector3,
			BaseRot: CFrame,
			Height: number,
			Scale: number,
			OutDir: Vector3,
		}
		local bones: { ClusterBone } = {}

		local function addClusterBone(kind: "Spire" | "Stalk", offset: Vector3, heightStuds: number, yaw: number, tiltDeg: number, outDir: Vector3)
			local mainName: shapes.ShapeName = if kind == "Spire" then "BoneSpire" else "BoneStalk"
			local outName: shapes.ShapeName = if kind == "Spire" then "BoneSpireOutline" else "BoneStalkOutline"
			local main = shapes.Clone(mainName)
			local outline = shapes.Clone(outName)
			local centerOff = (main:GetAttribute("ShapeCenterOffset") :: Vector3?) or Vector3.zero
			local baseH = if kind == "Spire" then 12.0 else 5.64
			local sc = heightStuds / baseH
			main.Size = main.Size * (sc * (if kind == "Spire" then 1.15 else 1.08))
			outline.Size = outline.Size * (sc * (if kind == "Spire" then 1.15 else 1.08))
			main.Color = if main.TextureContent ~= Content.none then WHITE else IVORY
			main.Material = if main.TextureContent ~= Content.none then Enum.Material.SmoothPlastic else Enum.Material.Limestone
			main.Transparency = 0
			main.DoubleSided = false
			main.Parent = parent
			scope:Add(main)
			outline.DoubleSided = false
			styleLayer(outline, INK, false, 0.0, parent, scope)

			table.insert(bones, {
				Main = main,
				Outline = outline,
				CenterOff = centerOff,
				BasePos = zoneFloorPos + offset,
				BaseRot = CFrame.Angles(0, yaw, -math.rad(tiltDeg)),
				Height = heightStuds,
				Scale = sc * (if kind == "Spire" then 1.15 else 1.08),
				OutDir = outDir,
			})
		end

		-- 1 púa asesina central imponente (19 studs) + 6 púas exteriores (14-17 studs) + 3 tallos de nudillo.
		addClusterBone("Spire", Vector3.zero, 19.0, 0.4, 5, Vector3.xAxis)
		for i = 1, 6 do
			local ang = ((i - 1) / 6) * math.pi * 2 + 0.18
			local outDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			local dist = radius * (0.58 + (i % 2) * 0.22)
			local h = 14.0 + (i % 3) * 1.6
			addClusterBone("Spire", outDir * dist, h, -ang, 12 + (i % 2) * 6, outDir)
		end
		for i = 1, 3 do
			local ang = ((i - 0.5) / 3) * math.pi * 2 + 0.42
			local outDir = Vector3.new(math.cos(ang), 0, math.sin(ang))
			local dist = radius * 0.44
			addClusterBone("Stalk", outDir * dist, 5.8 + (i % 2) * 1.2, -ang, 14 + (i % 2) * 6, outDir)
		end

		-- Brote explosivo en 0.13 s con ligero overshoot elástico.
		local riseDur = 0.13
		local riseStart = os.clock()
		local riseConn: RBXScriptConnection? = nil
		riseConn = RunService.RenderStepped:Connect(function()
			local a = math.clamp((os.clock() - riseStart) / riseDur, 0, 1)
			if scope.Destroyed then
				if riseConn then riseConn:Disconnect() end
				return
			end
			local inv = 1 - a
			local ease = 1 - inv * inv * (2.2 * inv - 1.2)
			for _, b in bones do
				local yShift = -b.Height * (1 - math.min(ease, 1.05))
				local cf = CFrame.new(b.BasePos + Vector3.new(0, yShift, 0)) * b.BaseRot * CFrame.new(b.CenterOff * b.Scale)
				if b.Main.Parent then b.Main.CFrame = cf end
				if b.Outline.Parent then b.Outline.CFrame = cf end
			end
			if a >= 1 and riseConn then
				riseConn:Disconnect()
			end
		end)
		if riseConn then
			scope:Add(riseConn)
		end

		-- Estallido en fragmentos giratorios tras `holdDur`.
		scope:Delay(holdDur, function()
			if scope.Destroyed then return end
			local shPos = zoneFloorPos + UP * 1.0
			if sfx.CustomShatter ~= "" then
				playAttackSound(shPos, sfx.CustomShatter, {
					Volume = 0.80, Pitch = 1.02, Variation = 0.05, MaxConcurrent = 5,
					MinDistance = 68, MaxDistance = 245, Group = bossSfxGroup,
				})
			else
				playAttackSound(shPos, sfx.Shatter, {
					Volume = 0.68, Pitch = 1.04, Variation = 0.05, MaxConcurrent = 4,
					MinDistance = 66, MaxDistance = 240, Group = bossSfxGroup,
					MaxDuration = 2.40, FadeOut = 0.45,
				})
				playAttackSound(shPos, sfx.ShatterDust, {
					Volume = 0.52, Pitch = 1.02, Variation = 0.04, MaxConcurrent = 4,
					MinDistance = 64, MaxDistance = 235, Group = bossSfxGroup,
				})
			end

			type DebrisChunk = { Part: BasePart, Pos: Vector3, Vel: Vector3, RotVel: Vector3, Rot: Vector3 }
			local chunks: { DebrisChunk } = {}
			for idx, b in bones do
				if b.Main.Parent then b.Main:Destroy() end
				if b.Outline.Parent then b.Outline:Destroy() end
				local cnt = if idx <= 4 then 2 else 1
				for k = 1, cnt do
					local chunk = Instance.new("Part")
					chunk.Name = "BrackenTargetShard"
					chunk.Material = Enum.Material.SmoothPlastic
					chunk.Color = if k == 1 then IVORY else BONE
					chunk.Size = Vector3.new(0.55, if k == 1 then 1.8 else 1.0, 0.50)
					chunk.Anchored = true
					chunk.CanCollide = false
					chunk.CanQuery = false
					chunk.CanTouch = false
					chunk.CastShadow = false
					chunk.Parent = parent
					scope:Add(chunk)
					local startP = b.BasePos + Vector3.new(0, b.Height * (if k == 1 then 0.52 else 0.28), 0)
					local vel = b.OutDir * (5 + (idx % 3) * 2) + Vector3.new((math.random() - 0.5) * 7, 10 + math.random() * 10, (math.random() - 0.5) * 7)
					table.insert(chunks, {
						Part = chunk,
						Pos = startP,
						Vel = vel,
						RotVel = Vector3.new((math.random() - 0.5) * 14, (math.random() - 0.5) * 14, (math.random() - 0.5) * 14),
						Rot = Vector3.new(math.random() * 3, math.random() * 3, math.random() * 3),
					})
				end
			end

			local shStart = os.clock()
			local shDur = 0.72
			local shConn: RBXScriptConnection? = nil
			shConn = RunService.RenderStepped:Connect(function(dt)
				local a = math.clamp((os.clock() - shStart) / shDur, 0, 1)
				if scope.Destroyed or a >= 1 then
					if shConn then shConn:Disconnect() end
					for _, ch in chunks do
						if ch.Part.Parent then ch.Part:Destroy() end
					end
					return
				end
				local fade = math.clamp((a - 0.42) / 0.58, 0, 1)
				for _, ch in chunks do
					ch.Vel += Vector3.new(0, -56 * dt, 0)
					ch.Pos += ch.Vel * dt
					if ch.Pos.Y < zoneFloorPos.Y + 0.28 then
						ch.Pos = Vector3.new(ch.Pos.X, zoneFloorPos.Y + 0.28, ch.Pos.Z)
						ch.Vel = Vector3.new(ch.Vel.X * 0.55, math.abs(ch.Vel.Y) * 0.30, ch.Vel.Z * 0.55)
					end
					ch.Rot += ch.RotVel * dt
					if ch.Part.Parent then
						ch.Part.CFrame = CFrame.new(ch.Pos) * CFrame.Angles(ch.Rot.X, ch.Rot.Y, ch.Rot.Z)
						ch.Part.Transparency = fade
					end
				end
			end)
			if shConn then
				scope:Add(shConn)
			end
		end)
	end)
end

-- Bosque de huesos puntiagudos + tallos de doble nudillo en 3 oleadas, cenizas y estallido en fragmentos.
local function spawnBrackenForest(
	scope: EffectScope,
	parent: Instance,
	floorPos: Vector3,
	waveDelays: { number },
	shatterDelay: number,
	speed: number,
	preview: boolean,
	caster: Model?,
	startStun: number,
	startDisplaced: number,
	bounds: config.ArenaBounds?
)
	local sfx = config.Sounds.Bracken
	type BoneSpec = { Wave: number, Kind: "Spire" | "Stalk", Angle: number, Radius: number, HeightScale: number, TiltDeg: number, YawJitter: number }
	local specs: { BoneSpec } = {}

	-- Presupuesto optimizado para 60 FPS en co-op (26 huesos = 52 mallas con contorno tinta).
	-- Wave 1 (anillo interior: 5 púas + 4 tallos de doble nudillo)
	for i = 1, 5 do
		local ang = ((i - 1) / 5) * math.pi * 2 + (i % 2) * 0.20
		table.insert(specs, { Wave = 1, Kind = "Spire", Angle = ang, Radius = 6.2 + (i % 3) * 2.2, HeightScale = (9.8 + (i % 3) * 1.4) / 12.0, TiltDeg = 8 + (i % 3) * 4, YawJitter = (i * 0.35) % 0.6 - 0.3 })
	end
	for i = 1, 4 do
		local ang = ((i - 0.5) / 4) * math.pi * 2 + 0.26
		table.insert(specs, { Wave = 1, Kind = "Stalk", Angle = ang, Radius = 5.6 + (i % 3) * 2.1, HeightScale = (4.8 + (i % 3) * 0.68) / 5.64, TiltDeg = 10 + (i % 3) * 5, YawJitter = (i * 0.5) % 0.8 - 0.4 })
	end
	-- Wave 2 (anillo medio: 6 púas + 4 tallos)
	for i = 1, 6 do
		local ang = ((i - 1) / 6) * math.pi * 2 + 0.24
		table.insert(specs, { Wave = 2, Kind = "Spire", Angle = ang, Radius = 12.4 + (i % 3) * 2.8, HeightScale = (11.2 + (i % 3) * 1.2) / 12.0, TiltDeg = 10 + (i % 3) * 4, YawJitter = (i * 0.4) % 0.6 - 0.3 })
	end
	for i = 1, 4 do
		local ang = ((i - 0.3) / 4) * math.pi * 2 + 0.48
		table.insert(specs, { Wave = 2, Kind = "Stalk", Angle = ang, Radius = 11.6 + (i % 3) * 2.6, HeightScale = (5.0 + (i % 3) * 0.58) / 5.64, TiltDeg = 12 + (i % 3) * 4, YawJitter = (i * 0.4) % 0.7 - 0.35 })
	end
	-- Wave 3 (anillo exterior: 7 púas imponentes escala 1.10x)
	for i = 1, 7 do
		local ang = ((i - 1) / 7) * math.pi * 2 + 0.14
		table.insert(specs, { Wave = 3, Kind = "Spire", Angle = ang, Radius = 19.2 + (i % 3) * 2.5, HeightScale = ((12.8 + (i % 3) * 1.1) / 12.0) * 1.10, TiltDeg = 12 + (i % 3) * 4, YawJitter = (i * 0.3) % 0.6 - 0.3 })
	end

	type ActiveBone = {
		Main: MeshPart,
		Outline: MeshPart,
		CenterOff: Vector3,
		BasePos: Vector3,
		BaseRot: CFrame,
		Height: number,
		SpawnedAt: number,
		Scale: number,
		OutDir: Vector3,
		Shattered: boolean,
	}
	local activeBones: { ActiveBone } = {}
	local riseDur = math.max(0.14, 0.22 / speed)
	local eruptShakes = { 0.65, 0.78, 0.95 }

	local function placeBone(b: ActiveBone, yShift: number)
		local pivot = CFrame.new(b.BasePos + Vector3.new(0, yShift, 0)) * b.BaseRot
		local cf = pivot * CFrame.new(b.CenterOff * b.Scale)
		if b.Main.Parent then b.Main.CFrame = cf end
		if b.Outline.Parent then b.Outline.CFrame = cf end
	end

	local ashAtt = primitives.CreateAnchor(scope, parent, "BrackenAshHost", floorPos + Vector3.new(0, 4.5, 0))
	local ash = Instance.new("ParticleEmitter")
	ash.Name = "BrackenWhiteAsh"
	ash.Texture = SPARK_TEX
	ash.Color = ColorSequence.new(WHITE, IVORY)
	ash.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(0.6, 0.26),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	ash.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 1.0),
	})
	ash.Lifetime = NumberRange.new(1.4, 2.2)
	ash.Rate = 18
	ash.Speed = NumberRange.new(0.8, 2.2)
	ash.SpreadAngle = Vector2.new(85, 85)
	ash.Acceleration = Vector3.new(0, 1.2, 0)
	ash.LightEmission = 0.85
	ash.Enabled = false
	ash.Parent = ashAtt
	scope:Add(ash)

	for wave = 1, 3 do
		scope:Delay(waveDelays[wave], function()
			if scope.Destroyed then return end
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			if sfx.CustomWaveErupt ~= "" then
				if wave == 1 then
					playAttackSound(floorPos, sfx.CustomWaveErupt, {
						Volume = 0.92, Pitch = 1.0, Variation = 0.03, MaxConcurrent = 4,
						MinDistance = 76, MaxDistance = 260, Group = bossSfxGroup,
					})
				elseif sfx.CustomZoneErupt ~= "" then
					playAttackSound(floorPos, sfx.CustomZoneErupt, {
						Volume = 0.64, Pitch = 0.96 + wave * 0.04, Variation = 0.04, MaxConcurrent = 5,
						MinDistance = 72, MaxDistance = 250, Group = bossSfxGroup,
					})
				else
					playAttackSound(floorPos, sfx.WaveErupt, {
						Volume = 0.44, Pitch = 0.96 + wave * 0.04, Variation = 0.05, MaxConcurrent = 5,
						MinDistance = 68, MaxDistance = 245, Group = bossSfxGroup,
					})
				end
			else
				playAttackSound(floorPos, sfx.WaveErupt, {
					Volume = 0.68 + wave * 0.05, Pitch = 0.96 + wave * 0.04, Variation = 0.05, MaxConcurrent = 5,
					MinDistance = 68, MaxDistance = 245, Group = bossSfxGroup,
				})
				playAttackSound(floorPos, sfx.WaveRock, {
					Volume = 0.58 + wave * 0.05, Pitch = 0.94 - wave * 0.03, Variation = 0.04, MaxConcurrent = 5,
					MinDistance = 70, MaxDistance = 245, Group = bossSfxGroup,
				})
				playAttackSound(floorPos, sfx.WaveRumble, {
					Volume = 0.56 + wave * 0.04, Pitch = 0.92, Variation = 0.04, MaxConcurrent = 5,
					MinDistance = 66, MaxDistance = 240, Group = bossSfxGroup,
				})
			end
			if not preview then
				primitives.CameraImpulse(scope, floorPos, eruptShakes[wave], 16, 0.018, 0.22)
			end
			if wave == 3 and ash.Parent then
				ash.Enabled = true
			end

			local dustCount = 0
			for _, sp in specs do
				if sp.Wave ~= wave then continue end
				local outDir = Vector3.new(math.cos(sp.Angle), 0, math.sin(sp.Angle))
				local pos = floorPos + outDir * sp.Radius
				if bounds and not arena.Inside(bounds, pos) then continue end
				local baseFloorY = if bounds and bounds.FloorY then bounds.FloorY else floorPos.Y
				pos = Vector3.new(pos.X, resolveVisualFloorY(pos, baseFloorY), pos.Z)
				local mainName: shapes.ShapeName = if sp.Kind == "Spire" then "BoneSpire" else "BoneStalk"
				local outName: shapes.ShapeName = if sp.Kind == "Spire" then "BoneSpireOutline" else "BoneStalkOutline"
				local main = shapes.Clone(mainName)
				local outline = shapes.Clone(outName)
				local centerOff = (main:GetAttribute("ShapeCenterOffset") :: Vector3?) or Vector3.zero
				local sc = sp.HeightScale
				main.Size = main.Size * sc
				outline.Size = outline.Size * sc
				main.Color = if main.TextureContent ~= Content.none then WHITE else IVORY
				main.Material = if main.TextureContent ~= Content.none then Enum.Material.SmoothPlastic else Enum.Material.Limestone
				main.Transparency = 0
				main.DoubleSided = false
				main.Parent = parent
				scope:Add(main)
				outline.DoubleSided = false
				styleLayer(outline, INK, false, 0.0, parent, scope)

				local baseRot = CFrame.Angles(0, -sp.Angle + sp.YawJitter, -math.rad(sp.TiltDeg))
				local rawH = if sp.Kind == "Spire" then 12.0 * sc else 5.64 * sc

				local entry: ActiveBone = {
					Main = main,
					Outline = outline,
					CenterOff = centerOff,
					BasePos = pos,
					BaseRot = baseRot,
					Height = rawH,
					SpawnedAt = os.clock(),
					Scale = sc,
					OutDir = outDir,
					Shattered = false,
				}
				placeBone(entry, -rawH)
				table.insert(activeBones, entry)

				-- Polvo y esquirlas de suelo en una muestra por oleada para respetar presupuesto de partículas.
				if dustCount < 6 then
					dustCount += 1
					local dAt = primitives.CreateAnchor(scope, parent, "BrackenDust", pos + Vector3.new(0, 0.35, 0))
					primitives.EmitBurst(scope, dAt, {
						Name = "BrackenEruptDust",
						Texture = SMOKE_TEX,
						Color = ColorSequence.new(Color3.fromRGB(205, 198, 190), Color3.fromRGB(98, 92, 96)),
						Size = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1.4),
							NumberSequenceKeypoint.new(1, 4.2),
						}),
						Life = 0.55,
						Count = 5,
						Speed = 8,
						Brightness = 0.65,
						Acceleration = Vector3.new(0, 5, 0),
						Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 0.45),
							NumberSequenceKeypoint.new(1, 1.0),
						}),
					})
					spawnBonePetalVolley(scope, parent, pos + Vector3.new(0, 0.6, 0), 3, 1.4, 3.8, 0.32 / speed, 0.80, 0.25)
				end
			end
		end)
	end

	-- Animación de brote elástico hacia arriba para cada hueso activo.
	local riseConn: RBXScriptConnection? = nil
	riseConn = RunService.RenderStepped:Connect(function()
		if scope.Destroyed then
			if riseConn then riseConn:Disconnect() end
			return
		end
		local now = os.clock()
		for _, b in activeBones do
			if b.Shattered then continue end
			local a = math.clamp((now - b.SpawnedAt) / riseDur, 0, 1)
			local inv = 1 - a
			local overshoot = 1 - inv * inv * (2.2 * inv - 1.2)
			local yShift = -b.Height * (1 - math.min(overshoot, 1.04))
			placeBone(b, yShift)
		end
	end)
	if riseConn then
		scope:Add(riseConn)
	end

	-- Estallido final del bosque en fragmentos giratorios con gravedad y rebote suave.
	scope:Delay(shatterDelay, function()
		if scope.Destroyed then return end
		if ash.Parent then ash.Enabled = false end
		if riseConn then riseConn:Disconnect() end

		signalMusicDuck(0.90, preview)
		if sfx.CustomShatter ~= "" then
			playAttackSound(floorPos, sfx.CustomShatter, {
				Volume = 0.94, Pitch = 0.96, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 78, MaxDistance = 265, Group = bossSfxGroup,
			})
			playAttackSound(floorPos, sfx.ShatterDust, {
				Volume = 0.34, Pitch = 0.96, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 70, MaxDistance = 245, Group = bossSfxGroup,
			})
		else
			playAttackSound(floorPos, sfx.Shatter, {
				Volume = 0.82, Pitch = 0.98, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 76, MaxDistance = 260, Group = bossSfxGroup,
			})
			playAttackSound(floorPos, sfx.ShatterDust, {
				Volume = 0.68, Pitch = 0.96, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 70, MaxDistance = 245, Group = bossSfxGroup,
			})
		end
		if not preview then
			primitives.CameraImpulse(scope, floorPos, 0.55, 15, 0.016, 0.22)
		end

		type DebrisChunk = { Part: BasePart, Pos: Vector3, Vel: Vector3, RotVel: Vector3, Rot: Vector3 }
		local chunks: { DebrisChunk } = {}
		for idx, b in activeBones do
			b.Shattered = true
			if b.Main.Parent then b.Main:Destroy() end
			if b.Outline.Parent then b.Outline:Destroy() end

			-- 1 o 2 trozos de hueso cayendo por columna (~36 shards totales) para fluidez en co-op.
			local shardCount = if idx % 3 == 0 then 2 else 1
			for k = 1, shardCount do
				local chunk = Instance.new("Part")
				chunk.Name = "BrackenBoneShard"
				chunk.Material = Enum.Material.SmoothPlastic
				chunk.Color = if k == 1 then IVORY else BONE
				local h = if k == 1 then 1.3 + (idx % 3) * 0.45 else 0.7 + (idx % 2) * 0.4
				chunk.Size = Vector3.new(0.45, h, 0.42)
				chunk.Anchored = true
				chunk.CanCollide = false
				chunk.CanQuery = false
				chunk.CanTouch = false
				chunk.CastShadow = false
				chunk.Parent = parent
				scope:Add(chunk)

				local startPos = b.BasePos + Vector3.new(0, b.Height * (if k == 1 then 0.55 else 0.28), 0)
				local vel = b.OutDir * (4.5 + (idx % 4) * 1.8) + Vector3.new((math.random() - 0.5) * 6, 8 + math.random() * 10, (math.random() - 0.5) * 6)
				table.insert(chunks, {
					Part = chunk,
					Pos = startPos,
					Vel = vel,
					RotVel = Vector3.new((math.random() - 0.5) * 14, (math.random() - 0.5) * 14, (math.random() - 0.5) * 14),
					Rot = Vector3.new(math.random() * 3, math.random() * 3, math.random() * 3),
				})
			end
			if idx % 4 == 0 then
				spawnBonePetalVolley(scope, parent, b.BasePos + Vector3.new(0, b.Height * 0.4, 0), 3, 1.8, 5.2, 0.36 / speed, 0.78, 0.25)
			end
		end

		local shStart = os.clock()
		local shDur = math.max(0.55, 0.85 / speed)
		local shConn: RBXScriptConnection? = nil
		shConn = RunService.RenderStepped:Connect(function(dt)
			local alpha = math.clamp((os.clock() - shStart) / shDur, 0, 1)
			if scope.Destroyed or alpha >= 1 then
				if shConn then shConn:Disconnect() end
				for _, ch in chunks do
					if ch.Part.Parent then ch.Part:Destroy() end
				end
				return
			end
			local fade = math.clamp((alpha - 0.42) / 0.58, 0, 1)
			for _, ch in chunks do
				ch.Vel += Vector3.new(0, -56 * dt, 0)
				ch.Pos += ch.Vel * dt
				if ch.Pos.Y < floorPos.Y + 0.25 then
					ch.Pos = Vector3.new(ch.Pos.X, floorPos.Y + 0.25, ch.Pos.Z)
					ch.Vel = Vector3.new(ch.Vel.X * 0.55, math.abs(ch.Vel.Y) * 0.32, ch.Vel.Z * 0.55)
				end
				ch.Rot += ch.RotVel * dt
				if ch.Part.Parent then
					ch.Part.CFrame = CFrame.new(ch.Pos) * CFrame.Angles(ch.Rot.X, ch.Rot.Y, ch.Rot.Z)
					ch.Part.Transparency = fade
				end
			end
		end)
		if shConn then
			scope:Add(shConn)
		end
	end)
end

function KimimaroVFX.Play(
	parent: Instance,
	pose: CFrame,
	_target: Vector3,
	_landed: boolean,
	preview: boolean,
	variant: (boolean | string)?,
	caster: Model?,
	cast: config.CastPayload?
)
	local scope = primitives.CreateEffectScope(
		parent,
		if variant == "BrackenDance"
			then { MaxParticles = 240, MaxSounds = 22 }
			elseif variant == "TenFingerBullets"
			then { MaxParticles = 160, MaxSounds = 20 }
			elseif variant == "CamelliaDance"
			then { MaxParticles = 140, MaxSounds = 16 }
			else { MaxParticles = 120, MaxSounds = 16 }
	)
	local elapsed = if cast then math.max(0, workspace:GetServerTimeNow() - cast.StartTime) else 0
	local function schedule(offset: number, callback: () -> ())
		scope:Delay(offset - elapsed, callback)
	end
	local startStun = if caster and typeof(caster:GetAttribute("StunnedUntil")) == "number"
		then caster:GetAttribute("StunnedUntil") :: number
		else 0
	local startDisplaced = if caster and typeof(caster:GetAttribute("DisplacedUntil")) == "number"
		then caster:GetAttribute("DisplacedUntil") :: number
		else 0

	if variant == "KimimaroDeath" then
		signalMusicDuck(1.60, preview)
		local deathPos = liveRootCF(caster, pose).Position
		playAttackSound(deathPos, config.Sounds.Death, {
			Volume = 0.72, Pitch = 0.96, Variation = 0.05, MaxConcurrent = 4,
			MinDistance = 60, MaxDistance = 230, Group = bossSfxGroup,
		})
		playAttackSound(deathPos, config.Sounds.DeathDebris, {
			Volume = 0.56, Pitch = 0.92, Variation = 0.05, MaxConcurrent = 4,
			MinDistance = 60, MaxDistance = 230, Group = bossSfxGroup,
		})
		spawnBonePetalVolley(scope, parent, deathPos, 20, 4.0, 9.5, 0.50, 1.0, 0.2)
		spawnJaggedBurst(scope, parent, nil, CFrame.new(deathPos), 0, 2.0, 9.0, 0.36, false)
		return
	end

	if variant == "WillowDanceCancel" or variant == "CamelliaDanceCancel" or variant == "TenFingerBulletsCancel" or variant == "BrackenDanceCancel" then
		return
	end

	-- El aviso y los proyectiles comparten el origen y los cinco tramos fijados al apuntar.
	if variant == "TenFingerLock" then
		if not cast or not cast.At or not cast.Distances then return end
		local launchAt, limits, index = cast.At, cast.Distances, cast.Index
		local angles = if index == 1 then config.TenFingerVolley1Angles
			elseif index == 2 then config.TenFingerVolley2Angles else config.TenFingerVolley3Angles
		local baseFloorY = cast.Bounds.FloorY or pose.Position.Y
		local floor = Vector3.new(pose.Position.X, resolveVisualFloorY(pose.Position, baseFloorY), pose.Position.Z)
		local remaining = launchAt - workspace:GetServerTimeNow()
		for _, i in { 1, 3, 5 } do
			local dir = rotateDirXZ(pose.LookVector, angles[i])
			local endXZ = floor + dir * limits[i]
			local endPos = Vector3.new(endXZ.X, resolveVisualFloorY(endXZ, baseFloorY), endXZ.Z)
			primitives.GroundTelegraph(scope, parent, floor, endPos, 1.65,
				remaining, ColorSequence.new(ICE_BLUE, FLAME_BLUE))
		end
		scope:Delay(remaining, function()
			spawnTenFingerVolleyFX(scope, parent, nil, pose, angles, config.TenFingerBulletSpeed,
				config.TenFingerRange, if index == 3 then 1.16 elseif index == 2 then 1.03 else 1,
				index == 3, limits, launchAt)
		end)
		return
	end

	if variant == "BrackenTargetZone" then
		local zoneScope = primitives.CreateEffectScope(parent, { MaxParticles = 140, MaxSounds = 10 })
		if caster then
			local zHum = caster:FindFirstChildOfClass("Humanoid")
			if zHum then
				zoneScope:Add(zHum.Died:Connect(function()
					zoneScope:Destroy()
				end))
			end
		end
		local zoneFallbackY = if cast and cast.Bounds.FloorY then cast.Bounds.FloorY else _target.Y
		local zoneVisualPos = Vector3.new(_target.X, resolveVisualFloorY(_target, zoneFallbackY), _target.Z)
		spawnBrackenTargetZoneFX(
			zoneScope,
			parent,
			zoneVisualPos,
			if cast and cast.Radius then cast.Radius else config.BrackenTargetRadius,
			if cast and cast.At then math.max(0, cast.At - workspace:GetServerTimeNow()) else config.BrackenTargetTelegraphTime,
			config.BrackenTargetHoldTime,
			preview,
			if cast then cast.Bounds else nil
		)
		return
	end

	-- === Ataque 4: "Danza del Helecho" (Sawarabi no Mai) — SIN aura en el cuerpo ===
	if variant == "BrackenDance" then
		local rawSpeed = if cast then cast.Speed elseif caster then caster:GetAttribute("KimimaroAttackSpeed") else nil
		local speed = math.clamp(if typeof(rawSpeed) == "number" then rawSpeed else config.BrackenDanceSpeed, 0.25, 3.0)
		local groundOffset = 2.9
		local sfx = config.Sounds.Bracken

		if caster then
			caster:SetAttribute("KimimaroCastClip", "BrackenDance")
			caster:SetAttribute("KimimaroCancelAt", nil)
			caster:SetAttribute("KimimaroAttackSpeed", speed)
			caster:SetAttribute("KimimaroCast", os.clock() - elapsed)
			-- Sin HighlightPulse ni aura en el cuerpo: solo fuego blanco en la mano derecha.
			local hum = caster:FindFirstChildOfClass("Humanoid")
			if hum then
				scope:Add(hum.Died:Connect(function()
					scope:Destroy()
				end))
			end
			spawnBrackenRightHandFire(
				scope,
				caster,
				config.BrackenFlameIgniteTime / speed,
				config.BrackenStandUpTime / speed
			)
		end

		-- F06: encendido del fuego blanco en la punta del brazo derecho.
		schedule(config.BrackenFlameIgniteTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			if sfx.CustomFlameIgnite ~= "" then
				playAttackSound(cf.Position, sfx.CustomFlameIgnite, {
					Volume = 0.84, Pitch = 1.0, Variation = 0.03, MaxConcurrent = 4,
					MinDistance = 64, MaxDistance = 235, Group = bossSfxGroup,
				})
			else
				playAttackSound(cf.Position, sfx.FlameIgnite, {
					Volume = 0.58, Pitch = 1.12, Variation = 0.05, MaxConcurrent = 4,
					MinDistance = 56, MaxDistance = 220, Group = bossSfxGroup,
				})
			end
		end)

		-- F36: golpe firme de palma derecha al suelo -> onda blanca + grietas luminosas + bosque concéntrico exacto.
		schedule(config.BrackenPalmSlamTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local floorPos = if cast then Vector3.new(
				pose.Position.X,
				resolveVisualFloorY(pose.Position, cast.Bounds.FloorY or pose.Position.Y),
				pose.Position.Z
			) else liveFloorPos(caster, pose, groundOffset)
			local slamPos = floorPos + Vector3.new(0, 0.4, 0)
			local slamAt = primitives.CreateAnchor(scope, parent, "BrackenPalmSlamSFX", slamPos)
			signalMusicDuck(1.45, preview)
			if sfx.CustomPalmSlam ~= "" then
				playAttackSound(slamPos, sfx.CustomPalmSlam, {
					Volume = 0.96, Pitch = 1.0, Variation = 0.03, MaxConcurrent = 4,
					MinDistance = 80, MaxDistance = 270, Group = bossSfxGroup,
				})
				playAttackSound(slamPos, sfx.PalmSub, {
					Volume = 0.36, Pitch = 0.88, Variation = 0.03, MaxConcurrent = 4,
					MinDistance = 78, MaxDistance = 260, Group = bossSfxGroup,
					MaxDuration = 2.00, FadeOut = 0.50,
				})
			else
				playAttackSound(slamPos, sfx.PalmSlam, {
					Volume = 0.88, Pitch = 0.95, Variation = 0.04, MaxConcurrent = 4,
					MinDistance = 76, MaxDistance = 260, Group = bossSfxGroup,
				})
				playAttackSound(slamPos, sfx.PalmSub, {
					Volume = 0.68, Pitch = 0.88, Variation = 0.03, MaxConcurrent = 4,
					MinDistance = 78, MaxDistance = 260, Group = bossSfxGroup,
					MaxDuration = 2.20, FadeOut = 0.55,
				})
				playAttackSound(slamPos, sfx.CrackSpread, {
					Volume = 0.62, Pitch = 1.04, Variation = 0.05, MaxConcurrent = 4,
					MinDistance = 70, MaxDistance = 245, Group = bossSfxGroup,
					MaxDuration = 1.65, FadeOut = 0.35,
				})
			end

			local light = makePointLight(scope, slamAt, 22, 4.4, WHITE)
			spr.target(light, 0.92, 6, { Range = 0, Brightness = 0 })

			local floorCF = CFrame.new(floorPos + Vector3.new(0, groundOffset, 0))
			spawnFlatGroundRing(scope, parent, nil, floorCF, groundOffset, WHITE, 0.25, 3.6, 0.45 / speed, 0.15)
			spawnJaggedBurst(scope, parent, nil, floorCF, -groundOffset + 0.16, 2.4, 16.5, 0.36 / speed, true)
			-- El bosque permanece tras F96, pero comparte la cancelación de su lanzamiento.
			local forestFolder = Instance.new("Folder")
			forestFolder.Name = "KimimaroBrackenForest"
			forestFolder.Parent = parent
			Debris:AddItem(forestFolder, math.max(5.5, (config.BrackenDanceDuration - config.BrackenPalmSlamTime) / speed + 1.5))
			local forestScope = primitives.CreateEffectScope(forestFolder, { MaxParticles = 180, MaxSounds = 14 })
			if caster then
				local fHum = caster:FindFirstChildOfClass("Humanoid")
				if fHum then
					forestScope:Add(fHum.Died:Connect(function()
						forestScope:Destroy()
						if forestFolder.Parent then forestFolder:Destroy() end
					end))
				end
			end

			local cracksDelay = (config.BrackenCracksExpandTime - config.BrackenPalmSlamTime) / speed
			forestScope:Delay(cracksDelay, function()
				spawnBrackenGroundCracks(
					forestScope,
					forestFolder,
					floorPos,
					math.max(0.20, (config.BrackenWave1Time - config.BrackenCracksExpandTime) / speed),
					math.max(0.4, (config.BrackenShatterTime - config.BrackenCracksExpandTime + 0.25) / speed),
					0.85 / speed,
					1.85,
					if cast then cast.Bounds else nil
				)
			end)
			-- El bosque nace exactamente centrado en la palma apoyada en F36.
			spawnBrackenForest(
				forestScope,
				forestFolder,
				floorPos,
				{
					(config.BrackenWave1Time - config.BrackenPalmSlamTime) / speed,
					(config.BrackenWave2Time - config.BrackenPalmSlamTime) / speed,
					(config.BrackenWave3Time - config.BrackenPalmSlamTime) / speed,
				},
				(config.BrackenShatterTime - config.BrackenPalmSlamTime) / speed,
				speed,
				preview,
				caster,
				startStun,
				startDisplaced,
				if cast then cast.Bounds else nil
			)
			-- En la Galería mostramos 2 erupciones dirigidas escalonadas frente a Kimimaro.
			if preview then
				local cf = liveRootCF(caster, pose)
				local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
				fwd = if fwd.Magnitude > 1e-4 then fwd.Unit else Vector3.new(0, 0, 1)
				for idx, dist in { 14, 24 } do
					local previewZonePos = floorPos + fwd * dist
					forestScope:Delay((idx - 1) * 0.55, function()
						spawnBrackenTargetZoneFX(
							forestScope,
							forestFolder,
							previewZonePos,
							config.BrackenTargetRadius * 0.85,
							config.BrackenTargetTelegraphTime,
							config.BrackenTargetHoldTime,
							true
						)
					end)
				end
			end
			if not preview then
				primitives.CameraImpulse(scope, floorPos, 0.78, 16, 0.02, 0.26)
			end
		end)

		-- F114: anillo sutil de ventana vulnerable mientras se yergue sereno antes del estallido.
		schedule(config.BrackenVulnerableStartTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			spawnFlatGroundRing(scope, parent, caster, pose, groundOffset, BONE, 0.85, 0.42, 0.45 / speed, 0.45)
		end)
		return
	end

	-- === Ataque 3: "Diez Dedos Perforantes" (Teshi Sendan) — 3 ráfagas de 5 balas de hueso ===
	if variant == "TenFingerBullets" then
		local rawSpeed = if cast then cast.Speed elseif caster then caster:GetAttribute("KimimaroAttackSpeed") else nil
		local speed = math.clamp(if typeof(rawSpeed) == "number" then rawSpeed else config.TenFingerSpeed, 0.25, 3.0)
		local groundOffset = 2.9
		local sfx = config.Sounds.TenFinger

		if caster then
			caster:SetAttribute("KimimaroCastClip", "TenFingerBullets")
			caster:SetAttribute("KimimaroCancelAt", nil)
			caster:SetAttribute("KimimaroAttackSpeed", speed)
			caster:SetAttribute("KimimaroCast", os.clock() - elapsed)
			primitives.HighlightPulse(scope, caster, ICE_BLUE, 0.42 / speed)
			local hum = caster:FindFirstChildOfClass("Humanoid")
			if hum then
				scope:Add(hum.Died:Connect(function()
					scope:Destroy()
				end))
			end
		end

		-- F0: postura y preparación del aura violeta + orbes en las puntas de las manos.
		local startPos = liveRootCF(caster, pose).Position
		if sfx.CustomCharge == "" then
			playAttackSound(startPos, sfx.AuraStart, {
				Volume = 0.52, Pitch = 1.18, Variation = 0.05, MaxConcurrent = 4,
				MinDistance = 58, MaxDistance = 220, Group = bossSfxGroup,
			})
		else
			playAttackSound(startPos, sfx.AuraStart, {
				Volume = 0.30, Pitch = 1.18, Variation = 0.05, MaxConcurrent = 4,
				MinDistance = 58, MaxDistance = 220, Group = bossSfxGroup,
			})
		end
		if caster then
			spawnTenFingerAuraAndTips(
				scope,
				caster,
				config.TenFingerChargeStartTime / speed,
				{
					config.TenFingerVolley1Time / speed,
					config.TenFingerVolley2Time / speed,
					config.TenFingerVolley3Time / speed,
				},
				config.TenFingerVulnerableStartTime / speed
			)
		end

		-- F14: inicio de carga violeta; F20: telégrafo abanico ráfaga 1 sincronizado al aim-lock del servidor.
		schedule(config.TenFingerChargeStartTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			if sfx.CustomCharge ~= "" then
				playAttackSound(cf.Position, sfx.CustomCharge, {
					Volume = 0.84, Pitch = 1.0, Variation = 0.03, MaxConcurrent = 4,
					MinDistance = 66, MaxDistance = 240, Group = bossSfxGroup,
				})
			else
				playAttackSound(cf.Position, sfx.Charge, {
					Volume = 0.54, Pitch = 1.14, Variation = 0.04, MaxConcurrent = 4,
					MinDistance = 60, MaxDistance = 225, Group = bossSfxGroup,
					MaxDuration = 1.25, FadeOut = 0.30,
				})
				playAttackSound(cf.Position, sfx.ChargeBone, {
					Volume = 0.56, Pitch = 1.30, Variation = 0.05, MaxConcurrent = 4,
					MinDistance = 58, MaxDistance = 220, Group = bossSfxGroup,
				})
			end
		end)

		schedule(config.TenFingerVolley1LockTime / speed, function()
			if cast then return end
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local teleDur = math.max(0.14, (config.TenFingerVolley1Time - config.TenFingerVolley1LockTime) / speed)
			spawnTenFingerGroundFan(scope, parent, caster, pose, groundOffset, config.TenFingerVolley1Angles, config.TenFingerRange, teleDur)
		end)

		-- F32: Ráfaga 1 (5 balas de hueso).
		schedule(config.TenFingerVolley1Time / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			if sfx.CustomVolley1 ~= "" then
				playAttackSound(cf.Position, sfx.CustomVolley1, {
					Volume = 0.92, Pitch = 1.0, Variation = 0.03, MaxConcurrent = 6,
					MinDistance = 72, MaxDistance = 250, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FirePunch, {
					Volume = 0.32, Pitch = 1.18, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 64, MaxDistance = 235, Group = bossSfxGroup,
				})
			else
				playAttackSound(cf.Position, sfx.FireCrack, {
					Volume = 0.76, Pitch = 1.18, Variation = 0.05, MaxConcurrent = 6,
					MinDistance = 64, MaxDistance = 235, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FireWhoosh, {
					Volume = 0.80, Pitch = 1.08, Variation = 0.05, MaxConcurrent = 6,
					MinDistance = 66, MaxDistance = 240, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FirePunch, {
					Volume = 0.66, Pitch = 1.16, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 64, MaxDistance = 235, Group = bossSfxGroup,
				})
			end
			if not cast then
				spawnTenFingerVolleyFX(scope, parent, caster, pose, config.TenFingerVolley1Angles, config.TenFingerBulletSpeed, config.TenFingerRange, 1.0, false)
			end
			if not preview then
				primitives.CameraImpulse(scope, cf.Position, 0.38, 13, 0.012, 0.15)
			end
		end)

		-- F40: telégrafo abanico ráfaga 2 sincronizado al aim-lock del servidor.
		schedule(config.TenFingerVolley2LockTime / speed, function()
			if cast then return end
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local teleDur = math.max(0.12, (config.TenFingerVolley2Time - config.TenFingerVolley2LockTime) / speed)
			spawnTenFingerGroundFan(scope, parent, caster, pose, groundOffset, config.TenFingerVolley2Angles, config.TenFingerRange, teleDur)
		end)

		-- F48: Ráfaga 2 (5 balas de hueso).
		schedule(config.TenFingerVolley2Time / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			if sfx.CustomVolley2 ~= "" then
				playAttackSound(cf.Position, sfx.CustomVolley2, {
					Volume = 0.95, Pitch = 1.0, Variation = 0.03, MaxConcurrent = 6,
					MinDistance = 74, MaxDistance = 255, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FirePunch, {
					Volume = 0.34, Pitch = 1.24, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 66, MaxDistance = 240, Group = bossSfxGroup,
				})
			else
				playAttackSound(cf.Position, sfx.FireCrack, {
					Volume = 0.80, Pitch = 1.26, Variation = 0.05, MaxConcurrent = 6,
					MinDistance = 66, MaxDistance = 240, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FireWhoosh, {
					Volume = 0.84, Pitch = 1.15, Variation = 0.05, MaxConcurrent = 6,
					MinDistance = 68, MaxDistance = 245, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FirePunch, {
					Volume = 0.70, Pitch = 1.24, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 66, MaxDistance = 240, Group = bossSfxGroup,
				})
			end
			if not cast then
				spawnTenFingerVolleyFX(scope, parent, caster, pose, config.TenFingerVolley2Angles, config.TenFingerBulletSpeed, config.TenFingerRange, 1.03, false)
			end
			if not preview then
				primitives.CameraImpulse(scope, cf.Position, 0.42, 14, 0.013, 0.16)
			end
		end)

		-- F56: telégrafo abanico ráfaga 3 remate sincronizado al aim-lock del servidor.
		schedule(config.TenFingerVolley3LockTime / speed, function()
			if cast then return end
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local teleDur = math.max(0.14, (config.TenFingerVolley3Time - config.TenFingerVolley3LockTime) / speed)
			spawnTenFingerGroundFan(scope, parent, caster, pose, groundOffset, config.TenFingerVolley3Angles, config.TenFingerRange, teleDur)
		end)

		-- F68: Ráfaga 3 remate (5 balas más grandes + audio más pesado + impulso mayor).
		schedule(config.TenFingerVolley3Time / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			if sfx.CustomVolley3 ~= "" then
				playAttackSound(cf.Position, sfx.CustomVolley3, {
					Volume = 1.0, Pitch = 1.0, Variation = 0.02, MaxConcurrent = 6,
					MinDistance = 78, MaxDistance = 265, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FireFinisher, {
					Volume = 0.38, Pitch = 0.96, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 72, MaxDistance = 255, Group = bossSfxGroup,
				})
			else
				playAttackSound(cf.Position, sfx.FireFinisherCrack, {
					Volume = 0.82, Pitch = 1.06, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 70, MaxDistance = 250, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FireFinisher, {
					Volume = 0.88, Pitch = 0.98, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 72, MaxDistance = 255, Group = bossSfxGroup,
				})
				playAttackSound(cf.Position, sfx.FireWhoosh, {
					Volume = 0.84, Pitch = 0.84, Variation = 0.04, MaxConcurrent = 6,
					MinDistance = 72, MaxDistance = 255, Group = bossSfxGroup,
				})
			end
			signalMusicDuck(0.95, preview)
			if not cast then
				spawnTenFingerVolleyFX(scope, parent, caster, pose, config.TenFingerVolley3Angles, config.TenFingerBulletSpeed, config.TenFingerRange, 1.16, true)
			end
			if not preview then
				primitives.CameraImpulse(scope, cf.Position, 0.64, 15, 0.018, 0.22)
			end
		end)

		-- F86: Pausa vulnerable (baja brazos + anillo sutil de castigo).
		schedule(config.TenFingerVulnerableStartTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			playAttackSound(cf.Position, sfx.Vulnerable, {
				Volume = 0.34, Pitch = 0.84, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 48, MaxDistance = 195, Group = bossSfxGroup,
			})
			spawnFlatGroundRing(scope, parent, caster, pose, groundOffset, BONE, 0.78, 0.40, 0.42 / speed, 0.45)
		end)
		return
	end

	-- === Paso 2 de "Danza de la Camelia" (Tsubaki no Mai): VFX anime blanco-lila + SFX completos ===
	if variant == "CamelliaDance" then
		local rawSpeed = if cast then cast.Speed elseif caster then caster:GetAttribute("KimimaroAttackSpeed") else nil
		local speed = math.clamp(if typeof(rawSpeed) == "number" then rawSpeed else config.CamelliaDanceSpeed, 0.25, 3.0)
		local groundOffset = 2.9
		local sfx = config.Sounds.Camellia

		if caster then
			caster:SetAttribute("KimimaroCastClip", "CamelliaDance")
			caster:SetAttribute("KimimaroCancelAt", nil)
			caster:SetAttribute("KimimaroAttackSpeed", speed)
			caster:SetAttribute("KimimaroCast", os.clock() - elapsed)
			primitives.HighlightPulse(scope, caster, LAVENDER, 0.40 / speed)
			local hum = caster:FindFirstChildOfClass("Humanoid")
			if hum then
				scope:Add(hum.Died:Connect(function()
					scope:Destroy()
				end))
			end
		end

		-- === F0: Aura blanco-lila, cintas helicoidales, espada de hueso y audio de inicio ===
		playAttackSound(liveRootCF(caster, pose).Position, sfx.AuraStart, {
			Volume = 0.48, Pitch = 1.06, Variation = 0.05, MaxConcurrent = 4,
			MinDistance = 56, MaxDistance = 220, Group = bossSfxGroup,
			MaxDuration = 1.45, FadeOut = 0.40,
		})
		if caster then
			spawnCamelliaAuraAndRibbons(
				scope,
				caster,
				config.CamelliaVulnerableStartTime / speed,
				config.CamelliaSwordDrawnTime / speed
			)
			spawnCamelliaBoneSwordAndTrail(
				scope,
				caster,
				config.CamelliaSwordPullTime / speed,
				config.CamelliaSwordDrawnTime / speed,
				(82 / 30) / speed,
				config.CamelliaVulnerableStartTime / speed
			)
		end

		-- === F12: Extracción de la espada desde el hombro izquierdo ===
		schedule(config.CamelliaSwordPullTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			local shoulder = if caster then caster:FindFirstChild("LeftUpperArm") else nil
			local pullPos = if shoulder and shoulder:IsA("BasePart")
				then shoulder.Position
				else (cf.Position + Vector3.new(0, 1.2, 0))
			playAttackSound(pullPos, sfx.SwordPull, {
				Volume = 0.66, Pitch = 0.98, Variation = 0.05, MaxConcurrent = 4,
				MinDistance = 58, MaxDistance = 220, Group = bossSfxGroup,
			})
			playAttackSound(pullPos, sfx.SwordEdge, {
				Volume = 0.64, Pitch = 1.06, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 58, MaxDistance = 225, Group = bossSfxGroup,
			})
			local cam = workspace.CurrentCamera
			local facing = if cam then CFrame.lookAt(pullPos, cam.CFrame.Position) else cf
			spawnCamelliaStarburst(scope, parent, pullPos, facing, 0.4, 2.6, 0.22 / speed)
		end)

		-- === F30: Telégrafo isométrico frontal de embestida (10.5 x 4.6 studs) ===
		schedule((30 / 30) / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			fwd = if fwd.Magnitude > 1e-4 then fwd.Unit else Vector3.new(0, 0, -1)
			local floorOrigin = liveFloorPos(caster, pose, groundOffset)
			local teleDur = math.max(0.12, (config.CamelliaThrustTime - 30 / 30) / speed)
			primitives.GroundTelegraph(
				scope,
				parent,
				floorOrigin,
				floorOrigin + fwd * 10.5,
				4.6,
				teleDur,
				ColorSequence.new(LAVENDER, VIOLET_RIM)
			)
			spawnFlatGroundRing(scope, parent, caster, pose, groundOffset, LAVENDER, 0.92, 0.30, teleDur, 0.30)
		end)

		-- === F36: Espada desenvainada lista (solo destello visual, sin audio redundante) ===
		schedule(config.CamelliaSwordDrawnTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			local rightHand = if caster then caster:FindFirstChild("RightHand") else nil
			local readyPos = if rightHand and rightHand:IsA("BasePart") then rightHand.Position else cf.Position
			local cam = workspace.CurrentCamera
			local facing = if cam then CFrame.lookAt(readyPos, cam.CFrame.Position) else cf
			spawnCamelliaStarburst(scope, parent, readyPos, facing, 0.35, 2.2, 0.18 / speed)
		end)

		-- === F46: Whoosh previo a la estocada ===
		schedule(math.max(0, (config.CamelliaThrustTime - 0.06) / speed), function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			playAttackSound(cf.Position, sfx.ThrustWhoosh, {
				Volume = 0.68, Pitch = 1.04, Variation = 0.05, MaxConcurrent = 5,
				MinDistance = 62, MaxDistance = 225, Group = bossSfxGroup,
			})
		end)

		-- === F48: Golpe 1 — Estocada perforante (starburst blanco-lila 3 capas + agujas + chispas) ===
		schedule(config.CamelliaThrustTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
			fwd = if fwd.Magnitude > 1e-4 then fwd.Unit else Vector3.new(0, 0, -1)
			local tipPos = cf.Position + fwd * 5.6 + Vector3.new(0, 0.35, 0)
			local thrustAt = primitives.CreateAnchor(scope, parent, "CamelliaThrustFX", tipPos)
			playAttackSound(tipPos, sfx.ThrustImpact, {
				Volume = 0.82, Pitch = 1.04, Variation = 0.05, MaxConcurrent = 4,
				MinDistance = 66, MaxDistance = 235, Group = bossSfxGroup,
			})
			local light = makePointLight(scope, thrustAt, 15, 4.0, LAVENDER)
			spr.target(light, 0.94, 7, { Range = 0, Brightness = 0 })

			local cam = workspace.CurrentCamera
			local facing = if cam then CFrame.lookAt(tipPos, cam.CFrame.Position) else CFrame.lookAt(tipPos, tipPos + fwd)
			spawnCamelliaStarburst(scope, parent, tipPos, facing, 0.9, 7.4, 0.26 / speed)
			spawnBonePetalVolley(scope, parent, tipPos, 14, 2.8, 7.2, 0.28 / speed, 0.95, 0.25)
			emitCamelliaSparkBurst(scope, thrustAt, 22, 20, 1.0)
			if not preview then
				primitives.CameraImpulse(scope, tipPos, 0.62, 15, 0.015, 0.20)
			end
		end)

		-- F64: el barrido acompaña la preparación hasta el contacto de F72.
		schedule(config.CamelliaCrescentWindupTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			playAttackSound(cf.Position, sfx.CrescentWhoosh, {
				Volume = 0.72, Pitch = 1.00, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 66, MaxDistance = 235, Group = bossSfxGroup,
			})
			spawnCamelliaCrescentSweep(
				scope, parent, caster, pose,
				0.45, math.rad(-18), math.rad(56),
				math.rad(-75), math.rad(95),
				0.34 / speed, 0.96
			)
		end)

		-- === F72: Golpe 2 — Gran corte media luna isométrico + impacto suelo + partículas ===
		schedule(config.CamelliaCrescentTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			local slashAt = primitives.CreateAnchor(scope, parent, "CamelliaCrescentFX", cf.Position)
			signalMusicDuck(1.10, preview)
			playAttackSound(cf.Position, sfx.CrescentSlash, {
				Volume = 0.86, Pitch = 0.98, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 72, MaxDistance = 250, Group = bossSfxGroup,
				MaxDuration = 2.40, FadeOut = 0.45,
			})
			playAttackSound(cf.Position, sfx.CrescentSub, {
				Volume = 0.66, Pitch = 0.86, Variation = 0.03, MaxConcurrent = 4,
				MinDistance = 74, MaxDistance = 250, Group = bossSfxGroup,
				MaxDuration = 1.95, FadeOut = 0.45,
			})
			local light = makePointLight(scope, slashAt, 18, 4.2, LAVENDER)
			spr.target(light, 0.92, 6, { Range = 0, Brightness = 0 })

			spawnCamelliaCrescentSweep(
				scope, parent, caster, pose,
				0.28, math.rad(-10), math.rad(-14),
				math.rad(-105), math.rad(125),
				0.34 / speed, 1.00
			)
			spawnJaggedBurst(scope, parent, caster, pose, -groundOffset + 0.16, 3.2, 13.0, 0.38 / speed, true)
			spawnBonePetalVolley(scope, parent, cf.Position + Vector3.new(0, 0.25, 0), 18, 4.0, 10.2, 0.40 / speed, 1.02, 0.42)
			emitCamelliaSparkBurst(scope, slashAt, 28, 22, 1.15)
			if not preview then
				primitives.CameraImpulse(scope, cf.Position, 0.84, 16, 0.02, 0.26)
			end
		end)

		-- === F84: Pausa vulnerable (retracción + anillo sutil de castigo) ===
		schedule(config.CamelliaVulnerableStartTime / speed, function()
			if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
			local cf = liveRootCF(caster, pose)
			playAttackSound(cf.Position, sfx.Vulnerable, {
				Volume = 0.30, Pitch = 0.82, Variation = 0.04, MaxConcurrent = 4,
				MinDistance = 48, MaxDistance = 190, Group = bossSfxGroup,
			})
			spawnFlatGroundRing(scope, parent, caster, pose, groundOffset, BONE, 0.78, 0.40, 0.40 / speed, 0.45)
		end)
		return
	end

	local rawSpeed = if cast then cast.Speed elseif caster then caster:GetAttribute("KimimaroAttackSpeed") else nil
	local speed = math.clamp(if typeof(rawSpeed) == "number" then rawSpeed else config.WillowDanceSpeed, 0.25, 3.0)
	local groundOffset = 2.9

	if caster then
		caster:SetAttribute("KimimaroCastClip", "WillowDance")
		caster:SetAttribute("KimimaroCancelAt", nil)
		caster:SetAttribute("KimimaroAttackSpeed", speed)
		caster:SetAttribute("KimimaroCast", os.clock() - elapsed)
		primitives.HighlightPulse(scope, caster, IVORY, config.PrepEndTime / speed)
		local hum = caster:FindFirstChildOfClass("Humanoid")
		if hum then
			scope:Add(hum.Died:Connect(function()
				scope:Destroy()
			end))
		end
	end

	-- El aviso empieza en F0 y los huesos emergen en F2.
	spawnFlatGroundRing(scope, parent, caster, pose, groundOffset, BONE, 0.25, 1.0, config.PrepEndTime / speed, 0.25)
	schedule(config.BoneEmergeTime / speed, function()
		local emergePos = liveRootCF(caster, pose).Position
		playAttackSound(emergePos, config.Sounds.BoneEmerge, {
			Volume = 0.68, Pitch = 1.08, Variation = 0.05, MaxConcurrent = 4,
			MinDistance = 58, MaxDistance = 220, Group = bossSfxGroup,
		})
		playAttackSound(emergePos, config.Sounds.BoneEmergeEdge, {
			Volume = 0.56, Pitch = 1.12, Variation = 0.04, MaxConcurrent = 4,
			MinDistance = 58, MaxDistance = 220, Group = bossSfxGroup,
		})
		if caster then
			spawnArmBoneBladesAndTrails(scope, caster, (config.VulnerableStartTime - config.BoneEmergeTime) / speed)
			for _, handName in { "LeftHand", "RightHand" } do
				local h = caster:FindFirstChild(handName)
				if h and h:IsA("BasePart") then
					spawnStarburst(scope, parent, h.Position, liveRootCF(caster, pose), 0.5, 2.8, 0.22 / speed)
				end
			end
		end
	end)

	-- Acentos opcionales de textura anime para Danza del Sauce (se activan solo cuando `WillowDanceTextures.*` tiene ID).
	local willowTex = config.WillowDanceTextures
	local function emitWillowTextureAccent(
		pos: Vector3,
		textureId: string,
		name: string,
		sizeStart: number,
		sizeEnd: number,
		count: number,
		spd: number,
		life: number,
		glow: number
	)
		if textureId == "" then
			return
		end
		local host = primitives.CreateAnchor(scope, parent, name, pos)
		primitives.EmitBurst(scope, host, {
			Name = name,
			Texture = textureId,
			Color = ColorSequence.new(WHITE, IVORY),
			Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, sizeStart),
				NumberSequenceKeypoint.new(1, sizeEnd),
			}),
			Life = life,
			Count = count,
			Speed = spd,
			Brightness = 2.6,
			LightEmission = glow,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.08),
				NumberSequenceKeypoint.new(1, 1.0),
			}),
		})
	end

	-- === Fase 2 (F15): Estocada derecha + estrella anime de 10 puntas y líneas de velocidad ===
	schedule(config.Hit1Time / speed, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
		local cf = liveRootCF(caster, pose)
		local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
		fwd = if fwd.Magnitude > 1e-4 then fwd.Unit else Vector3.new(0, 0, -1)
		local tipPos = cf.Position + fwd * 4.6 + Vector3.new(0, 0.35, 0)
		local thrustAt = primitives.CreateAnchor(scope, parent, "WillowThrustFX", tipPos)
		playAttackSound(tipPos, config.Sounds.RightThrust, {
			Volume = 0.72, Pitch = 1.08, Variation = 0.06, MaxConcurrent = 5,
			MinDistance = 60, MaxDistance = 225, Group = bossSfxGroup,
		})
		playAttackSound(tipPos, config.Sounds.RightThrustImpact, {
			Volume = 0.74, Pitch = 1.14, Variation = 0.05, MaxConcurrent = 5,
			MinDistance = 60, MaxDistance = 225, Group = bossSfxGroup,
		})
		local light = makePointLight(scope, thrustAt, 13, 3.6, WHITE)
		spr.target(light, 0.95, 7, { Range = 0, Brightness = 0 })

		spawnStarburst(scope, parent, tipPos, CFrame.lookAt(tipPos, tipPos + fwd), 0.8, 6.8, 0.24 / speed)
		spawnBonePetalVolley(scope, parent, tipPos, 12, 2.6, 6.5, 0.26 / speed, 0.92, 0.25)
		emitWillowTextureAccent(tipPos, willowTex.PierceStar, "WillowPierceStarTex", 1.8, 6.2, 1, 0, 0.24 / speed, 0.95)
		emitWillowTextureAccent(tipPos, willowTex.BoneShard, "WillowBoneShardTex1", 0.55, 0.12, 6, 16, 0.34 / speed, 0.55)
		if not preview then
			primitives.CameraImpulse(scope, tipPos, 0.45, 14, 0.015, 0.16)
		end
	end)

	-- === Fase 3 (F28): Corte cruzado izquierdo (media luna blanca multi-estriada + respaldo tinta) ===
	schedule(config.Hit2Time / speed, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
		local cf = liveRootCF(caster, pose)
		playAttackSound(cf.Position, config.Sounds.LeftCrossSlash, {
			Volume = 0.78, Pitch = 1.04, Variation = 0.05, MaxConcurrent = 5,
			MinDistance = 64, MaxDistance = 230, Group = bossSfxGroup,
		})
		playAttackSound(cf.Position, config.Sounds.LeftCrossBone, {
			Volume = 0.58, Pitch = 1.10, Variation = 0.05, MaxConcurrent = 6,
			MinDistance = 60, MaxDistance = 220, Group = bossSfxGroup,
		})
		spawnCrescentSweep(scope, parent, caster, pose, 0.25, math.rad(-20), math.rad(75), math.rad(-105), 0.28 / speed, 0.98)
		spawnBonePetalVolley(scope, parent, cf.Position + Vector3.new(0, 0.3, 0), 10, 3.2, 7.2, 0.28 / speed, 0.88, 0.6)
		emitWillowTextureAccent(cf.Position + Vector3.new(0, 0.3, 0), willowTex.SlashArc, "WillowSlashArcTex2", 3.6, 8.8, 2, 1.5, 0.28 / speed, 0.9)
		emitWillowTextureAccent(cf.Position + Vector3.new(0, 0.3, 0), willowTex.BoneShard, "WillowBoneShardTex2", 0.55, 0.12, 6, 17, 0.34 / speed, 0.55)
		if not preview then
			primitives.CameraImpulse(scope, cf.Position, 0.52, 14, 0.015, 0.18)
		end
	end)

	-- === Fase 4 (F43): Golpe girando (onda radial dentada manga + arco giratorio) ===
	schedule(config.Hit3Time / speed, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
		local cf = liveRootCF(caster, pose)
		playAttackSound(cf.Position, config.Sounds.SpinStrike, {
			Volume = 0.78, Pitch = 1.04, Variation = 0.04, MaxConcurrent = 5,
			MinDistance = 64, MaxDistance = 235, Group = bossSfxGroup,
		})
		playAttackSound(cf.Position, config.Sounds.SpinBurst, {
			Volume = 0.68, Pitch = 1.08, Variation = 0.04, MaxConcurrent = 5,
			MinDistance = 62, MaxDistance = 230, Group = bossSfxGroup,
		})
		spawnJaggedBurst(scope, parent, caster, pose, 0.15, 2.2, 12.2, 0.32 / speed, false)
		spawnCrescentSweep(scope, parent, caster, pose, 0.2, math.rad(6), math.rad(0), math.rad(-270), 0.30 / speed, 1.0)
		emitWillowTextureAccent(cf.Position + Vector3.new(0, 0.2, 0), willowTex.SlashArc, "WillowSlashArcTex3", 4.2, 9.6, 2, 1.8, 0.30 / speed, 0.9)
		emitWillowTextureAccent(cf.Position + Vector3.new(0, 0.2, 0), willowTex.RadialBurst, "WillowRadialBurstTex3", 2.8, 10.5, 1, 0, 0.32 / speed, 0.85)
		if not preview then
			primitives.CameraImpulse(scope, cf.Position, 0.62, 15, 0.015, 0.22)
		end
	end)

	-- === Fase 5 (F56): Giro completo ciclón 360° (doble anillo blanco + onda dentada + remolino suelo + lluvia pétalos) ===
	schedule(config.Hit4Time / speed, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
		local cf = liveRootCF(caster, pose)
		local finAt = primitives.CreateAnchor(scope, parent, "WillowFullSpinFX", cf.Position)
		signalMusicDuck(0.95, preview)
		playAttackSound(cf.Position, config.Sounds.FullSpin, {
			Volume = 0.72, Pitch = 1.18, Variation = 0.04, MaxConcurrent = 4,
			MinDistance = 70, MaxDistance = 245, Group = bossSfxGroup,
			MaxDuration = 1.45, FadeOut = 0.35,
		})
		playAttackSound(cf.Position, config.Sounds.FullSpinHeavy, {
			Volume = 0.78, Pitch = 0.96, Variation = 0.04, MaxConcurrent = 4,
			MinDistance = 68, MaxDistance = 240, Group = bossSfxGroup,
		})
		playAttackSound(cf.Position, config.Sounds.FullSpinImpact, {
			Volume = 0.72, Pitch = 1.04, Variation = 0.04, MaxConcurrent = 4,
			MinDistance = 72, MaxDistance = 250, Group = bossSfxGroup,
			MaxDuration = 1.95, FadeOut = 0.45,
		})
		playAttackSound(cf.Position, config.Sounds.FullSpinSub, {
			Volume = 0.64, Pitch = 0.92, Variation = 0.03, MaxConcurrent = 4,
			MinDistance = 66, MaxDistance = 235, Group = bossSfxGroup,
		})

		local light = makePointLight(scope, finAt, 18, 4.4, WHITE)
		spr.target(light, 0.92, 6, { Range = 0, Brightness = 0 })

		spawnJaggedBurst(scope, parent, caster, pose, 0.25, 2.8, 13.8, 0.36 / speed, false)
		spawnJaggedBurst(scope, parent, caster, pose, -groundOffset + 0.16, 4.2, 13.5, 0.44 / speed, true)
		spawnCycloneRings(scope, parent, caster, pose, 0.52 / speed)
		spawnBonePetalVolley(scope, parent, cf.Position + Vector3.new(0, 0.2, 0), 28, 4.8, 11.2, 0.46 / speed, 1.05, 0.45)
		emitWillowTextureAccent(cf.Position + Vector3.new(0, 0.25, 0), willowTex.RadialBurst, "WillowRadialBurstTex4", 3.4, 13.0, 2, 0, 0.38 / speed, 0.95)
		emitWillowTextureAccent(cf.Position + Vector3.new(0, 0.25, 0), willowTex.BoneShard, "WillowBoneShardTex4", 0.65, 0.14, 10, 22, 0.44 / speed, 0.65)

		if not preview then
			primitives.CameraImpulse(scope, cf.Position, 0.92, 16, 0.02, 0.28)
		end
	end)

	-- === Fase 6 (F64): Pausa vulnerable (retracción de huesos + anillo sutil de castigo) ===
	schedule(config.VulnerableStartTime / speed, function()
		if not preview and isCasterStopped(caster, startStun, startDisplaced) then return end
		local cf = liveRootCF(caster, pose)
		playAttackSound(cf.Position, config.Sounds.Vulnerable, {
			Volume = 0.30, Pitch = 0.82, Variation = 0.04, MaxConcurrent = 4,
			MinDistance = 48, MaxDistance = 190, Group = bossSfxGroup,
		})
		spawnFlatGroundRing(scope, parent, caster, pose, groundOffset, BONE, 0.72, 0.42, 0.40 / speed, 0.45)
	end)
end

return KimimaroVFX
