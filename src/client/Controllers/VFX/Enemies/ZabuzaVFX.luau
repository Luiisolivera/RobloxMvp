--!strict
-- Efectos visuales (cliente) para el ataque principal de Zabuza (`Zabuza_HeavySpinSlash`).
-- Usa `spr` y `CameraController` (`RbxCameraShaker`) con capas de partículas/beams estilo niebla de Kirigakure.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local spr = require(ReplicatedStorage.ThirdParty.spr)
local camera = require(script.Parent.Parent.Parent.CameraController)
local config = require(ReplicatedStorage.Shared.Configs.ZabuzaConfig)
local profile = require(ReplicatedStorage.Shared.Configs.EnemyAttackVFXConfig).Zabuza

local ZabuzaVFX = {}

local TEX = "rbxasset://textures/particles/"
local WAVE = "explosion01_shockwave_main.dds"
local FLARE = "explosion01_implosion_main.dds"
local SMOKE = "smoke_main.dds"
local SPARK = "sparkles_main.dds"
local UP = Vector3.yAxis

local INK = Color3.fromHex("091824")
local DEEP_WATER = Color3.fromHex("135A8A")
local AZURE = Color3.fromHex("34B6EC")
local DRAGON_SKY = Color3.fromHex("3CC2F2")
local MIST = profile.Primary
local ICE = profile.Accent

-- Texturas custom de agua líquida (subidas desde art/Bosses/Zabuza/VFX/Textures/).
local W_STREAM = config.WaterDragonTextures.Stream
local W_SPLASH = config.WaterDragonTextures.Splash
local W_MIST = config.WaterDragonTextures.Mist
local W_RING = config.WaterDragonTextures.WaveRing

local lastDragonImpactPos: Vector3? = nil
local lastDragonImpactAt = 0

local function playWaterSound(soundId: string, parent: Instance, volume: number, pitch: number): Sound?
	if soundId == "" or not parent.Parent then
		return nil
	end
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = volume
	s.PlaybackSpeed = pitch
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = 160
	s.Parent = parent
	s:Play()
	return s
end

local function makeAnchor(parent: Instance, name: string, position: Vector3): Attachment
	local holder = Instance.new("Part")
	holder.Name = name
	holder.Size = Vector3.one * 0.05
	holder.Transparency = 1
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.CastShadow = false
	holder.Position = position
	holder.Parent = parent
	return Instance.new("Attachment", holder)
end

local function emitBurst(
	at: Attachment,
	name: string,
	texture: string,
	color: ColorSequence,
	size: NumberSequence,
	life: number,
	count: number,
	speed: number,
	brightness: number,
	flat: boolean?
)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Texture = TEX .. texture
	e.Color = color
	e.Size = size
	e.Lifetime = NumberRange.new(life * 0.85, life * 1.15)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.LightInfluence = if brightness > 1 then 0 else 0.35
	e.Brightness = brightness
	e.LightEmission = if brightness > 1 then 0.5 else 0.05
	e.Rotation = NumberRange.new(-180, 180)
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	if flat then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		e.EmissionDirection = Enum.NormalId.Top
	else
		e.SpreadAngle = Vector2.new(85, 85)
		e.Drag = 3.2
	end
	e:SetAttribute("EmitCount", count)
	e.Parent = at
	e:Emit(count)
end

local function makeRibbon(a: Attachment, b: Attachment, width: number, bright: boolean): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.FaceCamera = true
	beam.Segments = 20
	beam.Texture = TEX .. FLARE
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.Color = if bright then ColorSequence.new(ICE, MIST) else ColorSequence.new(INK)
	beam.Width0 = width
	beam.Width1 = width * 0.22
	beam.LightEmission = if bright then 0.6 else 0
	beam.Brightness = if bright then 3.2 else 0.65
	beam.Parent = a
	return beam
end

local function spawnArcSlash(
	parent: Instance,
	center: Vector3,
	forward: Vector3,
	radius: number,
	arcRad: number,
	duration: number,
	heightOffset: number
)
	local a = makeAnchor(parent, "ZabuzaArcA", center + UP * heightOffset)
	local b = makeAnchor(parent, "ZabuzaArcB", center + UP * heightOffset)
	local rim = makeRibbon(a, b, 2.2, false)
	local core = makeRibbon(a, b, 0.95, true)
	local right = forward:Cross(UP).Unit

	local start = os.clock()
	local conn: RBXScriptConnection?
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		local alpha = math.clamp(elapsed / duration, 0, 1)
		if not parent.Parent or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			rim:Destroy()
			core:Destroy()
			return
		end
		local lead = -arcRad * 0.5 + arcRad * alpha
		local trail = lead - arcRad * 0.42
		local pLead = center + (forward * math.cos(lead) + right * math.sin(lead)) * radius + UP * heightOffset
		local pTrail = center + (forward * math.cos(trail) + right * math.sin(trail)) * radius + UP * heightOffset
		a.WorldPosition = pLead
		b.WorldPosition = pTrail
		local fade = NumberSequence.new(alpha * 0.9)
		rim.Transparency = fade
		core.Transparency = fade
	end)
end

local function spawnGroundSlam(parent: Instance, point: Vector3, preview: boolean)
	local at = makeAnchor(parent, "ZabuzaSlamAnchor", point)
	local light = Instance.new("PointLight")
	light.Range = 16
	light.Brightness = 4.2
	light.Color = ICE
	light.Parent = at
	spr.target(light, 0.95, 4, { Range = 0, Brightness = 0 })

	emitBurst(at, "SlamFlash", SPARK, ColorSequence.new(ICE, MIST), NumberSequence.new(7, 0), 0.14, 4, 0.2, 4.8)
	emitBurst(at, "SlamShock", WAVE, ColorSequence.new(MIST, ICE), NumberSequence.new(1.5, config.SlamRadius * 2), 0.34, 2, 0.05, 3.0, true)
	emitBurst(at, "SlamSparks", SPARK, ColorSequence.new(ICE, MIST), NumberSequence.new(1.0, 0), 0.45, 18, 22, 2.5)
	emitBurst(at, "MistCloud", SMOKE, ColorSequence.new(MIST, INK), NumberSequence.new(2.2, 6.2), 0.72, 10, 8, 0.7)

	if not preview then
		camera.ShakeOnce(0.95, 16, 0.02, 0.26, point)
	end
end

