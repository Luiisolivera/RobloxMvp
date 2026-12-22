--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Configs.BossRelojConfig)
local spr = require(ReplicatedStorage.ThirdParty.spr)
local move = Config.Moves.TajoVacio
local shadow = Color3.fromHex("55219E")
local violet = Color3.fromHex("983FFF")
local lavender = Color3.fromHex("CC84FF")
local edge = Color3.fromHex("F3DCFF")
local ink = Color3.fromHex("120C2E")
local segmentCount = 8
local bands = {
	{ radius = 11.8, width = 1.80, tint = ink, glow = 0, alpha = .10, height = -.28 },
	{ radius = 12.3, width = 1.30, tint = shadow, glow = .55, alpha = .06, height = -.16 },
	{ radius = 12.8, width = .87, tint = violet, glow = .89, alpha = .05, height = -.10 },
	{ radius = 13.25, width = .44, tint = ink, glow = .06, alpha = .15, height = -.04 },
	{ radius = 13.6, width = .94, tint = lavender, glow = .88, alpha = .04, height = 0 },
	{ radius = 14, width = .33, tint = edge, glow = 1, alpha = .03, height = .10 },
}

type Stroke = { a: Attachment, b: Attachment, beam: Beam }
type State = {
	forward: Vector3, arc: {{Stroke}}, arcHost: Part,
	tween: Tween?, light: PointLight, sparks: ParticleEmitter, trails: {Trail}, charge: {Beam}, flashed: boolean,
}

local Visual = {}

