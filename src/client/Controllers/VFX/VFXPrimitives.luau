--!strict
-- Recursos locales de un ataque. Ninguna de estas funciones decide impactos.
local TweenService = game:GetService("TweenService")
local camera = require(script.Parent.Parent.CameraController)

local VFX = {}

type Resource = Instance | RBXScriptConnection | (() -> ())
export type Limits = { MaxParticles: number?, MaxSounds: number? }
export type EffectScope = {
	Add: (self: EffectScope, resource: Resource) -> (),
	Delay: (self: EffectScope, seconds: number, callback: () -> ()) -> (),
	Destroy: (self: EffectScope) -> (),
	Destroyed: boolean,
	ParticlesLeft: number,
	SoundsLeft: number,
}

local function release(resource: Resource)
	if typeof(resource) == "RBXScriptConnection" then
		resource:Disconnect()
	elseif typeof(resource) == "Instance" then
		resource:Destroy()
	else
		resource()
	end
end

local function clean(resource: Resource)
	local ok, err = pcall(release, resource)
	if not ok then warn("[VFX] Error al liberar un recurso", err) end
end

function VFX.CreateEffectScope(owner: Instance?, limits: Limits?): EffectScope
	local resources: {Resource} = {}
	local scope = {
		Destroyed = false,
		ParticlesLeft = if limits and limits.MaxParticles then math.max(0, math.floor(limits.MaxParticles)) else math.huge,
		SoundsLeft = if limits and limits.MaxSounds then math.max(0, math.floor(limits.MaxSounds)) else math.huge,
	}

	function scope.Add(self: EffectScope, resource: Resource)
		if self.Destroyed then
			clean(resource)
		else
			table.insert(resources, resource)
		end
	end

	function scope.Delay(self: EffectScope, seconds: number, callback: () -> ())
		if self.Destroyed then return end
		local pending = true
		local timer = task.delay(math.max(0, seconds), function()
			pending = false
			if not self.Destroyed then callback() end
		end)
		self:Add(function()
			if pending then task.cancel(timer) end
		end)
	end

	function scope.Destroy(self: EffectScope)
		if self.Destroyed then return end
		self.Destroyed = true
		for i = #resources, 1, -1 do clean(resources[i]) end
		table.clear(resources)
	end

	if owner then
		scope:Add(owner.Destroying:Connect(function() scope:Destroy() end))
	end
	return scope
end

function VFX.CreateAnchor(scope: EffectScope, parent: Instance, name: string, position: Vector3): Attachment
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
	local anchor = Instance.new("Attachment")
	anchor.Parent = holder
	holder.Parent = parent
	scope:Add(holder)
	return anchor
end

-- El ancho es el diámetro completo de la zona de peligro. El aviso se
-- desvanece al lanzar y ocupa el recorrido completo desde el primer instante.
function VFX.GroundTelegraph(scope: EffectScope, parent: Instance, origin: Vector3, endpoint: Vector3,
	width: number, duration: number, color: ColorSequence, texture: string?): Beam?
	local delta = (endpoint - origin) * Vector3.new(1, 0, 1)
	if scope.Destroyed or delta.Magnitude < 1e-4 or duration <= 0 or width <= 0 then return nil end
	local start = origin + Vector3.yAxis * 0.15
	local a = VFX.CreateAnchor(scope, parent, "LaneStart", start)
	local b = VFX.CreateAnchor(scope, parent, "LaneEnd", start + delta)
	local rotation = CFrame.fromMatrix(Vector3.zero, delta.Unit, delta.Unit:Cross(Vector3.yAxis))
	a.CFrame = rotation
	b.CFrame = rotation
	local lane = Instance.new("Beam")
	lane.Attachment0 = a
	lane.Attachment1 = b
	lane.FaceCamera = false
	lane.Width0 = width
	lane.Width1 = width
	lane.Segments = 10
	lane.Texture = texture or ""
	lane.TextureMode = Enum.TextureMode.Wrap
	lane.TextureLength = 10
	lane.TextureSpeed = 2
	lane.Transparency = NumberSequence.new(0.55)
	lane.Color = color
	lane.LightEmission = 0.5
	lane.Brightness = 0.7
	lane.Parent = a
	local pulse = TweenService:Create(lane, TweenInfo.new(duration, Enum.EasingStyle.Linear), { Brightness = 2.5 })
	scope:Add(pulse)
	pulse:Play()
	scope:Delay(duration, function()
		if a.Parent then a.Parent:Destroy() end
		if b.Parent then b.Parent:Destroy() end
	end)
	return lane
end

export type Burst = {
	Name: string?, Texture: string, Color: ColorSequence, Size: NumberSequence,
	Life: number, Count: number, Speed: number, Brightness: number, Flat: boolean?,
	Transparency: NumberSequence?, Acceleration: Vector3?, ZOffset: number?,
}