local function spawnDiagonalSlash(parent: Instance, center: Vector3, forward: Vector3, radius: number, duration: number)
	local a = makeAnchor(parent, "ZabuzaDiagA", center + UP * 3.5)
	local b = makeAnchor(parent, "ZabuzaDiagB", center + UP * 3.5)
	local rim = makeRibbon(a, b, 2.5, false)
	local core = makeRibbon(a, b, 1.05, true)
	local right = forward:Cross(UP).Unit
	local pStart = center + forward * (radius * 0.65) + right * (radius * 0.65) + UP * 6.8
	local pEnd = center + forward * (radius * 0.72) - right * (radius * 0.72) + UP * 1.4

	local start = os.clock()
	local conn: RBXScriptConnection?
	conn = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - start) / duration, 0, 1)
		if not parent.Parent or alpha >= 1 then
			if conn then
				conn:Disconnect()
			end
			rim:Destroy()
			core:Destroy()
			return
		end
		local tailAlpha = math.max(0, alpha - 0.55)
		a.WorldPosition = pStart:Lerp(pEnd, alpha)
		b.WorldPosition = pStart:Lerp(pEnd, tailAlpha)
		local fade = NumberSequence.new(alpha * 0.88)
		rim.Transparency = fade
		core.Transparency = fade
	end)
end

local function spawnSilentReappear(parent: Instance, ground: Vector3, forward: Vector3, preview: boolean)
	-- Nube densa de niebla y anillo de alerta al reaparecer detrás (0.3 s para reaccionar).
	local at = makeAnchor(parent, "ZabuzaReappearMist", ground + UP * 0.25)
	emitBurst(at, "ReappearCloud", SMOKE, ColorSequence.new(MIST, INK), NumberSequence.new(2.8, 7.2), 0.62, 12, 7.5, 0.75)
	emitBurst(at, "AlertRing", WAVE, ColorSequence.new(ICE, MIST), NumberSequence.new(config.SilentSlashRadius * 1.65), config.SilentSlashTime - config.SilentReappearTime, 1, 0.02, 2.8, true)

	local flashLight = Instance.new("PointLight")
	flashLight.Range = 14
	flashLight.Brightness = 3.6
	flashLight.Color = ICE
	flashLight.Parent = at
	spr.target(flashLight, 0.95, 5, { Range = 0, Brightness = 0 })

	local slashDelay = math.max(0.05, config.SilentSlashTime - config.SilentReappearTime - 0.04)
	task.delay(slashDelay, function()
		if not parent.Parent then
			return
		end
		spawnDiagonalSlash(parent, ground, forward, config.SilentSlashRadius * 0.9, 0.19)
		local hitAt = makeAnchor(parent, "ZabuzaSilentHit", ground + forward * 4.0 + UP * 3.1)
		emitBurst(hitAt, "SilentFlash", SPARK, ColorSequence.new(ICE, MIST), NumberSequence.new(6.2, 0), 0.13, 4, 0.2, 5.0)
		emitBurst(hitAt, "SilentSparks", SPARK, ColorSequence.new(ICE, MIST), NumberSequence.new(0.95, 0), 0.36, 16, 26, 2.8)
		if not preview then
			camera.ShakeOnce(0.85, 18, 0.015, 0.22, hitAt.WorldPosition)
		end
	end)
end

local function spawnWaterPrisonSphere(parent: Instance, center: Vector3, duration: number, preview: boolean)
	local radius = config.WaterPrisonSphereRadius
	local sphere = Instance.new("Part")
	sphere.Name = "ZabuzaWaterPrisonSphere"
	sphere.Shape = Enum.PartType.Ball
	sphere.Material = Enum.Material.Glass
	sphere.Color = Color3.fromHex("3BA7D6")
	sphere.Transparency = 0.42
	sphere.Anchored = true
	sphere.CanCollide = false
	sphere.CanQuery = false
	sphere.CanTouch = false
	sphere.CastShadow = false
	sphere.Size = Vector3.one * 0.8
	sphere.Position = center
	sphere.Parent = parent
	spr.target(sphere, 0.72, 6.5, { Size = Vector3.one * (radius * 2) })

	local core = Instance.new("Part")
	core.Name = "ZabuzaWaterPrisonCore"
	core.Shape = Enum.PartType.Ball
	core.Material = Enum.Material.ForceField
	core.Color = ICE
	core.Transparency = 0.65
	core.Anchored = true
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.CastShadow = false
	core.Size = Vector3.one * 0.8
	core.Position = center
	core.Parent = parent
	spr.target(core, 0.76, 6.0, { Size = Vector3.one * (radius * 2.08) })

	local at = makeAnchor(parent, "ZabuzaPrisonFX", center)
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 3.2
	light.Color = MIST
	light.Parent = at
	emitBurst(at, "TrapWave", WAVE, ColorSequence.new(ICE, MIST), NumberSequence.new(1.2, radius * 2.4), 0.36, 2, 0.04, 2.8, true)

	local swirl = Instance.new("ParticleEmitter")
	swirl.Name = "PrisonBubbles"
	swirl.Texture = TEX .. SPARK
	swirl.Color = ColorSequence.new(ICE, MIST)
	swirl.Size = NumberSequence.new(0.45, 0.1)
	swirl.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.8, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	swirl.Lifetime = NumberRange.new(0.6, 1.0)
	swirl.Speed = NumberRange.new(1.5, 4.0)
	swirl.Rate = 18
	swirl.SpreadAngle = Vector2.new(180, 180)
	swirl.LightEmission = 0.5
	swirl.Brightness = 2.0
	swirl.Parent = at

	-- Aviso legible en cooperativo para liberar al aliado aturdiendo a Zabuza.
	local alertGui = Instance.new("BillboardGui")
	alertGui.Name = "WaterPrisonAlert"
	alertGui.Adornee = sphere
	alertGui.Size = UDim2.fromOffset(250, 38)
	alertGui.StudsOffset = Vector3.new(0, radius + 1.9, 0)
	alertGui.AlwaysOnTop = true
	alertGui.MaxDistance = 95
	alertGui.Parent = sphere

	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromScale(1, 1)
	badge.BackgroundColor3 = INK
	badge.BackgroundTransparency = 0.2
	badge.BorderSizePixel = 0
	badge.Parent = alertGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = badge

	local stroke = Instance.new("UIStroke")
	stroke.Color = ICE
	stroke.Thickness = 1.6
	stroke.Transparency = 0.2
	stroke.Parent = badge

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.Text = "¡PRISIÓN DE AGUA! — Aturde a Zabuza"
	label.TextColor3 = Color3.fromRGB(220, 248, 255)
	label.TextScaled = true
	label.Parent = badge

	local textPad = Instance.new("UIPadding")
	textPad.PaddingLeft = UDim.new(0, 8)
	textPad.PaddingRight = UDim.new(0, 8)
	textPad.PaddingTop = UDim.new(0, 4)
	textPad.PaddingBottom = UDim.new(0, 4)
	textPad.Parent = label

	local start = os.clock()
	local conn: RBXScriptConnection?
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		if not sphere.Parent or not parent.Parent or elapsed >= duration then
			if conn then
				conn:Disconnect()
			end
			swirl.Enabled = false
			if alertGui.Parent then
				alertGui:Destroy()
			end
			if sphere.Parent then
				spr.target(sphere, 0.9, 10, { Size = Vector3.one * 0.2, Transparency = 1 })
			end
			if core.Parent then
				spr.target(core, 0.9, 10, { Size = Vector3.one * 0.2, Transparency = 1 })
			end
			spr.target(light, 0.95, 8, { Range = 0, Brightness = 0 })
			return
		end
		local spin = elapsed * 2.4
		core.CFrame = CFrame.new(center) * CFrame.Angles(spin * 0.35, spin, 0)
	end)

	if not preview then
		camera.ShakeOnce(0.55, 11, 0.02, 0.2, center)
	end
