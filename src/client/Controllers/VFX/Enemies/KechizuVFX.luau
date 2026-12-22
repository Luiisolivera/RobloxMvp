--!strict
local storage = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
local spr = require(storage.ThirdParty.spr)
local camera = require(script.Parent.Parent.Parent.CameraController)
local config = require(storage.Shared.Configs.KechizuConfig)
local profile = require(storage.Shared.Configs.EnemyAttackVFXConfig).Kechizu

local KechizuVFX = {}
local path = "rbxasset://textures/particles/"
local wave = "explosion01_shockwave_main.dds"
local flare = "explosion01_implosion_main.dds"
local ink = Color3.fromRGB(38, 10, 32)
local ivory = Color3.fromRGB(255, 243, 201)
local crimson, mint = profile.Primary, profile.Accent
local venom = ColorSequence.new(crimson, ink)
local talon = ColorSequence.new(ivory, mint)

local function anchor(parent: Instance, pose: CFrame): Part
	local part = Instance.new("Part")
	part.Name = "KechizuFX"
	part.Size = Vector3.one * 0.05
	part.Transparency, part.Anchored = 1, true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.CFrame, part.Parent = pose, parent
	return part
end

local function burst(at: Attachment, name: string, texture: string, tint: ColorSequence,
	size: NumberSequence, life: number, count: number, speed: number, brightness: number)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Name, e.Texture, e.Color = name, path .. texture, tint
	e.Lifetime, e.Size = NumberRange.new(life), size
	e.Rotation, e.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-75, 75)
	e.Speed, e.SpreadAngle = NumberRange.new(speed * 0.55, speed), Vector2.new(180, 180)
	e.LightEmission = if brightness > 1 then 0.5 else 0
	e.LightInfluence, e.Brightness = 0, brightness
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.67, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
	if name == "Warning" then
		e.SpreadAngle = Vector2.zero
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	elseif name == "Spray" then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(-1.65, 0)
		e.Acceleration, e.Drag = Vector3.new(0, -32, 0), 3.5
	end
	e.Parent = at
	e:Emit(count)
end

local function impact(parent: Instance, target: Vector3, claw: boolean, preview: boolean)
	local point = anchor(parent, CFrame.new(target))
	local at = Instance.new("Attachment", point)
	local light = Instance.new("PointLight", point)
	light.Color = if claw then mint else crimson
	light.Brightness, light.Range = 4, 11
	spr.target(light, 0.9, 4, {Brightness = 0, Range = 0})
	burst(at, "Flash", "sparkles_main.dds", talon, NumberSequence.new(5.5, 0), 0.1, 3, 0, 6)
	burst(at, "Shock", wave, ColorSequence.new(ivory, light.Color), NumberSequence.new(1, 8), 0.26, 2, 0, 3)
	if not preview then camera.ShakeOnce(if claw then 0.55 else 0.84, 15, 0.02, 0.22, target) end
	task.delay(0.035, function()
		if not at.Parent then return end
		burst(at, "Spray", flare, venom, NumberSequence.new(1.2, 0), 0.58, 22, 24, 0.9)
		if claw then
			burst(at, "Spray", flare, talon, NumberSequence.new(0.75, 0), 0.3, 12, 30, 3)
		else
			burst(at, "Rot", "forcefield_vortex_main.dds", venom, NumberSequence.new(5, 0), 0.45, 2, 0, 1)
			burst(at, "Haze", "smoke_main.dds", venom, NumberSequence.new(0.8, 3.4), 0.74, 7, 6, 0.8)
		end
	end)
end

-- Cada arco lleva un borde oscuro y un filo luminoso que se estrechan al cerrar.
local function edge(a: Attachment, b: Attachment, width: number, bright: boolean, claw: boolean): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera, beam.Segments = true, 20
	beam.Texture, beam.TextureMode = path .. flare, Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.Width0, beam.Width1 = width, width * 0.24
	beam.Color = if bright then (if claw then talon else ColorSequence.new(ivory, crimson)) else venom
	beam.LightEmission = if bright then 0.6 else 0
	beam.Brightness = if bright then 3 else 0.8
	beam.Parent = a
	return beam
