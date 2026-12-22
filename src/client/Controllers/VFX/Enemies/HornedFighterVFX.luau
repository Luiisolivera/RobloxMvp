--!strict
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local camera = require(script.Parent.Parent.Parent.CameraController)
local storage = game:GetService("ReplicatedStorage")
local config = require(storage.Shared.Configs.HornedFighterConfig)
local spr = require(storage.ThirdParty.spr)

local VFX = {}
local ivory = Color3.fromRGB(255, 232, 183)
local amber = Color3.fromRGB(189, 119, 52)
local dark = Color3.fromRGB(68, 49, 34)
local textures = "rbxasset://textures/particles/"

local function anchor(parent: Instance, frame: CFrame): Part
	local part = Instance.new("Part")
	part.Name = "HornedFighterFX"
	part.Size = Vector3.one * 0.05
	part.Transparency, part.Anchored = 1, true
	part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = false, false, false, false
	part.CFrame, part.Parent = frame, parent
	return part
end

local function burst(at: Instance, texture: string, color: ColorSequence, count: number,
	size: NumberSequence, speed: NumberRange, life: NumberRange, glow: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Enabled = false
	emitter.Texture, emitter.Color, emitter.Size = texture, color, size
	emitter.Speed, emitter.Lifetime = speed, life
	emitter.SpreadAngle = Vector2.new(165, 165)
	emitter.Rotation, emitter.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-65, 65)
	emitter.LightEmission, emitter.Brightness = glow, if glow > 0 then 3 else 1
	emitter.LightInfluence = if glow > 0 then 0 else 0.9
	emitter.Drag = 5
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.45, 0.2),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = at
	emitter:Emit(count)
end

local function impact(parent: Instance, target: Vector3, heavy: boolean, preview: boolean)
	local point = anchor(parent, CFrame.new(target))
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range = ivory, 4, if heavy then 15 else 9
	light.Parent = point
	spr.target(light, 0.9, 5, {Brightness = 0, Range = 0})
	burst(point, textures .. "sparkles_main.dds", ColorSequence.new(ivory, amber), 2,
		NumberSequence.new(if heavy then 7 else 4, 0), NumberRange.new(0), NumberRange.new(0.12), 0.8)
	local ring = Instance.new("ParticleEmitter")
	local attachment = Instance.new("Attachment")
	attachment.Parent = point
	ring.Enabled = false
	ring.Texture = textures .. "explosion01_shockwave_main.dds"
	ring.Color = ColorSequence.new(ivory, amber)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.Speed, ring.Lifetime = NumberRange.new(0.01), NumberRange.new(0.36)
	ring.Size = NumberSequence.new(0.8, if heavy then 13 else 7)
	ring.Transparency = NumberSequence.new(0.1, 1)
	ring.LightEmission = 0.55
	ring.Parent = attachment
	ring:Emit(1)
	burst(point, textures .. "sparkles_main.dds", ColorSequence.new(ivory, amber), if heavy then 24 else 12,
		NumberSequence.new(0.4, 0), NumberRange.new(9, 19), NumberRange.new(0.2, 0.45), 0.6)
	task.delay(0.04, function()
		if point.Parent then
			burst(point, textures .. "smoke_main.dds", ColorSequence.new(amber:Lerp(dark, 0.65), dark),
				if heavy then 8 else 4, NumberSequence.new(0.6, if heavy then 3.8 else 2.1),
				NumberRange.new(3, 7), NumberRange.new(0.4, 0.7), 0)
		end
	end)
	if not preview then camera.ShakeOnce(if heavy then 0.85 else 0.45, 15, 0.02, 0.22, target) end
end

function VFX.Play(parent: Instance, pose: CFrame, target: Vector3, landed: boolean, preview: boolean,
	heavy: boolean?, caster: Model?)
	local slam = heavy == true
	local floor = Vector3.new(target.X, pose.Position.Y - 2.96, target.Z)
	if slam then target = floor end
	if landed and not preview then impact(parent, target, slam, false) return end
	if caster then
		caster:SetAttribute("HornedFighterSlam", slam)
		caster:SetAttribute("HornedFighterCast", os.clock())
	end
	-- El radio y el tiempo corresponden a la validación del servidor.
	local warning = Instance.new("ParticleEmitter")
	warning.Enabled = false
	warning.Texture = textures .. "explosion01_shockwave_main.dds"
	warning.Color = ColorSequence.new(amber, ivory)
	warning.Size = NumberSequence.new(config.HitRadius * 2)
	warning.Speed = NumberRange.new(0.01)
	warning.Lifetime = NumberRange.new(config.StrikeTime)
	warning.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	warning.LightEmission = 0.45
	warning.Parent = anchor(parent, CFrame.new(floor))
	warning:Emit(1)
	local start = pose:PointToWorldSpace(if slam then Vector3.new(0, 2, -1) else Vector3.new(1.8, 0.3, -0.7))
	local charge = anchor(parent, CFrame.new(start))
	burst(charge, textures .. "forcefield_vortex_main.dds", ColorSequence.new(ivory, amber), 2,
		NumberSequence.new(if slam then 4 else 2.3, 0), NumberRange.new(0), NumberRange.new(0.38), 0.5)
	local trails: { { Part: Part, Layers: { Trail } } } = {}
	for _ = 1, (if slam then 1 else 3) do
		local tip = anchor(parent, CFrame.new(start))
		local layers: {Trail} = {}
		for layer = 1, 2 do
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			local width = (if slam then 0.55 else 0.28) * (if layer == 1 then 1 else 0.38)
			a.Position, b.Position = Vector3.yAxis * width, -Vector3.yAxis * width
			a.Parent, b.Parent = tip, tip
			local trail = Instance.new("Trail")
			trail.Attachment0, trail.Attachment1 = a, b
			trail.FaceCamera = true
			trail.Lifetime = 0.24
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Transparency = NumberSequence.new(0.12, 1)
			trail.Color = if layer == 1 then ColorSequence.new(amber, dark) else ColorSequence.new(ivory, amber)
			trail.LightEmission = if layer == 1 then 0 else 0.65
			trail.Parent = tip
			table.insert(layers, trail)
		end
		table.insert(trails, {Part = tip, Layers = layers})
	end
	local elapsed = 0
	local connection: RBXScriptConnection
	connection = RunService.RenderStepped:Connect(function(dt)
		if not parent.Parent or (caster and not caster:IsDescendantOf(workspace)) then
			connection:Disconnect()
			parent:Destroy()
			return
		end
		elapsed += dt
		local t = math.clamp((elapsed - 0.28) / (config.StrikeTime - 0.28), 0, 1)
		for i, trail in trails do
			local offset = (i - (#trails + 1) / 2) * 0.6
			local arc = math.sin(t * math.pi)
			trail.Part.Position = start:Lerp(target, t)
				+ pose.RightVector * (offset * arc + (if slam then 0 else math.sin(t * math.pi * 2) * 1.4))
				+ Vector3.yAxis * (arc * (if slam then 4 else 1.1 + offset))
		end
		if t >= 1 then
			connection:Disconnect()
			for _, trail in trails do
				for _, layer in trail.Layers do layer.Enabled = false end
				Debris:AddItem(trail.Part, 0.3)
			end
			if preview and landed then impact(parent, target, slam, true) end
		end
	end)
end

return VFX
