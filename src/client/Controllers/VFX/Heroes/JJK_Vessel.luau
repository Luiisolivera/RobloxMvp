--!strict
-- El servidor ya resolvió los blancos. Los anclajes invisibles sólo mueven luz, haces y partículas.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local thirdParty = ReplicatedStorage:WaitForChild("ThirdParty")
local spr = require(thirdParty:WaitForChild("spr"))
local CameraShaker = require(thirdParty:WaitForChild("CameraShaker"))

local VFX = {}
local player = Players.LocalPlayer
-- El módulo externo está escrito en Lua. Acotamos su interfaz pública en este límite.
type Shake = {
	Update: (self: Shake, dt: number) -> CFrame,
	ShakeOnce: (self: Shake, strength: number, roughness: number, rise: number, fall: number, position: Vector3, rotation: Vector3) -> (),
}
local shaker: Shake = (CameraShaker.new :: any)(Enum.RenderPriority.Camera.Value, function() end)
local projectiles: { [number]: Part } = {}
local ICE = Color3.fromRGB(94, 214, 255)
local SCARLET = Color3.fromRGB(242, 28, 67)
local PEARL = Color3.fromRGB(255, 248, 230)
local INK = Color3.fromRGB(13, 12, 25)
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local GLOW = "rbxasset://textures/particles/explosion01_implosion_main.dds"
local VORTEX = "rbxasset://textures/particles/forcefield_vortex_main.dds"

function VFX.CameraOffset(dt: number): CFrame
	return shaker:Update(dt)
end

local function shake(position: Vector3, strength: number)
	local model = player.Character
	local root = model and model:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or player:GetAttribute("ReducedMotion") == true then
		return
	end
	local weight = math.clamp(1 - (position - root.Position).Magnitude / 36, 0, 1)
	if weight > 0 then
		shaker:ShakeOnce(strength * weight * (if UserInputService.TouchEnabled then 0.5 else 1),
			12, 0.02, 0.22, Vector3.zero, Vector3.one)
	end
end

local function anchor(cf: CFrame, lifetime: number): Part
	local host = Instance.new("Part")
	host.Name = "VesselFX"
	host.Size = Vector3.one * 0.1
	host.Anchored = true
	host.Transparency = 1
	host.CanCollide, host.CanTouch, host.CanQuery, host.CastShadow = false, false, false, false
	host.CFrame = cf
	host.Parent = workspace
	Debris:AddItem(host, lifetime)
	return host
end

local function point(parent: Instance, position: Vector3): Attachment
	local a = Instance.new("Attachment")
	a.Position = position
	a.Parent = parent
	return a
end

local function pulse(parent: Attachment, color: Color3)
	local light = Instance.new("PointLight")
	light.Color, light.Brightness, light.Range = color, 3.5, 5
	light.Parent = parent
	spr.target(light, 0.94, 4.5, { Brightness = 0, Range = 12 })
	light.Destroying:Once(function()
		spr.stop(light)
	end)
	Debris:AddItem(light, 0.55)
end

local function layer(parent: Attachment, name: string, texture: string, color: Color3, size: number, life: number): ParticleEmitter
	local p = Instance.new("ParticleEmitter")
	p.Name, p.Texture, p.Enabled = name, texture, false
	p.LightInfluence = 0
	p.LightEmission = if color == INK then 0 else 0.58
	p.Color = ColorSequence.new(color)
	p.Size = NumberSequence.new(size, 0)
	p.Transparency = NumberSequence.new(0.06, 1)
	p.Speed = NumberRange.new(0.001)
	p.Lifetime = NumberRange.new(life)
	p.Rotation = NumberRange.new(-180, 180)
	p.Parent = parent
	return p
end

local function burst(p: ParticleEmitter, count: number)
	p:SetAttribute("EmitCount", count)
	p:Emit(count)
end

local function ripple(parent: Attachment, color: Color3, size: number)
	local ring = layer(parent, "Ripple", RING, color, size, 0.28)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.6),
		NumberSequenceKeypoint.new(0.46, size * 0.8),
		NumberSequenceKeypoint.new(1, size),
	})
	burst(ring, 1)
end

-- Una línea ancha oscura sostiene al filo claro contra suelos brillantes.
local function ribbon(a: Attachment, b: Attachment, color: Color3, width: number, curve: number, fade: number)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Segments = if curve == 0 then 3 else 22
	beam.CurveSize0, beam.CurveSize1 = curve, -curve
	beam.Width0, beam.Width1 = width, width * 0.15
	beam.FaceCamera, beam.LightInfluence = true, 0
	beam.LightEmission = if color == INK then 0 else 0.65
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(0.03, 0.28)
	beam.Parent = a
	if fade > 0 then
		TweenService:Create(beam, TweenInfo.new(fade, Enum.EasingStyle.Quad), { Width0 = 0, Width1 = 0 }):Play()
	end