end

local function spawnWaterPrisonRelease(parent: Instance, center: Vector3, preview: boolean)
	local at = makeAnchor(parent, "ZabuzaPrisonBurst", center)
	local light = Instance.new("PointLight")
	light.Range = 15
	light.Brightness = 3.0
	light.Color = ICE
	light.Parent = at
	spr.target(light, 0.95, 6, { Range = 0, Brightness = 0 })

	emitBurst(at, "BurstWave", WAVE, ColorSequence.new(ICE, MIST), NumberSequence.new(2.0, config.WaterPrisonSphereRadius * 3.0), 0.34, 2, 0.04, 2.8, true)
	emitBurst(at, "BurstDrops", SPARK, ColorSequence.new(ICE, MIST), NumberSequence.new(0.85, 0), 0.45, 20, 22, 2.4)
	emitBurst(at, "BurstMist", SMOKE, ColorSequence.new(MIST, INK), NumberSequence.new(2.4, 7.0), 0.65, 12, 10, 0.72)

	if not preview then
		camera.ShakeOnce(0.45, 13, 0.015, 0.16, center)
	end
end

-- === Dragón de Agua 3D articulado (Suiryūdan no Jutsu) ===

type DragonSegmentSpec = {
	Name: string,
	SpineDist: number,
	XOffset: number,
	YOffset: number,
	Size: Vector3,
	MeshId: string,
	TextureId: string,
}

type DragonSegmentInst = {
	part: MeshPart,
	spec: DragonSegmentSpec,
}

local function emitCustomWater(
	at: Attachment,
	name: string,
	textureId: string,
	color: ColorSequence,
	size: NumberSequence,
	life: number,
	count: number,
	speed: number,
	brightness: number,
	flat: boolean?,
	gravityY: number?,
	zOffset: number?
)
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Enabled = false
	e.Texture = textureId
	e.Color = color
	e.Size = size
	e.Lifetime = NumberRange.new(life * 0.85, life * 1.15)
	e.Speed = NumberRange.new(speed * 0.55, speed)
	e.LightInfluence = if brightness > 1.2 then 0 else 0.4
	e.Brightness = brightness
	e.LightEmission = if brightness > 1.2 then 0.55 else 0.05
	e.Rotation = NumberRange.new(-180, 180)
	e.RotSpeed = NumberRange.new(-95, 95)
	e.ZOffset = zOffset or 0
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.68, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	if flat then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		e.EmissionDirection = Enum.NormalId.Top
	else
		e.SpreadAngle = Vector2.new(75, 75)
		if gravityY then
			e.EmissionDirection = Enum.NormalId.Top
			e.Acceleration = Vector3.new(0, gravityY, 0)
		else
			e.Drag = 2.8
		end
	end
	e:SetAttribute("EmitCount", count)
	e.Parent = at
	e:Emit(count)
end

local function normalizeDragonMeshPart(mp: MeshPart)
	mp.Anchored = true
	mp.CanCollide = false
	mp.CanQuery = false
	mp.CanTouch = false
	mp.CastShadow = false
	mp.Color = DRAGON_SKY
	mp.Material = Enum.Material.SmoothPlastic
	mp.Reflectance = 0.16
	mp.Transparency = 1
end

-- Caché local de mallas válidas del dragón para evitar escalado corrupto si el asset no trae InitialSize.
local cachedDragonMeshes: { [string]: MeshPart } = {}

local function cloneWaterDragonModel(parent: Instance, scale: number): ({ DragonSegmentInst }, Highlight)
	local segs: { DragonSegmentInst } = {}
	local gallery = ReplicatedStorage:FindFirstChild("GalleryModels")
	local template = if gallery then gallery:FindFirstChild("ZabuzaWaterDragon") else nil

	local bodyModel = Instance.new("Model")
	bodyModel.Name = "WaterDragonBody"
	bodyModel.Parent = parent

	local glow = Instance.new("Highlight")
	glow.Name = "DragonCelesteGlow"
	glow.Adornee = bodyModel
	glow.FillColor = Color3.fromHex("4CC8F5")
	glow.FillTransparency = 0.84
	glow.OutlineColor = Color3.fromHex("B8F3FF")
	glow.OutlineTransparency = 0.42
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.Parent = bodyModel

	for _, spec in config.WaterDragonSegments :: { DragonSegmentSpec } do
		local mp: MeshPart? = nil
		if template then
			local found = template:FindFirstChild(spec.Name, true)
			if found and found:IsA("MeshPart") and found.MeshSize.Magnitude > 1e-3 then
				mp = found:Clone()
			end
		end
		if not mp then
			local cached = cachedDragonMeshes[spec.Name]
			if cached then
				mp = cached:Clone()
			else
				local ok, created = pcall(function()
					local mesh = AssetService:CreateMeshPartAsync(Content.fromUri(spec.MeshId), {
						RenderFidelity = Enum.RenderFidelity.Precise,
					})
					mesh.Size = spec.Size
					mesh.Name = spec.Name
					return mesh
				end)
				if ok and created then
					cachedDragonMeshes[spec.Name] = created
					mp = created:Clone()
				end
			end
		end
		if mp then
			normalizeDragonMeshPart(mp)
			-- Escala estrictamente uniforme (1:1:1) para conservar intactas las uniones esculpidas.
			mp.Size = spec.Size * scale
			mp.Parent = bodyModel
			table.insert(segs, { part = mp, spec = spec })
		end
	end
	return segs, glow
end