function VFX.EmitBurst(scope: EffectScope, at: Attachment, spec: Burst): ParticleEmitter?
	local count = math.min(math.floor(spec.Count), scope.ParticlesLeft)
	if scope.Destroyed or not at.Parent or count < 1 or spec.Life <= 0 then return nil end
	scope.ParticlesLeft -= count
	local e = Instance.new("ParticleEmitter")
	e.Name = spec.Name or "Burst"
	e.Enabled = false
	e.Texture = spec.Texture
	e.Color = spec.Color
	e.Size = spec.Size
	e.Lifetime = NumberRange.new(spec.Life * 0.85, spec.Life * 1.15)
	e.Speed = NumberRange.new(spec.Speed * 0.5, spec.Speed)
	e.LightInfluence = if spec.Brightness > 1 then 0 else 0.35
	e.Brightness = spec.Brightness
	e.LightEmission = if spec.Brightness > 1 then 0.5 else 0.05
	e.Rotation = NumberRange.new(-180, 180)
	e.RotSpeed = NumberRange.new(-120, 120)
	e.Acceleration = spec.Acceleration or Vector3.zero
	e.ZOffset = spec.ZOffset or 0
	e.Transparency = spec.Transparency or NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.7, 0.28),
		NumberSequenceKeypoint.new(1, 1),
	})
	if spec.Flat then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		e.EmissionDirection = Enum.NormalId.Top
	else
		e.SpreadAngle = Vector2.new(85, 85)
		e.Drag = 3.2
	end
	e:SetAttribute("EmitCount", count)
	e.Parent = at
	scope:Add(e)
	e:Emit(count)
	scope:Delay(e.Lifetime.Max, function() e:Destroy() end)
	return e
end

function VFX.Shockwave(scope: EffectScope, at: Attachment, texture: string, color: ColorSequence,
	radius: number, duration: number): ParticleEmitter?
	return VFX.EmitBurst(scope, at, {
		Name = "Shockwave", Texture = texture, Color = color, Size = NumberSequence.new(0, radius * 2),
		Life = duration, Count = 1, Speed = 0.04, Brightness = 2, Flat = true,
	})
end

export type SoundOptions = {
	Volume: number?, Pitch: number?, Variation: number?, MaxConcurrent: number?,
	MinDistance: number?, MaxDistance: number?, Group: SoundGroup?, Looped: boolean?,
	MaxDuration: number?, FadeOut: number?, StartTime: number?,
}

-- El límite por ID se comparte entre ataques del mismo cliente.
local voices: {[string]: number} = {}
function VFX.PlaySpatialSound(scope: EffectScope, at: Attachment | BasePart, id: string, options: SoundOptions?): Sound?
	local opts: SoundOptions = options or {}
	if scope.Destroyed or not at.Parent or id == "" or scope.SoundsLeft < 1 then return nil end
	local count = voices[id] or 0
	if opts.MaxConcurrent and count >= opts.MaxConcurrent then return nil end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = opts.Volume or 1
	sound.Looped = opts.Looped or false
	sound.SoundGroup = opts.Group
	if opts.StartTime and opts.StartTime > 0 then
		sound.TimePosition = opts.StartTime
	end
	local variation = math.clamp(opts.Variation or 0, 0, 0.1)
	sound.PlaybackSpeed = (opts.Pitch or 1) * (1 + (math.random() * 2 - 1) * variation)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = opts.MinDistance or 12
	sound.RollOffMaxDistance = opts.MaxDistance or 160
	sound.Parent = at
	scope.SoundsLeft -= 1
	voices[id] = count + 1
	local active = true
	local function releaseVoice()
		if not active then return end
		active = false
		scope.SoundsLeft += 1
		local left = (voices[id] or 1) - 1
		voices[id] = if left > 0 then left else nil
	end
	scope:Add(sound)
	scope:Add(releaseVoice)
	sound.Destroying:Once(releaseVoice)
	local function finish()
		releaseVoice()
		sound:Destroy()
	end
	sound.Ended:Once(finish)
	sound.Stopped:Once(finish)
	sound:Play()
	-- Recorte y desvanecimiento opcional para evitar ecos/multi-golpes de clips largos.
	if opts.MaxDuration and opts.MaxDuration > 0 then
		local maxDur = opts.MaxDuration
		local fadeDur = math.clamp(opts.FadeOut or 0.12, 0.04, maxDur * 0.6)
		scope:Delay(math.max(0, maxDur - fadeDur), function()
			if not active or not sound.Parent then return end
			local fade = TweenService:Create(
				sound,
				TweenInfo.new(fadeDur, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Volume = 0 }
			)
			scope:Add(fade)
			fade:Play()
		end)
		scope:Delay(maxDur, function()
			if not active then return end
			if sound.Parent then
				sound:Stop()
			end
			finish()
		end)
	end
	return sound
end

function VFX.CameraImpulse(scope: EffectScope, point: Vector3, magnitude: number, roughness: number,
	fadeIn: number, fadeOut: number)
	if not scope.Destroyed then camera.ShakeOnce(magnitude, roughness, fadeIn, fadeOut, point) end
end

function VFX.HighlightPulse(scope: EffectScope, target: Instance, color: Color3, duration: number): Highlight?
	if scope.Destroyed or duration <= 0 then return nil end
	local flash = Instance.new("Highlight")
	flash.Adornee = target
	flash.DepthMode = Enum.HighlightDepthMode.Occluded
	flash.FillColor = color
	flash.OutlineColor = color
	flash.FillTransparency = 0.5
	flash.OutlineTransparency = 0.15
	flash.Parent = target
	scope:Add(flash)
	local fade = TweenService:Create(flash, TweenInfo.new(duration), { FillTransparency = 1, OutlineTransparency = 1 })
	scope:Add(fade)
	fade:Play()
	scope:Delay(duration, function() flash:Destroy() end)
	return flash
end

return VFX
