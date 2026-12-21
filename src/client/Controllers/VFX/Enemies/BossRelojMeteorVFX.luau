--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage.Shared.Configs.BossRelojConfig)
local move = Config.Moves.Meteoros
local spr = require(ReplicatedStorage.ThirdParty.spr)

local Meteor = {}
local violet = Color3.fromRGB(166, 71, 255)
local lilac = Color3.fromRGB(236, 185, 255)
local red = Color3.fromRGB(255, 45, 68)
local brightRed = Color3.fromRGB(255, 101, 115)
local soot = Color3.fromRGB(25, 13, 36)
local stars = "rbxasset://textures/particles/sparkles_main.dds"
local smoke = "rbxasset://textures/particles/smoke_main.dds"
local softRing = "rbxasset://textures/particles/explosion01_shockwave_main.dds"

local function part(parent, name, point)
	local p = Instance.new("Part")
	p.Name, p.Position = name, point
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.CastShadow, p.Transparency = false, 1
	p.Parent = parent
	return p
end

local function point(host, offset)
	local a = Instance.new("Attachment")
	a.Position, a.Parent = offset, host
	return a
end

local function beam(host, a, b, width, color, alpha)
	local strip = Instance.new("Beam")
	strip.Attachment0, strip.Attachment1 = a, b
	strip.Width0, strip.Width1 = width, width
	strip.FaceCamera, strip.LightEmission, strip.LightInfluence = true, .68, 0
	strip.Color, strip.Transparency = ColorSequence.new(color), NumberSequence.new(alpha)
	strip.Parent = host
	return strip
end

local function perimeter(host, radius, steps, width, tint, alpha)
	local points, strips = {}, {}
	for i = 1, steps do
		local angle = i * math.tau / steps
		points[i] = point(host, Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius))
	end
	for i, a in points do
		strips[i] = beam(host, a, points[i % steps + 1], width, tint, alpha)
	end
	return strips, points
end

local function warning(parent, location, low)
	local host = part(parent, "AvisoMeteoro", location + Vector3.yAxis * .20)
	local outline = perimeter(host, move.radius, if low then 24 else 36, .26, red, .06)
	for i = -2, 2 do
		local offset = i * 1.8
		local span = math.sqrt(move.radius ^ 2 - offset ^ 2) * .85
		beam(host, point(host, Vector3.new(-span, 0, offset)), point(host, Vector3.new(span, 0, offset)),
			.13, red, .63)
	end
	for i = 0, 3 do
		local dir = CFrame.Angles(0, i * math.pi / 2, 0).LookVector
		beam(host, point(host, dir * (move.radius - 1.45)), point(host, dir * (move.radius - .16)),
			.31, brightRed, .1)
	end
	return host, outline
end

local function emit(host, texture, amount, color, endColor, size, speed, life, glow)
	local e = Instance.new("ParticleEmitter")
	e.Texture, e.Enabled, e.Rate = texture, false, 0
	e.Color, e.Lifetime = ColorSequence.new(color, endColor), life
	e.Speed, e.Acceleration, e.Drag = speed, -Vector3.yAxis * 18, 4
	e.EmissionDirection, e.SpreadAngle = Enum.NormalId.Top, Vector2.new(65, 65)
	e.Rotation, e.RotSpeed = NumberRange.new(-180, 180), NumberRange.new(-115, 115)
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * .25),
		NumberSequenceKeypoint.new(.18, size),
		NumberSequenceKeypoint.new(1, size * .45),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, .10),
		NumberSequenceKeypoint.new(.30, .22),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = glow
	e.LightInfluence = if texture == smoke then .65 else 0
	e.Parent = host
	if amount > 0 then e:Emit(amount) end
	return e
end