local function makeWaterStreamBeam(a: Attachment, b: Attachment, width0: number, width1: number, color: ColorSequence, brightness: number, speed: number, curve: number, alpha: number, zOff: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = a
	beam.Attachment1 = b
	beam.FaceCamera = true
	beam.Segments = 16
	beam.Texture = W_STREAM
	beam.TextureMode = Enum.TextureMode.Wrap
	beam.TextureLength = 1.6
	beam.TextureSpeed = speed
	beam.Color = color
	beam.Width0 = width0
	beam.Width1 = width1
	beam.LightEmission = 0.45
	beam.LightInfluence = 0.1
	beam.Brightness = brightness
	beam.CurveSize0 = curve
	beam.CurveSize1 = -curve
	beam.ZOffset = zOff
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, math.min(1, alpha + 0.15)),
		NumberSequenceKeypoint.new(0.5, alpha),
		NumberSequenceKeypoint.new(1, math.min(1, alpha + 0.3)),
	})
	beam.Parent = a
	return beam
end

local function makeWaterTrail(parent: BasePart, offsetA: Vector3, offsetB: Vector3, lifetime: number, brightness: number): Trail
	local a0 = Instance.new("Attachment", parent)
	a0.Position = offsetA
	local a1 = Instance.new("Attachment", parent)
	a1.Position = offsetB
	local tr = Instance.new("Trail")
	tr.Attachment0 = a0
	tr.Attachment1 = a1
	tr.Texture = W_STREAM
	tr.TextureMode = Enum.TextureMode.Stretch
	tr.Lifetime = lifetime
	tr.MinLength = 0.25
	tr.FaceCamera = true
	tr.Color = ColorSequence.new(ICE, AZURE)
	tr.LightEmission = 0.5
	tr.Brightness = brightness
	tr.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.0),
		NumberSequenceKeypoint.new(1, 0.0),
	})
	tr.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 1),
	})
	tr.Parent = parent
	return tr
end

local function spawnWaterDragonImpact(parent: Instance, point: Vector3, preview: boolean)
	-- Evitar doble explosión cuando el impacto del servidor llega junto con el final local.
	local now = os.clock()
	if lastDragonImpactPos and (now - lastDragonImpactAt) < 0.55 and (point - lastDragonImpactPos).Magnitude < 14 then
		return
	end
	lastDragonImpactPos = point
	lastDragonImpactAt = now

	local at = makeAnchor(parent, "ZabuzaDragonImpact", point + UP * 0.45)
	local light = Instance.new("PointLight")
	light.Range = 28
	light.Brightness = 4.6
	light.Color = ICE
	light.Parent = at
	spr.target(light, 0.9, 4.2, { Range = 0, Brightness = 0 })

	-- Flash de salpicadura y doble anillo de ola custom en el piso
	emitCustomWater(at, "DragonFlashSplash", W_SPLASH, ColorSequence.new(ICE, MIST), NumberSequence.new(4.2, 20.0), 0.30, 6, 5.0, 3.8, false, nil, 1)
	emitCustomWater(at, "DragonWaveDeep", W_RING, ColorSequence.new(DEEP_WATER, AZURE), NumberSequence.new(3.2, config.WaterDragonEndBlastRadius * 2.7), 0.48, 2, 0.04, 1.9, true, nil, -1)
	task.delay(0.05, function()
		if parent.Parent then
			emitCustomWater(at, "DragonWaveIce", W_RING, ColorSequence.new(ICE, MIST), NumberSequence.new(2.2, config.WaterDragonEndBlastRadius * 2.3), 0.42, 2, 0.04, 3.2, true, nil, 0)
		end
	end)

	-- Respaldo oscuro + columna de rocío marino (volumen real en cámara isométrica)
	emitCustomWater(at, "DragonInkMist", W_MIST, ColorSequence.new(INK, DEEP_WATER), NumberSequence.new(4.2, 11.5), 0.78, 10, 12, 0.45, false, nil, -2)
	emitCustomWater(at, "DragonMistColumn", W_MIST, ColorSequence.new(MIST, DEEP_WATER), NumberSequence.new(3.6, 10.2), 0.88, 16, 15, 0.85, false, nil, 0)
	-- Erupción vertical de lenguas de agua y gotas con gravedad
	emitCustomWater(at, "DragonSprayUp", W_SPLASH, ColorSequence.new(ICE, AZURE), NumberSequence.new(2.6, 7.2), 0.65, 18, 28, 2.5, false, -38, 1)

	playWaterSound(config.WaterDragonSounds.Impact, at, 0.9, 1.0)
	if not preview then
		camera.ShakeOnce(1.05, 18, 0.02, 0.34, point)
	end
end

