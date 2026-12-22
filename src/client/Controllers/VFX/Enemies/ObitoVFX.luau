--!strict
local storage = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
local spr = require(storage.ThirdParty.spr)
local camera = require(script.Parent.Parent.Parent.CameraController)
local config = require(storage.Shared.Configs.ObitoConfig)
local profile = require(storage.Shared.Configs.EnemyAttackVFXConfig).Obito

local ObitoVFX = {}
local path = "rbxasset://textures/particles/"
local flare = "explosion01_implosion_main.dds"
local swirl = "forcefield_vortex_main.dds"
local wave = "explosion01_shockwave_main.dds"
local ink = Color3.fromRGB(16, 10, 28)
local orange = Color3.fromRGB(255, 86, 12)
local gold = Color3.fromRGB(255, 226, 134)
local red = Color3.fromRGB(240, 27, 17)

local function anchor(parent: Instance, pos: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "ObitoAnchor"
	part.Size = Vector3.one * 0.05
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Position, part.Parent = pos, parent
	return part
end

local function emit(part: Part, name: string, texture: string, color: ColorSequence, size: NumberSequence,
	lifetime: number, count: number, speed: number, brightness: number)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Color = name, path .. texture, color
	e.Enabled = false
	e.Size, e.Lifetime = size, NumberRange.new(lifetime)
	e.Speed = NumberRange.new(speed * 0.55, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Rotation = NumberRange.new(-180, 180)
	e.RotSpeed = if texture == swirl then NumberRange.new(-560, -410) else NumberRange.new(-90, 90)
	e.Drag = 5
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.02), NumberSequenceKeypoint.new(0.48, 0.16),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Brightness = brightness
	e.LightInfluence = if brightness < 1 then 0.75 else 0
	e.LightEmission = if brightness > 1 then 0.58 else 0
	if name == "Sparks" then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(-1.6, 0)
		e.Acceleration = Vector3.new(0, -18, 0)
	elseif name == "Smoke" then
		e.Acceleration, e.ZOffset = Vector3.new(0, 6, 0), -1
	elseif name == "Zone" then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		e.SpreadAngle = Vector2.zero
	end
	e:SetAttribute("EmitCount", count)
	e.Parent = part
	e:Emit(count)
end

local function ribbon(part: Part, width: number, color: ColorSequence, bright: boolean): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.yAxis * -width / 2, Vector3.yAxis * width / 2
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Name = if bright then "Core" else "Shadow"
	trail.Color, trail.FaceCamera = color, true
	trail.Texture, trail.TextureMode = path .. flare, Enum.TextureMode.Stretch
	trail.WidthScale = NumberSequence.new(1, 0.03)
	trail.Lifetime, trail.MinLength = if bright then 0.15 else 0.22, 0.01
	trail.Brightness = if bright then 3 else 0.75
	trail.LightEmission = if bright then 0.56 else 0
	trail.Transparency = NumberSequence.new(0, 1)
	trail.Parent = part
	return trail
end

local function impact(parent: Instance, target: Vector3, fire: boolean, preview: boolean)
	local point = anchor(parent, target)
	local hue, hot = if fire then orange else profile.Primary, if fire then gold else profile.Accent
	local tint = ColorSequence.new(hot, hue)
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range, light.Parent = hue, 4, 13, point
	spr.target(light, 0.85, 4, {Brightness = 0, Range = 0})
	emit(point, "Flash", "sparkles_main.dds", tint, NumberSequence.new(6, 0), 0.11, 2, 0, 5)
	if not preview then camera.ShakeOnce(0.58, 13, 0.02, 0.19, target) end
	task.delay(0.035, function()
		if not point.Parent or not parent.Parent then return end
		emit(point, "Ripple", wave, tint, NumberSequence.new(1, 8), 0.31, 1, 0, 2)
		emit(point, "Sparks", flare, tint, NumberSequence.new(0.56, 0), 0.56, 23, 29, 2)
		if fire then
			emit(point, "Blaze", "fire_main.dds", tint, NumberSequence.new(3.1, 0.6), 0.45, 12, 15, 1.4)
		else
			emit(point, "Collapse", swirl, ColorSequence.new(hue, ink), NumberSequence.new(7, 0), 0.34, 3, 0, 1)
		end
		emit(point, "Smoke", "smoke_main.dds", ColorSequence.new(hue:Lerp(ink, 0.6), ink),
			NumberSequence.new(1.3, 4.2), 0.74, 7, 8, 0.75)
	end)
end

function ObitoVFX.Play(parent: Instance, pose: CFrame, target: Vector3, landed: boolean,
	preview: boolean, fire: boolean, caster: Model?)
	-- En combate un segundo mensaje confirma el impacto. La prueba local no inflige daño.
	if landed and not preview then
		impact(parent, target, fire, false)
		return
	end
	if caster then
		caster:SetAttribute("CastFire", fire)
		caster:SetAttribute("CastTime", os.clock())
	end
	local socket = caster and caster:FindFirstChild("FX_Eye", true)
	local eye = if socket and socket:IsA("Attachment") then socket else nil
	local start = if eye then eye.WorldPosition else pose:PointToWorldSpace(config.EyeOffset)
	local focus = anchor(parent, start)
	local hue, hot = if fire then orange else profile.Primary, if fire then gold else profile.Accent
	local tint = ColorSequence.new(hot, hue)
	emit(focus, "Eye", flare, ColorSequence.new(red, orange), NumberSequence.new(1.1, 0), 0.32, 2, 0, 3)
	emit(focus, "Charge", swirl, tint, NumberSequence.new(2.7, 0), 0.25, 2, 0, 2)
	local zone = anchor(parent, target - Vector3.yAxis * (if preview then 1.5 else 2.65))
	emit(zone, "Zone", wave, tint, NumberSequence.new(config.HitRadius * 2), config.StrikeTime, 1, 0.01, 2)
	local heads: {Part} = {}
	local trails: {Trail} = {}
	for i = 1, profile.Count do
		local head = anchor(parent, start)
		heads[i] = head
		table.insert(trails, ribbon(head, 1.68, ColorSequence.new(hue, ink), false))
		table.insert(trails, ribbon(head, 0.62, tint, true))
	end
	local elapsed, lastFlame = 0, 0
	local connection: RBXScriptConnection
	connection = run.RenderStepped:Connect(function(dt)
		if not parent.Parent then connection:Disconnect() return end
		elapsed += dt
		if elapsed < 0.16 and eye and eye.Parent then
			start = eye.WorldPosition
			focus.Position = start
		end
		local t = math.clamp((elapsed - 0.16) / (config.StrikeTime - 0.16), 0, 1)
		local center = start:Lerp(target, if fire then t else 1 - (1 - t)^3)
		local radius = if fire then 0.86 * math.sin(math.pi * t) else 3.25 * math.sin(math.pi * t)^0.8
		for i, head in heads do
			local angle = 2 * math.pi * (i / #heads + t * (if fire then 0.76 else -1.55))
			head.Position = center + (pose.RightVector * math.cos(angle) + Vector3.yAxis * math.sin(angle)) * radius
		end
		if fire and t > 0 and elapsed - lastFlame > 0.035 then
			lastFlame = elapsed
			focus.Position = center
			emit(focus, "Flame", "fire_main.dds", tint, NumberSequence.new(2.2 + t, 0), 0.21, 3, 5, 1.65)
		end
		if t >= 1 then
			connection:Disconnect()
			for _, trail in trails do trail.Enabled = false end
			if preview and landed then impact(parent, target, fire, true) end
		end
	end)
end

return ObitoVFX