local function projectile(parent, data, ground, elapsed, low)
	local landing = ground + Vector3.yAxis * 2.55
	local sky = ground + Config.Unpack(data.drift) + Vector3.yAxis * data.height
	local progress = math.clamp(elapsed / move.fall, 0, 1)
	local sphere = part(parent, "MeteoroOscuro", sky:Lerp(landing, progress ^ 2))
	sphere.Size, sphere.Shape = Vector3.one * 5.1, Enum.PartType.Ball
	sphere.Material, sphere.Color, sphere.Transparency = Enum.Material.Slate, soot, 0
	local lateral = (landing - sky).Unit:Cross(Vector3.zAxis).Unit
	local halo = emit(sphere, stars, 2, lilac, violet, 7.1, NumberRange.new(0), NumberRange.new(.24, .33), .72)
	halo.LockedToPart, halo.Rate, halo.Enabled = true, if low then 10 else 21, true
	local ember = emit(sphere, smoke, 1, violet, soot, 4.3, NumberRange.new(2, 5), NumberRange.new(.22, .45), .20)
	ember.Rate, ember.Enabled = if low then 9 else 18, true
	for i = 1, if low then 1 else 2 do
		local trail = Instance.new("Trail")
		local width = if i == 1 then 1.25 else 2.85
		trail.Attachment0, trail.Attachment1 = point(sphere, -lateral * width), point(sphere, lateral * width)
		trail.Color = ColorSequence.new(if i == 1 then lilac else violet, soot)
		trail.Texture, trail.FaceCamera = stars, true
		trail.Lifetime, trail.MinLength = if i == 1 then .16 else .31, .08
		trail.WidthScale = NumberSequence.new(1, .04)
		trail.Transparency = NumberSequence.new(if i == 1 then .16 else .38, 1)
		trail.LightEmission, trail.Parent = if i == 1 then .88 else .42, sphere
	end
	local tween = TweenService:Create(sphere, TweenInfo.new(math.max(.02, move.fall - elapsed),
		Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = landing })
	tween:Play()
	return sphere, tween
end

local function impact(parent, location, low, near)
	local host = part(parent, "ImpactoMeteoro", location + Vector3.yAxis * .28)
	emit(host, stars, if low then 10 else 21, lilac, violet, 2.9, NumberRange.new(16, 44), NumberRange.new(.22, .53), .94)
	emit(host, smoke, if low then 5 else 11, Color3.fromRGB(129, 53, 178), soot, 7.5,
		NumberRange.new(8, 19), NumberRange.new(.32, .68), .16)
	if not low then
		local pulse = emit(host, softRing, 0, lilac, violet, 7, NumberRange.new(0), NumberRange.new(.26), .78)
		pulse.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp
		pulse:Emit(1)
	end
	local strips, points = perimeter(host, 1.85, if low then 16 else 24, .30, violet, .12)
	for _, p in points do
		TweenService:Create(p, TweenInfo.new(.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Position = p.Position.Unit * (move.radius + .5) }):Play()
	end
	task.delay(.15, function()
		if host.Parent then
			for _, strip in strips do strip.Transparency = NumberSequence.new(.74) end
		end
	end)
	task.delay(.29, function()
		if host.Parent then
			for _, strip in strips do strip:Destroy() end
		end
	end)
	if near then
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range = violet, 5.0, 19
		light.Parent = host
		spr.target(light, 1, 3.7, { Brightness = 0 })
		host.Destroying:Once(function() spr.stop(light) end)
	end
	Debris:AddItem(host, .78)
end

function Meteor.Clear(entries)
	for _, entry in entries do
		if entry.tween then entry.tween:Cancel(); entry.tween:Destroy() end
	end
end

function Meteor.Update(entries, parent, cast, elapsed, observer, low)
	local nearest
	for i, hitTime in move.hits do
		local lead = hitTime - elapsed
		if lead > move.warning then continue end
		for j, data in cast.meteors[i] do
			local key = i * move.perWave + j
			local entry = entries[key]
			if not entry then
				entry = {}
				entries[key] = entry
			end
			local ground = Config.Unpack(data.point)
			if lead <= 0 then
				if not entry.spent then
					entry.spent = true
					if entry.tween then entry.tween:Cancel(); entry.tween:Destroy(); entry.tween = nil end
					if entry.sphere then entry.sphere:Destroy(); entry.sphere = nil end
					if entry.warning then entry.warning:Destroy(); entry.warning = nil end
					if lead >= -.18 then
						local range = if observer then Config.Flat(observer - ground).Magnitude else math.huge
						impact(parent, ground, low, range <= 24)
						if range <= 24 and (not nearest or range < nearest.range) then
							nearest = { point = ground, range = range }
						end
					end
				end
			else
				if not entry.warning then entry.warning, entry.outline = warning(parent, ground, low) end
				if not entry.urgent and lead <= .30 then
					entry.urgent = true
					for _, strip in entry.outline do
						strip.Width0, strip.Width1 = .46, .46
						strip.Color = ColorSequence.new(brightRed)
					end
				end
				if not entry.sphere and lead <= move.fall then
					entry.sphere, entry.tween = projectile(parent, data, ground, move.fall - lead, low)
				end
			end
		end
	end
	return nearest and nearest.point
end

return Meteor