local function spawnWaterDragonProjectile(
	parent: Instance,
	ground: Vector3,
	forward: Vector3,
	maxDist: number,
	preview: boolean
)
	local right = forward:Cross(UP).Unit
	local speed = config.WaterDragonSpeed
	local scale = config.WaterDragonScale or 2.25
	local duration = maxDist / speed

	local segments, dragonGlow = cloneWaterDragonModel(parent, scale)
	local headSeg = segments[1]
	local midSeg = segments[4] or segments[math.min(#segments, 2)]
	local tailSeg = segments[#segments]

	local activeEmitters: { ParticleEmitter } = {}
	local activeTrails: { Trail } = {}
	local activeBeams: { Beam } = {}
	local headLight: PointLight? = nil
	local surgeSound: Sound? = nil

	if headSeg then
		local hp = headSeg.part
		local mouthAt = Instance.new("Attachment", hp)
		mouthAt.Position = Vector3.new(0, -0.5 * scale, -2.8 * scale)
		local light = Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 0.75
		light.Color = Color3.fromHex("5ED6FF")
		light.Parent = mouthAt
		headLight = light

		-- Espuma orgánica continua saliendo de las fauces
		local mouthFoam = Instance.new("ParticleEmitter")
		mouthFoam.Name = "DragonMouthSplash"
		mouthFoam.Texture = W_SPLASH
		mouthFoam.Color = ColorSequence.new(ICE, MIST)
		mouthFoam.Size = NumberSequence.new(0.7 * scale, 2.0 * scale)
		mouthFoam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
		mouthFoam.Lifetime = NumberRange.new(0.24, 0.42)
		mouthFoam.Speed = NumberRange.new(4.5, 11.5)
		mouthFoam.Rate = 12
		mouthFoam.SpreadAngle = Vector2.new(42, 42)
		mouthFoam.LightEmission = 0.2
		mouthFoam.Brightness = 1.15
		mouthFoam.Parent = mouthAt
		table.insert(activeEmitters, mouthFoam)

		-- Bigotes de agua finos con Trail
		table.insert(activeTrails, makeWaterTrail(hp, Vector3.new(-1.35 * scale, -0.1 * scale, -2.2 * scale), Vector3.new(-1.35 * scale, -0.5 * scale, -2.2 * scale), 0.42, 2.2))
		table.insert(activeTrails, makeWaterTrail(hp, Vector3.new(1.35 * scale, -0.1 * scale, -2.2 * scale), Vector3.new(1.35 * scale, -0.5 * scale, -2.2 * scale), 0.42, 2.2))
		surgeSound = playWaterSound(config.WaterDragonSounds.Surge, mouthAt, 0.8, 1.0)
	end

	-- Espuma en lomo/aletas y rocío húmedo en el cuerpo y cola
	for _, seg in segments do
		local name = seg.spec.Name
		if name == "body_front" or name == "body_back" then
			local at = Instance.new("Attachment", seg.part)
			at.Position = Vector3.new(0, seg.spec.Size.Y * scale * 0.32, 0)
			local spray = Instance.new("ParticleEmitter")
			spray.Name = "DragonFinSplash"
			spray.Texture = W_SPLASH
			spray.Color = ColorSequence.new(ICE, DRAGON_SKY)
			spray.Size = NumberSequence.new(1.2 * scale, 3.0 * scale)
			spray.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.25),
				NumberSequenceKeypoint.new(1, 1),
			})
			spray.Lifetime = NumberRange.new(0.28, 0.46)
			spray.Speed = NumberRange.new(4, 11)
			spray.Rate = 18
			spray.SpreadAngle = Vector2.new(58, 58)
			spray.Acceleration = Vector3.new(0, -24, 0)
			spray.LightEmission = 0.4
			spray.Brightness = 2.0
			spray.Parent = at
			table.insert(activeEmitters, spray)
		elseif name == "body_mid" or name == "tail" then
			local at = Instance.new("Attachment", seg.part)
			local mist = Instance.new("ParticleEmitter")
			mist.Name = "DragonBodyMist"
			mist.Texture = W_MIST
			mist.Color = ColorSequence.new(MIST, DEEP_WATER)
			mist.Size = NumberSequence.new(2.2 * scale, 5.4 * scale)
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Lifetime = NumberRange.new(0.32, 0.56)
			mist.Speed = NumberRange.new(2.0, 5.5)
			mist.Rate = 14
			mist.SpreadAngle = Vector2.new(60, 60)
			mist.LightInfluence = 0.4
			mist.Brightness = 0.85
			mist.Parent = at
			table.insert(activeEmitters, mist)
		end
	end

	if tailSeg then
		table.insert(activeTrails, makeWaterTrail(tailSeg.part, Vector3.new(0, 1.3 * scale, 2.2 * scale), Vector3.new(0, -1.3 * scale, 2.2 * scale), 0.50, 2.0))
	end

	-- 2 Beams suaves envolventes (W_STREAM) enlazando cabeza -> centro -> cola sin tapar las escamas 3D
	if headSeg and midSeg and tailSeg then
		local aHead = Instance.new("Attachment", headSeg.part)
		aHead.Position = Vector3.new(0, 0.2 * scale, 1.2 * scale)
		local aMid = Instance.new("Attachment", midSeg.part)
		local aTail = Instance.new("Attachment", tailSeg.part)
		aTail.Position = Vector3.new(0, 0, -0.5 * scale)
		table.insert(activeBeams, makeWaterStreamBeam(aHead, aMid, 5.8, 6.6, ColorSequence.new(ICE, DRAGON_SKY), 2.1, 3.8, 1.4, 0.62, -1))
		table.insert(activeBeams, makeWaterStreamBeam(aMid, aTail, 6.0, 3.4, ColorSequence.new(ICE, DRAGON_SKY), 1.9, 4.2, -1.2, 0.62, -1))
	end

	local function evalMasterPath(s: number, elapsed: number): Vector3
		local clamped = math.max(0, s)
		local taper = math.clamp(clamped / 5.0, 0, 1) * math.clamp((maxDist + 2 - clamped) / 6.0, 0.25, 1)
		-- Altura base elevada y serpenteo amplio para que la cabeza guíe el nado sin tocar el suelo.
		local climb = math.clamp(clamped / 8.0, 0, 1)
		local height = 9.6 + climb * 1.4 + math.sin(clamped * 0.12 - elapsed * 8.5) * 1.0 * taper
		local sway = math.sin(clamped * 0.11 - elapsed * 9.5) * 2.6 * taper
		return ground + forward * clamped + right * sway + UP * height
	end

	-- Vectores exactos entre segmentos esculpidos para articular por Forward Kinematics sin abrir grietas.
	local jointSteps: { Vector3 } = {}
	for i = 2, #segments do
		local prevSpec = segments[i - 1].spec
		local curSpec = segments[i].spec
		jointSteps[i] = Vector3.new(
			(curSpec.XOffset - prevSpec.XOffset) * scale,
			(curSpec.YOffset - prevSpec.YOffset) * scale,
			(curSpec.SpineDist - prevSpec.SpineDist) * scale
		)
	end
	local yawAmps = { 0, 0.19, 0.26, 0.31, 0.30, 0.36 }
	local pitchAmps = { 0, 0.07, 0.09, 0.10, 0.11, 0.12 }
	local rollAmps = { 0, 0.06, 0.09, 0.11, 0.13, 0.16 }

	local start = os.clock()
	local nextWakeDist = 4.5
	local conn: RBXScriptConnection?
	conn = RunService.RenderStepped:Connect(function()
		local elapsed = os.clock() - start
		if not parent.Parent or elapsed >= duration then
			if conn then
				conn:Disconnect()
			end
			for _, e in activeEmitters do
				e.Enabled = false
			end
			for _, tr in activeTrails do
				tr.Enabled = false
			end
			if surgeSound then
				spr.target(surgeSound, 0.95, 6, { Volume = 0 })
			end
			if headLight then
				spr.target(headLight, 0.95, 7, { Range = 0, Brightness = 0 })
			end
			for _, seg in segments do
				spr.target(seg.part, 0.95, 9, { Transparency = 1 })
			end
			spr.target(dragonGlow, 0.95, 9, { FillTransparency = 1, OutlineTransparency = 1 })
			local fadeSeq = NumberSequence.new(1)
			task.delay(0.14, function()
				for _, bm in activeBeams do
					if bm.Parent then
						bm.Transparency = fadeSeq
					end
				end
			end)
			local endPoint = ground + forward * maxDist
			if preview then
				spawnWaterDragonImpact(parent, endPoint, true)
			else
				task.delay(0.15, function()
					if parent.Parent then
						spawnWaterDragonImpact(parent, endPoint, false)
					end
				end)
			end
			return
		end

		local headDist = math.min(maxDist, elapsed * speed)

		-- Espina articulada FK pivoteada exactamente en la unión entre segmentos consecutivos (cero grietas).
		if #segments > 0 then
			local weaveScale = math.clamp(headDist / 6.0, 0, 1)
			local masterPos = evalMasterPath(headDist, elapsed)
			local masterAhead = evalMasterPath(headDist + 4.0, elapsed)
			local masterDir = masterAhead - masterPos
			local masterCF = if masterDir.Magnitude > 1e-3
				then CFrame.lookAt(masterPos, masterAhead)
				else CFrame.lookAlong(masterPos, forward)
			local masterRoll = math.cos(headDist * 0.11 - elapsed * 9.5) * 0.22 * weaveScale
			local headBaseCF = masterCF * CFrame.Angles(0, 0, masterRoll) * CFrame.new(
				segments[1].spec.XOffset * scale,
				segments[1].spec.YOffset * scale,
				0
			)

			local prevCF = headBaseCF
			for i, seg in segments do
				local curCF: CFrame
				if i == 1 then
					curCF = headBaseCF
				else
					local phase = elapsed * 11.5 - (i - 1) * 1.15
					local jointYaw = math.sin(phase) * (yawAmps[i] or 0.30) * weaveScale
					local jointPitch = math.cos(phase * 0.85 + 0.4) * (pitchAmps[i] or 0.14) * weaveScale
					local jointRoll = math.sin(phase - 0.5) * (rollAmps[i] or 0.13) * weaveScale
					local halfStep = jointSteps[i] * 0.5
					curCF = prevCF
						* CFrame.new(halfStep)
						* CFrame.Angles(jointPitch, jointYaw, jointRoll)
						* CFrame.new(halfStep)
				end
				seg.part.CFrame = curCF
				local proj = (curCF.Position - ground):Dot(forward)
				if proj < -4.0 then
					seg.part.Transparency = 1
				else
					local emerge = math.clamp((proj + 4.0) / 6.5, 0, 1)
					seg.part.Transparency = 1 - emerge * 0.94
				end
				prevCF = curCF
			end
		end

		-- Estela en el suelo cada 4.5 studs durante todo el recorrido
		if headDist >= nextWakeDist then
			nextWakeDist += 4.5
			local wakeAt = makeAnchor(parent, "DragonWake", ground + forward * headDist + UP * 0.22)
			emitCustomWater(wakeAt, "WakeRing", W_RING, ColorSequence.new(AZURE, MIST), NumberSequence.new(2.6, 11.5), 0.42, 1, 0.04, 2.2, true, nil, -1)
			emitCustomWater(wakeAt, "WakeMist", W_MIST, ColorSequence.new(MIST, INK), NumberSequence.new(2.8, 7.2), 0.54, 7, 9.0, 0.72, false, nil, 0)
			emitCustomWater(wakeAt, "WakeDrops", W_SPLASH, ColorSequence.new(ICE, AZURE), NumberSequence.new(1.5, 3.2), 0.46, 8, 18, 2.2, false, -30, 1)
		end
	end)