end

local function impact(pos: Vector3, color: Color3, size: number)
	local center = point(anchor(CFrame.new(pos), 0.65), Vector3.zero)
	local backing = layer(center, "Ink", GLOW, INK, size * 1.35, 0.2)
	backing.ZOffset = -0.25
	burst(backing, 1)
	local flare = layer(center, "Flare", SPARK, PEARL, size, 0.11)
	flare.Brightness = 5
	flare.ZOffset = 0.25
	burst(flare, 2)
	local sparks = layer(center, "Splinters", GLOW, color, 0.85, 0.28)
	sparks.Color = ColorSequence.new(PEARL, color)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Rotation = NumberRange.new(-90)
	sparks.Squash = NumberSequence.new(-1.6, 0)
	sparks.Speed, sparks.Drag = NumberRange.new(20, 42), 11
	sparks.SpreadAngle = Vector2.new(180, 180)
	burst(sparks, if size > 5 then 12 else 5)
	if size > 5 then
		ripple(center, color, size * 1.5)
		pulse(center, color)
	end
end

local function blackFlash(pos: Vector3)
	impact(pos, SCARLET, 9)
	local host = anchor(CFrame.new(pos), 0.38)
	for branch = 1, 5 do
		local angle = math.pi * 2 * branch / 5
		local dir = Vector3.new(math.cos(angle), 0.22, math.sin(angle))
		local side = dir:Cross(Vector3.yAxis)
		local first = point(host, Vector3.zero)
		for i = 1, 3 do
			local nextPoint = point(host, dir * (i * 2.2) + side * (if i % 2 == 0 then -0.8 else 0.7))
			ribbon(first, nextPoint, SCARLET, 0.92, 0, 0.22)
			ribbon(first, nextPoint, INK, 0.55, 0, 0.26)
			first = nextPoint
		end
	end
	shake(pos, 0.72)
end

local function slash(pos: Vector3, direction: Vector3, width: number, color: Color3)
	local host = anchor(CFrame.lookAt(pos, pos + direction), 0.28)
	local a = point(host, Vector3.new(-width, -0.6, 0))
	local b = point(host, Vector3.new(width, 0.8, 0))
	a.Axis, b.Axis = -Vector3.zAxis, -Vector3.zAxis
	ribbon(a, b, INK, 0.92, width * 0.48, 0.2)
	ribbon(a, b, color, 0.57, width * 0.56, 0.16)
end

-- La estela muestra el alcance del puño sin sugerir que el impacto viaja como un proyectil.
local function punch(origin: Vector3, endpoint: Vector3, aim: Vector3)
	local delta = endpoint - origin
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local dir = if flat.Magnitude > 0.1 then flat.Unit else aim
	slash(origin + dir * math.min(2.6, flat.Magnitude), dir, 2.3, ICE)
	if flat.Magnitude > 3 then
		local host = anchor(CFrame.lookAt(origin, origin + dir), 0.17)
		local start = point(host, Vector3.new(0.55, 0.2, -1.6))
		local finish = point(host, Vector3.new(0, delta.Y, -flat.Magnitude))
		ribbon(start, finish, INK, 0.62, 0.6, 0.14)
		ribbon(start, finish, ICE, 0.38, 0.6, 0.11)
	end
end