local function host(parent: Instance, name: string, frame: CFrame, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.CFrame, part.Size = name, frame, size
	part.Anchored, part.Transparency, part.CastShadow = true, 1, false
	part.CanCollide, part.CanTouch, part.CanQuery = false, false, false
	part.Parent = parent
	return part
end

local function stroke(anchor: Part, parent: Instance, color: Color3, glow: number): Stroke
	local a, b = Instance.new("Attachment", anchor), Instance.new("Attachment", anchor)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Color, beam.LightEmission, beam.LightInfluence = ColorSequence.new(color), glow, 0
	beam.FaceCamera, beam.Segments, beam.Enabled = true, 24, false
	beam.Parent = parent
	return { a = a, b = b, beam = beam }
end

local function draw(s: Stroke, a: Vector3, b: Vector3, width0: number, width1: number,
	alpha: number, curve: number?, tangent0: Vector3?, tangent1: Vector3?, flat: boolean?)
	local direction0, direction1 = tangent0 or Vector3.xAxis, tangent1 or Vector3.xAxis
	s.a.CFrame = CFrame.fromMatrix(a, direction0, if flat then Vector3.yAxis:Cross(direction0) else Vector3.yAxis)
	s.b.CFrame = CFrame.fromMatrix(b, direction1, if flat then Vector3.yAxis:Cross(direction1) else Vector3.yAxis)
	s.beam.CurveSize0, s.beam.CurveSize1 = curve or 0, curve or 0
	s.beam.Width0, s.beam.Width1 = width0, width1
	s.beam.Transparency = NumberSequence.new(math.clamp(alpha, 0, 1))
	s.beam.Enabled = alpha < 1
end

function Visual.Start(parent: Folder, model: Model, cast: any): State
	local forward = Config.Unpack(cast.forward)
	local leftWing, rightWing = model:FindFirstChild("WingRootL", true), model:FindFirstChild("WingRootR", true)
	local trails, charge = {}, {}
	if leftWing and leftWing:IsA("BasePart") and rightWing and rightWing:IsA("BasePart") then
		for _, wing in {leftWing, rightWing} do
			-- La geometría visible sigue al mismo pivote que mueve el clip.
			local side = if wing == leftWing then 1 else -1
			local trailRoot = Instance.new("Attachment", wing)
			trailRoot.Position = Vector3.new(side * 5.6, 3.4, 1.4)
			local trailTip = Instance.new("Attachment", wing)
			trailTip.Position = Vector3.new(side * 7.55, 4.8, 1.7)
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = trailRoot, trailTip
			trail.Color = ColorSequence.new(edge, violet)
			trail.Transparency = NumberSequence.new(.10, 1)
			trail.LightEmission, trail.Lifetime, trail.Enabled = .9, .12, false
			trail.Parent = parent
			table.insert(trails, trail)
			local glow = Instance.new("Beam")
			glow.Attachment0, glow.Attachment1 = trailRoot, trailTip
			glow.Color, glow.FaceCamera, glow.LightEmission = ColorSequence.new(violet, edge), true, .9
			glow.Width0, glow.Width1, glow.Enabled = .30, .06, false
			glow.Parent = parent
			table.insert(charge, glow)
			parent.Destroying:Once(function()
				trailRoot:Destroy()
				trailTip:Destroy()
			end)
		end
	end
	local center = Config.VoidSweepCenter(cast, 0)
	local anchor = host(parent, "ArcoTajoVacio",
		CFrame.lookAlong(center + Vector3.yAxis * 3.5, forward), Vector3.new(28, .7, 28))
	local arc = {}
	for _, band in bands do
		local segments = {}
		for _ = 1, segmentCount do
			local s = stroke(anchor, anchor, band.tint, band.glow)
			s.beam.FaceCamera, s.beam.Segments = false, 10
			table.insert(segments, s)
		end
		table.insert(arc, segments)
	end
	local light = Instance.new("PointLight", anchor)
	light.Color, light.Range, light.Brightness = violet, 20, 0
	light.Destroying:Once(function() spr.stop(light) end)
	local sparks = Instance.new("ParticleEmitter", anchor)
	sparks.Texture = "rbxasset://textures/particles/fire_sparks_main.dds"
	sparks.Enabled, sparks.LightEmission = false, .94
	sparks.Color, sparks.Size = ColorSequence.new(edge, violet), NumberSequence.new(.6, .05)
	sparks.Transparency = NumberSequence.new(.10, 1)
	sparks.Lifetime, sparks.Speed = NumberRange.new(.14, .33), NumberRange.new(18, 29)
	sparks.EmissionDirection, sparks.SpreadAngle = Enum.NormalId.Front, Vector2.new(65, 30)
	return { forward = forward, arc = arc, arcHost = anchor,
		tween = nil, light = light, sparks = sparks, trails = trails, charge = charge, flashed = false }
end

local function drawArc(state: State, elapsed: number, finishTime: number, low: boolean)
	local age = elapsed - move.cross
	local progress = math.clamp(age / .115, 0, 1)
	local fade = math.clamp((elapsed - finishTime) / move.fade, 0, 1)
	local start = math.pi * (.02 + fade * .98)
	local finish = math.pi * (.02 + progress * 1.94)
	local expansion = .95 + .05 * progress + .07 * fade
	for i, band in bands do
		for segment, s in state.arc[i] do
			if age < 0 or fade >= 1 or (low and i == 4) then
				s.beam.Enabled = false
				continue
			end
			local radius = band.radius * expansion
			local a = start + (segment - 1) * (finish - start) / segmentCount
			local b = start + segment * (finish - start) / segmentCount
			-- El frente retiene el filo grueso y la espalda se pierde en hebras.
			local front = .5 - .5 * math.cos((a + b) / 2)
			local weight = .25 + .75 * front
			local alpha = fade + band.alpha + .47 * (1 - front)
			local from = Vector3.new(math.sin(a) * radius, band.height, math.cos(a) * radius)
			local to = Vector3.new(math.sin(b) * radius, band.height, math.cos(b) * radius)
			local tangentA = Vector3.new(math.cos(a), 0, -math.sin(a))
			local tangentB = Vector3.new(math.cos(b), 0, -math.sin(b))
			local curve = radius * (4 / 3) * math.tan((b - a) / 4)
			draw(s, from, to, band.width * weight * (if segment == 1 then .24 else 1),
				band.width * weight * (if segment == segmentCount then .08 else 1), alpha, curve, tangentA, tangentB, true)
		end
	end
end

function Visual.Update(state: State, cast: any, elapsed: number, low: boolean)
	local launch, cross = move.launch, move.cross
	local finish = Config.VoidSweepDuration(cast)
	for _, trail in state.trails do trail.Enabled = elapsed >= 1.12 and elapsed < launch end
	for _, glow in state.charge do
		glow.Enabled = elapsed >= .12 and elapsed < cross
		glow.Transparency = NumberSequence.new(1 - .88 * math.clamp(elapsed / .70, 0, 1))
	end
	if not state.flashed and elapsed >= cross then
		state.flashed = true
		if elapsed < cross + .16 then
			state.light.Brightness = 4
			spr.target(state.light, .88, 5, { Brightness = 0 })
			state.sparks:Emit(if low then 6 else 15)
		end
	end

	drawArc(state, elapsed, finish, low)
	local height = Vector3.yAxis * move.height
	if elapsed < launch then
		local lowering = math.clamp((elapsed - cross) / (launch - cross), 0, 1)
		state.arcHost.Position = Config.VoidSweepCenter(cast, 0)
			+ Vector3.yAxis * (3.5 + (move.height - 3.5) * lowering)
	elseif not state.tween and elapsed < finish then
		state.arcHost.CFrame = CFrame.lookAlong(Config.VoidSweepCenter(cast, elapsed) + height, state.forward)
		state.tween = TweenService:Create(state.arcHost, TweenInfo.new(finish - elapsed, Enum.EasingStyle.Linear),
			{ Position = Config.VoidSweepCenter(cast, finish) + height })
		state.tween:Play()
	end
end

function Visual.Clear(state: State)
	if state.tween then state.tween:Cancel(); state.tween:Destroy() end
end

return Visual