end

function KechizuVFX.Play(parent: Instance, pose: CFrame, target: Vector3, landed: boolean,
	preview: boolean, claw: boolean, caster: Model?)
	-- El impacto real solo aparece cuando el servidor confirma el daño.
	if landed and not preview then impact(parent, target, claw, false) return end
	if caster then
		caster:SetAttribute("KechizuClaw", claw)
		caster:SetAttribute("KechizuCast", os.clock())
	end
	local holder = anchor(parent, pose)
	local aim = pose:PointToObjectSpace(target)
	local mark = Instance.new("Attachment", holder)
	mark.Position = Vector3.new(aim.X, -2.88, aim.Z)
	burst(mark, "Warning", wave, ColorSequence.new(if claw then mint else crimson, ivory),
		NumberSequence.new(config.HitRadius * 2), config.StrikeTime, 1, 0.01, 2.5)
	local origin = Instance.new("Attachment", holder)
	origin.Position = if claw then Vector3.new(3.4, 1.3, -1.2) else Vector3.new(0, 1.28, -1.52)
	burst(origin, "Gather", flare, if claw then talon else venom, NumberSequence.new(3.2, 0), 0.39, 3, 0, 1.6)
	local arcs = {}
	for i = 1, (if claw then profile.Count else 2) do
		local a, b = Instance.new("Attachment", holder), Instance.new("Attachment", holder)
		a.Position, b.Position = origin.Position, origin.Position
		local rim = edge(a, b, if claw then 1.2 else 1.9, false, claw)
		local core = edge(a, b, if claw then 0.41 else 0.67, true, claw)
		table.insert(arcs, {a = a, b = b, rim = rim, core = core})
	end
	local elapsed = 0
	local connection: RBXScriptConnection
	connection = run.RenderStepped:Connect(function(dt)
		if not parent.Parent or (caster and not caster.Parent) then
			connection:Disconnect()
			parent:Destroy()
			return
		end
		elapsed += dt
		local t = math.min(1, elapsed / config.StrikeTime)
		local swing = math.clamp((t - 0.56) / 0.44, 0, 1)
		local reach = swing * swing
		for i, arc in arcs do
			local bend: number
			if claw then
				local lane = i - 2
				local sweep = Vector3.new(-3.2, -1.35, 0)
				local offset = Vector3.new(-0.24, 0.59, 0) * lane
				arc.a.Position = origin.Position:Lerp(aim - sweep, swing) + offset
				arc.b.Position = origin.Position:Lerp(aim + sweep, reach) + offset
				arc.a.Axis, arc.b.Axis = -Vector3.zAxis, Vector3.zAxis
				bend = 1.65 * swing
			else
				local sign = if i == 1 then 1 else -1
				local open = math.sin(t * math.pi)
				local center = origin.Position:Lerp(aim, reach)
				local lift = Vector3.yAxis * sign
				arc.a.Position = center - Vector3.xAxis * (1.35 + swing) + lift * open
				arc.b.Position = center + Vector3.xAxis * (1.35 + swing) + lift * open
				arc.a.Axis, arc.b.Axis = lift, -lift
				bend = 1.6 * open
			end
			for _, beam in {arc.rim, arc.core} do
				beam.CurveSize0, beam.CurveSize1 = bend, bend
			end
		end
		if t >= 1 then
			connection:Disconnect()
			for _, arc in arcs do
				for _, beam in {arc.rim, arc.core} do
					spr.target(beam, 1, 6, {Width0 = 0, Width1 = 0})
				end
			end
			if preview and landed then impact(parent, target, claw, true) end
		end
	end)
end

return KechizuVFX