local function launch(data: { [string]: any })
	local id, radius = data.CastId, data.Radius
	local lifetime = data.Range / data.Speed
	local dir, origin = data.Direction, data.Origin
	local host = anchor(CFrame.lookAt(origin, origin + dir), lifetime + 0.2)
	projectiles[id] = host
	host.Destroying:Once(function()
		projectiles[id] = nil
	end)
	local a = point(host, Vector3.new(-radius, -0.55, 0))
	local b = point(host, Vector3.new(radius, 0.55, 0))
	a.Axis, b.Axis = -Vector3.zAxis, -Vector3.zAxis
	ribbon(a, b, SCARLET, 0.78, radius * 0.65, 0)
	ribbon(a, b, PEARL, 0.37, radius * 0.75, 0)
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Color = ColorSequence.new(SCARLET, INK)
	trail.LightEmission = 0.44
	trail.Texture = GLOW
	trail.Lifetime = 0.085
	trail.Transparency = NumberSequence.new(0.24, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Parent = host
	TweenService:Create(host, TweenInfo.new(lifetime, Enum.EasingStyle.Linear),
		{ CFrame = host.CFrame + dir * data.Range }):Play()
end

local function clearAura(root: BasePart, key: string)
	local old = root:FindFirstChild("Vessel" .. key)
	if old then
		old:Destroy()
	end
	if key == "Possession" then
		clearAura(root, "Shrine")
	end
end

local function aura(character: Model, root: BasePart, key: string, endsAt: number)
	clearAura(root, key)
	local duration = endsAt - workspace:GetServerTimeNow()
	if duration <= 0 then
		return
	end
	local guard, shrine = key == "Guard", key == "Shrine"
	local color = if guard then ICE else SCARLET
	local center = point(root, if shrine then Vector3.new(0, -2.55, 0) else Vector3.zero)
	center.Name = "Vessel" .. key
	Debris:AddItem(center, duration)
	local size = if shrine then 12 elseif guard then 5.5 else 6.4
	local auraLayer = layer(center, "Seal", if guard then RING else VORTEX, color, size, 0.85)
	auraLayer.Orientation = if shrine then Enum.ParticleOrientation.VelocityPerpendicular else Enum.ParticleOrientation.FacingCamera
	auraLayer.RotSpeed = NumberRange.new(36, 60)
	auraLayer.Size = NumberSequence.new(size * 0.78, size)
	auraLayer.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.4, 0.32), NumberSequenceKeypoint.new(1, 1),
	})
	auraLayer.LockedToPart, auraLayer.Rate, auraLayer.Enabled = true, 3.2, true
	ripple(center, color, size * 1.5)
	pulse(center, color)
	if key == "Possession" then
		local highlight = Instance.new("Highlight")
		highlight.Adornee = character
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.FillColor, highlight.OutlineColor = INK, SCARLET
		highlight.FillTransparency, highlight.OutlineTransparency = 0.36, 0.08
		highlight.Parent = center
		-- El visor se enciende localmente. No se reemplaza el rig ni se reinician animaciones.
		local details = character:FindFirstChild("CustomLook")
		if details then
			for _, part in ipairs(details:GetChildren()) do
				if part:IsA("BasePart") and (part.Name == "Visor" or part.Name == "Piping" or part.Name == "ThreadF" or part.Name == "ThreadB") then
					local original = part.Color
					part.Color = SCARLET
					center.Destroying:Once(function()
						if part.Parent then
							part.Color = original
						end
					end)
				end
			end
		end
		impact(root.Position, SCARLET, 8)
		shake(root.Position, 0.54)
	elseif shrine then
		-- Dos triángulos finos en el suelo dejan libre el centro y los avisos de jefes.
		for i = 1, 6 do
			local angle = math.pi * i / 3
			local other = angle + math.pi * 2 / 3
			local a = point(center, Vector3.new(math.cos(angle), 0, math.sin(angle)) * 5)
			local b = point(center, Vector3.new(math.cos(other), 0, math.sin(other)) * 5)
			ribbon(a, b, SCARLET, 0.13, 0, 0)
		end
	end
end

function VFX.Handle(data: { [string]: any })
	local action = data.Action
	if action == "CutEnd" then
		local host = projectiles[data.CastId]
		if host then
			projectiles[data.CastId] = nil
			host:Destroy()
		end
	elseif action == "Cut" then
		launch(data)
	elseif action == "RoomCut" then
		local cam = workspace.CurrentCamera
		for _, pos in ipairs(data.Positions) do
			if cam then
				local _, onScreen = cam:WorldToViewportPoint(pos)
				if not onScreen then
					continue
				end
			end
			slash(pos, data.Direction, 3, SCARLET)
		end
	elseif action == "Punch" then
		punch(data.Origin, data.Position, data.Direction)
	elseif action == "Slice" then
		slash(data.Position, data.Direction, 3.2, PEARL)
	elseif action == "Strike" then
		impact(data.Position, ICE, 3.6)
	elseif action == "Echo" then
		impact(data.Position, ICE, 6.5)
	elseif action == "Flash" then
		blackFlash(data.Position)
	else
		local character = data.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then
			return
		end
		if action == "Start" then
			aura(character, root, data.Effect, data.EndsAt)
		elseif action == "End" then
			clearAura(root, data.Effect)
		elseif action == "Reset" then
			clearAura(root, "Guard")
			clearAura(root, "Possession")
		end
	end
end

return VFX
