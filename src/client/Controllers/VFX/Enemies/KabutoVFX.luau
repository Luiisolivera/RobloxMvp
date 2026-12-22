--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local spr = require(ReplicatedStorage.ThirdParty.spr)
local CameraController = require(script.Parent.Parent.Parent.CameraController)
local config = require(ReplicatedStorage.Shared.Configs.KabutoConfig)
local profile = require(ReplicatedStorage.Shared.Configs.EnemyAttackVFXConfig).Kabuto
local KabutoVFX = {}
local textures = "rbxasset://textures/particles/"
local ring = "explosion01_shockwave_main.dds"
local glow = "explosion01_implosion_main.dds"
local pearl, violet = profile.Accent, profile.Primary
local ruby = Color3.fromRGB(237, 49, 74)
local ink = Color3.fromRGB(42, 17, 62)
local up = Vector3.yAxis

local function anchor(parent: Instance, pos: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "SerpentAnchor"
	part.Size = Vector3.one * 0.05
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Position = pos
	part.Parent = parent
	return part
end

local function emit(part: Part, name: string, texture: string, color: ColorSequence,
	size: NumberSequence, life: number, count: number, speed: number, brightness: number)
	local e = Instance.new("ParticleEmitter")
	e.Name, e.Texture, e.Color = name, textures .. texture, color
	e.Enabled = false
	e.Size, e.Lifetime = size, NumberRange.new(life)
	e.Speed = NumberRange.new(speed * 0.7, speed)
	e.SpreadAngle = Vector2.new(150, 150)
	e.Drag = 6
	e.Rotation = NumberRange.new(-180, 180)
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.24, 0.16),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Brightness = brightness
	e.LightInfluence = if brightness < 1 then 0.65 else 0
	e.LightEmission = if brightness > 1 then 0.55 else 0
	if name == "Ripple" then
		e.SpreadAngle = Vector2.zero
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	elseif name == "Venom" then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = NumberSequence.new(-1.65, 0)
		e.Acceleration = -up * 21
	elseif name == "Mist" then
		e.RotSpeed = NumberRange.new(-80, 80)
		e.Acceleration = up * 5
		e.ZOffset = -0.8
	end
	e:SetAttribute("EmitCount", count)
	e.Parent = part
	e:Emit(count)
end

local function impact(parent: Instance, target: Vector3, right: Vector3)
	local part = anchor(parent, target)
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness = violet, 9, 5
	light.Parent = part
	spr.target(light, 1, 4, {Brightness = 0, Range = 14})
	light.Destroying:Once(function() spr.stop(light) end)
	CameraController.ShakeOnce(0.48, 14, 0.015, 0.19, target)
	emit(part, "Flash", "sparkles_main.dds", ColorSequence.new(pearl, ruby), NumberSequence.new(6, 0), 0.105, 2, 0, 6)
	for _, s in {-1, 1} do
		local wound = anchor(parent, target + right * (s * 0.48))
		emit(wound, "Bite", glow, ColorSequence.new(ruby, ink), NumberSequence.new(1.9, 0), 0.31, 1, 0, 2)
	end
	task.delay(0.04, function()
		if not part.Parent then return end
		emit(part, "Ripple", ring, ColorSequence.new(pearl, violet), NumberSequence.new(1.2, 8), 0.32, 1, 0.01, 2)
		emit(part, "Venom", glow, ColorSequence.new(violet, ink), NumberSequence.new(0.62, 0), 0.5, 19, 26, 1.4)
		emit(part, "Mist", "smoke_main.dds", ColorSequence.new(violet, ink), NumberSequence.new(1.6, 4), 0.75, 8, 9, 0.84)
	end)
end

local function trail(part: Part, name: string, width: number, life: number, color: ColorSequence, brightness: number): Trail
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = -up * width * 0.5, up * width * 0.5
	a.Parent, b.Parent = part, part
	local layer = Instance.new("Trail")
	layer.Name, layer.Attachment0, layer.Attachment1 = name, a, b
	layer.Texture = textures .. glow
	layer.TextureMode = Enum.TextureMode.Stretch
	layer.FaceCamera = true
	layer.MinLength, layer.Lifetime = 0.01, life
	layer.Color, layer.Brightness = color, brightness
	layer.LightEmission = if brightness > 1 then 0.4 else 0
	layer.WidthScale = NumberSequence.new(1, 0.08)
	layer.Transparency = NumberSequence.new(0, 1)
	layer.Parent = part
	return layer
end

function KabutoVFX.Play(parent: Instance, pose: CFrame, target: Vector3, landed: boolean, preview: boolean)
	-- La galería mira hacia +Z. En combate el origen es la raíz del R15.
	local offset = if preview then Vector3.new(2.08, 1.4, -1.56) else config.SerpentOffset
	local start = pose:PointToWorldSpace(offset)
	local right = pose.RightVector
	local charge = anchor(parent, start)
	local delayTime = if preview then 0.24 else 0
	emit(charge, "Focus", ring, ColorSequence.new(violet, pearl), NumberSequence.new(3, 0), delayTime + 0.08, 1, 0, 2)
	emit(charge, "Eye", glow, ColorSequence.new(ruby, violet), NumberSequence.new(1.35, 0), delayTime + 0.12, 1, 0, 3)
	task.delay(delayTime, function()
		if not parent.Parent then return end
		local heads: {Part} = {}
		local layers: {Trail} = {}
		local duration = if preview then 0.38 else config.StrikeTime
		for i = 1, profile.Count do
			local head = anchor(parent, start)
			heads[i] = head
			table.insert(layers, trail(head, "Shadow", 2.1, 0.29, ColorSequence.new(violet, ink), 0.9))
			table.insert(layers, trail(head, "Ivory", 0.94, 0.18, ColorSequence.new(pearl, violet), 3))
		end
		local t = 0
		local connection: RBXScriptConnection
		connection = RunService.RenderStepped:Connect(function(dt)
			if not parent.Parent then connection:Disconnect() return end
			t = math.min(1, t + dt / duration)
			local u = t * (0.55 + 0.45 * t)
			local arc = math.sin(u * math.pi)
			for i, head in ipairs(heads) do
				local s = if i == 1 then -1 else 1
				local sway = math.sin(2.5 * math.pi * u) * arc * 1.2
				head.Position = start:Lerp(target, u) + right * (sway + s * (arc * 1.4 + 0.46 * u))
					+ up * arc * (1.4 + 0.54 * s)
			end
			if t >= 1 then
				connection:Disconnect()
				for _, layer in layers do layer.Enabled = false end
				if landed then impact(parent, target, right) end
			end
		end)
	end)
end

return KabutoVFX