end

local function spawnTelegraphLane(parent: Instance, ground: Vector3, forward: Vector3, length: number, duration: number)
	local a = makeAnchor(parent, "DragonLaneA", ground + UP * 0.18)
	local b = makeAnchor(parent, "DragonLaneB", ground + forward * length + UP * 0.18)
	local lane = Instance.new("Beam")
	lane.Attachment0 = a
	lane.Attachment1 = b
	lane.FaceCamera = false
	lane.Segments = 10
	lane.Texture = W_STREAM
	lane.TextureMode = Enum.TextureMode.Wrap
	lane.TextureLength = 10
	lane.TextureSpeed = 3.2
	lane.Color = ColorSequence.new(AZURE, ICE)
	lane.Width0 = 6.8
	lane.Width1 = 7.6
	lane.LightEmission = 0.55
	lane.Brightness = 2.0
	lane.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.62),
		NumberSequenceKeypoint.new(0.85, 0.55),
		NumberSequenceKeypoint.new(1, 0.85),
	})
	lane.Parent = a
	task.delay(duration, function()
		if lane.Parent then
			lane:Destroy()
		end
	end)
end

function ZabuzaVFX.Play(
	parent: Instance,
	pose: CFrame,
	target: Vector3,
	landed: boolean,
	preview: boolean,
	variant: (boolean | string)?,
	caster: Model?
)
	local rawForward = Vector3.new(target.X - pose.Position.X, 0, target.Z - pose.Position.Z)
	local forward = if rawForward.Magnitude > 0.1 then rawForward.Unit else Vector3.new(pose.LookVector.X, 0, pose.LookVector.Z).Unit
	local groundY = pose.Position.Y - 2.9
	if caster then
		local bounds, size = caster:GetBoundingBox()
		groundY = bounds.Position.Y - size.Y * 0.5
	end
	local ground = Vector3.new(pose.Position.X, groundY, pose.Position.Z)

	if variant == "KirigakureMist" then
		-- Fase 2: explosión radial de niebla + 6 bancos bajos sostenidos (~35 studs) + anillo de chakra.
		local centerAt = makeAnchor(parent, "ZabuzaKirigakureCore", ground + UP * 0.35)
		local light = Instance.new("PointLight")
		light.Range = 36
		light.Brightness = 4.0
		light.Color = ICE
		light.Parent = centerAt
		spr.target(light, 0.92, 2.2, { Range = 0, Brightness = 0 })

		emitBurst(centerAt, "KiriRing", WAVE, ColorSequence.new(ICE, MIST), NumberSequence.new(2.5, 36.0), 0.65, 2, 0.04, 3.0, true)
		emitBurst(centerAt, "KiriBurst", SMOKE, ColorSequence.new(MIST, INK), NumberSequence.new(4.5, 13.0), 1.35, 20, 22, 0.72)
		emitBurst(centerAt, "KiriSparks", SPARK, ColorSequence.new(ICE, AZURE), NumberSequence.new(1.1, 0), 0.55, 22, 28, 2.8)

		local bankEmitters: { ParticleEmitter } = {}
		local bankCount = 6
		for i = 1, bankCount do
			local angle = (i / bankCount) * math.pi * 2
			local pos = ground + Vector3.new(math.cos(angle) * 14.5, 0.7, math.sin(angle) * 14.5)
			local bankAt = makeAnchor(parent, "KiriMistBank" .. i, pos)
			local mist = Instance.new("ParticleEmitter")
			mist.Name = "MistBank"
			mist.Texture = TEX .. SMOKE
			mist.Color = ColorSequence.new(MIST, INK)
			mist.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 6.0),
				NumberSequenceKeypoint.new(0.5, 12.5),
				NumberSequenceKeypoint.new(1, 15.0),
			})
			mist.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.25, 0.52),
				NumberSequenceKeypoint.new(0.75, 0.58),
				NumberSequenceKeypoint.new(1, 1),
			})
			mist.Lifetime = NumberRange.new(1.4, 2.0)
			mist.Speed = NumberRange.new(1.8, 4.8)
			mist.Rate = 18
			mist.SpreadAngle = Vector2.new(180, 35)
			mist.Rotation = NumberRange.new(-180, 180)
			mist.RotSpeed = NumberRange.new(-28, 28)
			mist.LightInfluence = 0.55
			mist.Brightness = 0.75
			mist.Parent = bankAt
			table.insert(bankEmitters, mist)
		end

		task.delay(5.5, function()
			for _, e in bankEmitters do
				if e.Parent then
					e.Enabled = false
				end
			end
		end)

		if not preview then
			camera.ShakeOnce(0.65, 14, 0.04, 0.45, ground)
		end
		return
	end

	if variant == "ZabuzaDeath" then
		-- Disolución de Zabuza en la niebla de Kirigakure.
		local at = makeAnchor(parent, "ZabuzaDeathMist", ground + UP * 1.4)
		local light = Instance.new("PointLight")
		light.Range = 26
		light.Brightness = 4.2
		light.Color = ICE
		light.Parent = at
		spr.target(light, 0.9, 3.2, { Range = 0, Brightness = 0 })

		emitBurst(at, "DeathRing", WAVE, ColorSequence.new(ICE, MIST), NumberSequence.new(2.0, 26.0), 0.52, 2, 0.04, 3.2, true)
		emitBurst(at, "DeathCloud", SMOKE, ColorSequence.new(MIST, INK), NumberSequence.new(3.8, 12.5), 1.25, 22, 16, 0.72)
		emitBurst(at, "DeathDrops", SPARK, ColorSequence.new(ICE, AZURE), NumberSequence.new(1.1, 0), 0.65, 26, 28, 3.0)

		if not preview then
			camera.ShakeOnce(0.85, 14, 0.03, 0.32, ground)
		end
		return
	end

	if variant == "WaterDragonImpact" then
		spawnWaterDragonImpact(parent, target, preview)
		return
	end

	if variant == "WaterDragon" then
		if caster then
			caster:SetAttribute("ZabuzaAttackVariant", "WaterDragon")
			caster:SetAttribute("ZabuzaSilent", false)
			caster:SetAttribute("ZabuzaPrisonReleaseAt", nil)
			caster:SetAttribute("ZabuzaCast", os.clock())
		end
		local travelDist = config.WaterDragonRange
		local right = forward:Cross(UP).Unit

		-- Beat 1 (0.00 - 0.58 s): sellos de chakra + carril de telegrafía en el suelo
		spawnTelegraphLane(parent, ground, forward, travelDist, config.WaterDragonLaunchTime)
		local feetAt = makeAnchor(parent, "DragonSealFeet", ground + UP * 0.22)
		emitCustomWater(feetAt, "SealRing0", W_RING, ColorSequence.new(DEEP_WATER, MIST), NumberSequence.new(2.2, 9.5), 0.44, 1, 0.02, 2.2, true, nil, -1)
		emitCustomWater(feetAt, "SealMist", W_MIST, ColorSequence.new(MIST, INK), NumberSequence.new(2.0, 5.8), 0.72, 10, 6.0, 0.72, false, nil, 0)

		task.delay(config.WaterDragonSeal1Time, function()
			if not parent.Parent then
				return
			end
			local s1 = makeAnchor(parent, "DragonSeal1", ground + forward * 1.4 + UP * 3.9)
			emitCustomWater(s1, "Seal1Splash", W_SPLASH, ColorSequence.new(ICE, MIST), NumberSequence.new(1.8, 4.2), 0.26, 6, 8, 2.8, false, nil, 1)
		end)
		task.delay(config.WaterDragonSeal2Time, function()
			if not parent.Parent then
				return
			end
			local s2 = makeAnchor(parent, "DragonSeal2", ground + forward * 1.4 + UP * 3.9)
			emitCustomWater(s2, "Seal2Splash", W_SPLASH, ColorSequence.new(ICE, AZURE), NumberSequence.new(2.2, 5.0), 0.28, 8, 10, 3.2, false, nil, 1)
			emitCustomWater(feetAt, "SealRing2", W_RING, ColorSequence.new(AZURE, ICE), NumberSequence.new(2.6, 11.8), 0.46, 1, 0.02, 2.8, true, nil, 0)
		end)

		-- Beat 2 (0.60 s): brazo derecho atrás -> vórtice espiral y columna de agua
		task.delay(config.WaterDragonChargeTime, function()
			if not parent.Parent then
				return
			end
			local chargeAt = makeAnchor(parent, "DragonChargeArm", ground - forward * 1.6 + right * 2.1 + UP * 4.0)
			playWaterSound(config.WaterDragonSounds.Charge, chargeAt, 0.85, 1.0)
			emitCustomWater(chargeAt, "ChargeWave", W_RING, ColorSequence.new(AZURE, ICE), NumberSequence.new(7.2, 0.9), 0.30, 2, 0.04, 3.0, false, nil, 1)
			emitCustomWater(chargeAt, "ChargeSplash", W_SPLASH, ColorSequence.new(ICE, MIST), NumberSequence.new(1.6, 3.6), 0.32, 10, 11, 2.8, false, nil, 1)
			local colAt = makeAnchor(parent, "DragonChargeCol", ground + UP * 0.3)
			emitCustomWater(colAt, "ChargeMist", W_MIST, ColorSequence.new(MIST, INK), NumberSequence.new(2.6, 7.6), 0.50, 12, 13, 0.78, false, nil, 0)
		end)

		-- Beat 3 (0.90 s): disparo frontal explosivo + Dragón de Agua 3D de largo recorrido
		task.delay(config.WaterDragonLaunchTime, function()
			if not parent.Parent then
				return
			end
			local launchAt = makeAnchor(parent, "DragonLaunchFX", ground + forward * 3.0 + UP * 3.6)
			emitCustomWater(launchAt, "LaunchSplash", W_SPLASH, ColorSequence.new(ICE, MIST), NumberSequence.new(3.2, 9.6), 0.28, 8, 12, 3.6, false, nil, 1)
			emitCustomWater(launchAt, "LaunchRing", W_RING, ColorSequence.new(ICE, AZURE), NumberSequence.new(1.5, 11.0), 0.32, 2, 0.05, 3.0, false, nil, 0)
			emitCustomWater(launchAt, "LaunchMist", W_MIST, ColorSequence.new(MIST, INK), NumberSequence.new(2.4, 7.2), 0.55, 12, 14, 0.75, false, nil, 0)
			if not preview then
				camera.ShakeOnce(0.58, 15, 0.02, 0.22, ground)
			end
			spawnWaterDragonProjectile(parent, ground, forward, travelDist, preview)
		end)
		return
	end

	if variant == "WaterPrisonRelease" then
		if caster then
			caster:SetAttribute("ZabuzaPrisonReleaseAt", os.clock())
			caster:SetAttribute("ZabuzaPrisonUntil", 0)
		end
		spawnWaterPrisonRelease(parent, target, preview)
		return
	end

	if variant == "WaterPrison" then
		if landed then
			spawnWaterPrisonSphere(parent, target, config.WaterPrisonDuration, preview)
			return
		end
		if caster then
			caster:SetAttribute("ZabuzaAttackVariant", "WaterPrison")
			caster:SetAttribute("ZabuzaSilent", false)
			caster:SetAttribute("ZabuzaPrisonReleaseAt", nil)
			caster:SetAttribute("ZabuzaCast", os.clock())
		end
		-- Remolino rápido en pies y aviso de la zona frontal de agarre durante la aproximación (0..0.5 s).
		local stepAt = makeAnchor(parent, "ZabuzaPrisonStep", ground + UP * 0.25)
		emitBurst(stepAt, "StepWater", WAVE, ColorSequence.new(MIST, ICE), NumberSequence.new(1.0, 5.2), config.WaterPrisonGrabTime, 1, 0.02, 2.2, true)
		emitBurst(stepAt, "StepMist", SMOKE, ColorSequence.new(MIST, INK), NumberSequence.new(1.4, 3.8), config.WaterPrisonGrabTime + 0.1, 6, 5.5, 0.65)
		local grabZoneAt = makeAnchor(parent, "ZabuzaPrisonTelegraph", ground + forward * config.WaterPrisonSphereOffset + UP * 0.14)
		emitBurst(grabZoneAt, "GrabWarnRing", WAVE, ColorSequence.new(ICE, MIST), NumberSequence.new(config.WaterPrisonSphereRadius * 2.15), config.WaterPrisonGrabTime, 1, 0.01, 2.6, true)
		return
	end

	local silent = variant == true or variant == "SilentKill"
	if silent then
		if landed then
			-- Fase de reaparición tras el teletransporte (en combate real y en la Galería).
			spawnSilentReappear(parent, ground, forward, preview)
			return
		end
		if caster then
			caster:SetAttribute("ZabuzaAttackVariant", "SilentKill")
			caster:SetAttribute("ZabuzaSilent", true)
			caster:SetAttribute("ZabuzaCast", os.clock())
		end
		-- Fase de acecho (F0..F15): niebla sigilosa baja alrededor de Zabuza.
		local stalkAt = makeAnchor(parent, "ZabuzaStalkMist", ground + UP * 0.3)
		emitBurst(stalkAt, "StalkMist", SMOKE, ColorSequence.new(INK, MIST), NumberSequence.new(2.0, 5.2), config.SilentStalkTime + 0.15, 6, 4.2, 0.6)
		task.delay(config.SilentStalkTime, function()
			if not parent.Parent then
				return
			end
			-- Explosión de niebla al desaparecer (F15).
			local vanishAt = makeAnchor(parent, "ZabuzaVanishMist", ground + UP * 1.4)
			emitBurst(vanishAt, "VanishCloud", SMOKE, ColorSequence.new(MIST, INK), NumberSequence.new(2.6, 8.0), 0.55, 14, 11, 0.72)
			emitBurst(vanishAt, "VanishSparks", SPARK, ColorSequence.new(ICE, MIST), NumberSequence.new(0.8, 0), 0.25, 10, 16, 2.4)
		end)
		return
	end

	local slamPoint = ground + forward * config.SlamForwardOffset

	if caster then
		caster:SetAttribute("ZabuzaAttackVariant", "HeavySpinSlash")
		caster:SetAttribute("ZabuzaSilent", false)
		caster:SetAttribute("ZabuzaCast", os.clock())
	end

	-- 1) Telegrafía en el suelo durante preparación (F0–F12): primer tajo frontal + clavado final
	local slashTele = makeAnchor(parent, "SlashTelegraph", ground + forward * (config.SlashRadius * 0.45) + UP * 0.14)
	emitBurst(slashTele, "SlashTeleRing", WAVE, ColorSequence.new(ICE, MIST), NumberSequence.new(config.SlashRadius * 1.15), config.SlashHitTime, 1, 0.01, 2.4, true)
	local tele = makeAnchor(parent, "ZabuzaTelegraph", slamPoint + UP * 0.12)
	emitBurst(tele, "TeleRing", WAVE, ColorSequence.new(MIST, ICE), NumberSequence.new(config.SlamRadius * 1.9), config.SlamHitTime, 1, 0.01, 2.2, true)
	emitBurst(tele, "ChargeMist", SMOKE, ColorSequence.new(INK, MIST), NumberSequence.new(4.2, 0.6), config.PrepTime, 4, 2, 0.65)

	-- 2) Tajo horizontal (HitSlash1, F21)
	task.delay(config.SlashHitTime - 0.05, function()
		if not parent.Parent then
			return
		end
		spawnArcSlash(parent, ground, forward, config.SlashRadius * 0.85, math.rad(config.SlashArcDeg), 0.24, 2.8)
		if not preview then
			camera.ShakeOnce(0.45, 12, 0.02, 0.18, ground)
		end
	end)

	-- 3) Giro 360° (F24–F35)
	task.delay(config.SlashHitTime + 0.12, function()
		if not parent.Parent then
			return
		end
		spawnArcSlash(parent, ground, forward, config.SlashRadius * 0.72, math.pi * 2, 0.34, 3.6)
	end)

	-- 4) Corte vertical / clavado en el suelo (HitSlam2, F36)
	task.delay(config.SlamHitTime, function()
		if not parent.Parent then
			return
		end
		spawnGroundSlam(parent, slamPoint + UP * 0.25, preview)
	end)
end

return ZabuzaVFX
