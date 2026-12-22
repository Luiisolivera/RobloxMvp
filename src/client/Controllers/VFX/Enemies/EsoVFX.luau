--!strict
local storage = game:GetService("ReplicatedStorage")
local run = game:GetService("RunService")
local spr = require(storage.ThirdParty.spr)
local camera = require(script.Parent.Parent.Parent.CameraController)
local config = require(storage.Shared.Configs.EsoConfig)
local profile = require(storage.Shared.Configs.EnemyAttackVFXConfig).Eso

local EsoVFX = {}
local path = "rbxasset://textures/particles/"
local flare = "explosion01_implosion_main.dds"
local wave = "explosion01_shockwave_main.dds"
local ink = Color3.fromRGB(37, 6, 35)
local scarlet = profile.Primary
local glow = profile.Accent
local tint = ColorSequence.new(glow, scarlet)
local blood = ColorSequence.new(scarlet, ink)

local function anchor(parent: Instance, pos: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "EsoFX"
	part.Size = Vector3.one * 0.05
	part.Transparency, part.Anchored = 1, true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Position, part.Parent = pos, parent
	return part
end

local function emit(at: Attachment, name: string, texture: string, color: ColorSequence,
	size: NumberSequence, life: number, count: number, speed: number, brightness: number)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Name, e.Texture, e.Color = name, path .. texture, color
	e.Lifetime, e.Size = NumberRange.new(life), size
	e.Rotation, e.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-80, 80)
	e.Speed, e.SpreadAngle = NumberRange.new(speed * 0.55, speed), Vector2.new(180, 180)
	e.LightEmission, e.Brightness = if brightness > 1 then 0.45 else 0, brightness
	e.LightInfluence = 0
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.04), NumberSequenceKeypoint.new(0.6, 0.17),
		NumberSequenceKeypoint.new(1, 1),
	})
	if name == "Zone" then
		e.SpreadAngle = Vector2.zero
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	elseif name == "Drops" then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(-1.7, 0)
		e.Acceleration, e.Drag = Vector3.new(0, -25, 0), 3
	end
	e.Parent = at
	e:Emit(count)
end

local function impact(parent: Instance, target: Vector3, preview: boolean)
	local point = anchor(parent, target)
	local at = Instance.new("Attachment", point)
	local light = Instance.new("PointLight", point)
	light.Color, light.Brightness, light.Range = scarlet, 4, 12
	spr.target(light, 0.9, 4, {Brightness = 0, Range = 0})
	emit(at, "Flash", "sparkles_main.dds", ColorSequence.new(Color3.new(1, 1, 1), glow),
		NumberSequence.new(6, 0), 0.12, 3, 0, 5)
	emit(at, "Corona", wave, tint, NumberSequence.new(1, config.HitRadius * 2.5), 0.29, 2, 0, 2)
	emit(at, "Drops", flare, blood, NumberSequence.new(1.2, 0), 0.58, 26, 22, 0.9)
	if not preview then camera.ShakeOnce(0.6, 13, 0.02, 0.2, target) end
	task.delay(0.06, function()
		if not at.Parent then return end
		emit(at, "Rot", "forcefield_vortex_main.dds", blood, NumberSequence.new(6.8, 0), 0.5, 3, 0, 1)
		emit(at, "Haze", "smoke_main.dds", blood, NumberSequence.new(1.3, 3.6), 0.69, 6, 5, 0.75)
	end)
end

local function vein(start: Attachment, tip: Attachment, width: number, bright: boolean): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = start, tip
	beam.Segments, beam.FaceCamera = 24, true
	beam.Texture, beam.TextureMode = path .. flare, Enum.TextureMode.Stretch
	beam.TextureSpeed = 0
	beam.Color = if bright then tint else blood
	beam.LightEmission = if bright then 0.48 else 0
	beam.Brightness = if bright then 2.4 else 0.85
	beam.Transparency = NumberSequence.new(0.04, 0.18)
	beam.Width0, beam.Width1 = width, 0.06
	beam.Parent = start
	return beam
end

function EsoVFX.Play(parent: Instance, pose: CFrame, target: Vector3, landed: boolean,
	preview: boolean, caster: Model?)
	-- El servidor confirma el impacto por separado. La vista previa es local.
	if landed and not preview then impact(parent, target, false) return end
	if caster then caster:SetAttribute("WingTime", os.clock()) end
	local holder = anchor(parent, pose.Position)
	holder.CFrame = pose
	local zone = Instance.new("Attachment", holder)
	zone.WorldPosition = target - Vector3.yAxis * (if preview then 3.8 else 2.65)
	emit(zone, "Zone", wave, tint, NumberSequence.new(config.HitRadius * 2), config.StrikeTime, 1, 0.01, 2.5)
	local targetLocal = pose:PointToObjectSpace(target)
	local wings = {}
	for _, sign in {-1, 1} do
		local base = Instance.new("Attachment", holder)
		base.Position = Vector3.new(sign * 0.93, 2.25, 0.82)
		base.Axis = Vector3.new(sign * 0.55, 0.84, 0).Unit
		emit(base, "Charge", flare, blood, NumberSequence.new(2.8, 0), 0.38, 3, 0, 1)
		for j = 1, profile.Count do
			local u = (j - 1) / (profile.Count - 1)
			local tip = Instance.new("Attachment", holder)
			tip.Position = base.Position
			tip.Axis = Vector3.new(sign * 0.65, -0.74, -0.18).Unit
			local span = Vector3.new(sign * (6.2 - u * 2.4), 3.9 - 4.8 * u, 1.85 + u)
			local outer = vein(base, tip, 1.7 - u * 0.45, false)
			local inner = vein(base, tip, 0.52, true)
			table.insert(wings, {base = base, tip = tip, span = span, outer = outer, inner = inner, u = u})
		end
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
		local flight = math.clamp((elapsed - 0.4) / (config.StrikeTime - 0.4), 0, 1)
		for _, wing in wings do
			local open = math.clamp((elapsed - wing.u * 0.1) / 0.23, 0, 1)
			local tipPos = wing.base.Position + wing.span * math.sin(open * math.pi / 2)
			wing.tip.Position = tipPos:Lerp(targetLocal, flight * flight)
			wing.tip.Axis = wing.span.Unit:Lerp((targetLocal - tipPos).Unit, flight).Unit
			for _, beam in {wing.outer, wing.inner} do
				beam.CurveSize0 = open * (3.2 + flight * 3)
				beam.CurveSize1 = open * (2.6 + wing.u)
			end
		end
		if flight >= 1 then
			connection:Disconnect()
			for _, wing in wings do
				for _, beam in {wing.outer, wing.inner} do
					spr.target(beam, 1, 7, {Width0 = 0, Width1 = 0})
				end
			end
			if preview and landed then impact(parent, target, true) end
		end
	end)
end

return EsoVFX
