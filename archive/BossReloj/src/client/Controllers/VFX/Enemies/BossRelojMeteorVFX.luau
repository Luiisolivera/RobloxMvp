local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local Config = require(ReplicatedStorage.Shared.Configs.BossRelojConfig)
local move = Config.Moves.Meteoros
local spr = require(ReplicatedStorage.ThirdParty.spr)

local Meteor = {}
local violet = Color3.fromRGB(176, 102, 255)
local flame = Color3.fromRGB(131, 53, 220)
local lilac = Color3.fromRGB(231, 199, 255)
local soot = Color3.fromRGB(36, 19, 52)
local stars = "rbxasset://textures/particles/sparkles_main.dds"
local smoke = "rbxasset://textures/particles/smoke_main.dds"
local fire = "rbxasset://textures/particles/fire_main.dds"
local fragment = "rbxasset://textures/particles/SquareParticle.png"
local sparks = "rbxasset://textures/particles/fire_sparks_main.dds"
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

-- Four cubic curves keep each circle smooth without dozens of Beam instances.
local function circle(host, width, tint, segments)
	local points, strips = {}, {}
	for i = 1, 4 do points[i] = point(host, Vector3.zero) end
	for i = 1, segments do
		strips[i] = beam(host, points[i], points[i % 4 + 1], width, tint, 0)
		strips[i].Segments = 9
	end
	return { points = points, strips = strips, width = width }
end

local function shapeCircle(ring, radius, angle, alpha, width)
	for i, attachment in ring.points do
		local theta = angle + (i - 1) * math.pi / 2
		local radial = Vector3.new(math.cos(theta), 0, math.sin(theta))
		local tangent = Vector3.new(-radial.Z, 0, radial.X)
		attachment.CFrame = CFrame.fromMatrix(radial * radius, tangent, Vector3.yAxis)
	end
	local curve = radius * .552285
	local transparency = NumberSequence.new(alpha)
	for _, strip in ring.strips do
		strip.CurveSize0, strip.CurveSize1 = curve, curve
		strip.Width0, strip.Width1 = width or ring.width, width or ring.width
		strip.Transparency = transparency
	end
end

local function warning(parent, location)
	local host = part(parent, "AvisoMeteoro", location + Vector3.yAxis * .20)
	local outline = circle(host, .26, violet, 4)
	shapeCircle(outline, move.radius, 0, .06)
	return host, outline, circle(host, .18, lilac, 4)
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

local function projectile(parent, sky, landing, low)
	local sphere = part(parent, "MeteoroOscuro", sky)
	sphere.Size, sphere.Shape = Vector3.one * 5.1, Enum.PartType.Ball
	sphere.Material, sphere.Color, sphere.Transparency = Enum.Material.Basalt, soot, 0
	local lateral = (landing - sky).Unit:Cross(Vector3.zAxis).Unit
	local halo = emit(sphere, sparks, 3, lilac, violet, 6.4, NumberRange.new(0), NumberRange.new(.24, .33), .92)
	halo.LockedToPart, halo.Rate, halo.Enabled = true, if low then 10 else 21, true
	local ember = emit(sphere, fire, 4, lilac, flame, 6.7, NumberRange.new(1, 3), NumberRange.new(.17, .31), .85)
	ember.Acceleration, ember.LockedToPart = Vector3.yAxis * 9, true
	ember.Rate, ember.Enabled = if low then 20 else 42, true
	for i = 1, if low then 1 else 2 do
		local trail = Instance.new("Trail")
		local width = if i == 1 then 1.25 else 2.85
		trail.Attachment0, trail.Attachment1 = point(sphere, -lateral * width), point(sphere, lateral * width)
		trail.Color = ColorSequence.new(if i == 1 then lilac else violet, soot)
		trail.Texture, trail.FaceCamera = if i == 1 then stars else fire, true
		trail.Lifetime, trail.MinLength = if i == 1 then .16 else .31, .08
		trail.WidthScale = NumberSequence.new(1, .04)
		trail.Transparency = NumberSequence.new(if i == 1 then .16 else .38, 1)
		trail.LightEmission, trail.Parent = if i == 1 then .88 else .42, sphere
	end
	return sphere
end

local function impact(parent, location, low, near, lastWave)
	local host = part(parent, "ImpactoMeteoro", location + Vector3.yAxis * .28)
	emit(host, stars, 1, lilac, violet, 9, NumberRange.new(0), NumberRange.new(.11), 1)
	emit(host, fire, if low then 5 else 11, lilac, flame, 7, NumberRange.new(9, 22), NumberRange.new(.21, .43), .86)
	emit(host, stars, if low then 10 else 21, violet, soot, 1.7, NumberRange.new(15, 37), NumberRange.new(.32, .62), .84)
	local debris = emit(host, fragment, if low then 5 else 12, flame, soot, 1.25,
		NumberRange.new(10, 24), NumberRange.new(.38, .85), .12)
	debris.Acceleration, debris.Drag = -Vector3.yAxis * 48, 1
	emit(host, smoke, if low then 5 else 11, flame, soot, 7.5, NumberRange.new(8, 19),
		if lastWave then NumberRange.new(.62, 1.32) else NumberRange.new(.32, .78), .12)
	local wave = emit(host, softRing, 0, violet, flame, 1, NumberRange.new(.001), NumberRange.new(.32), .85)
	wave.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	wave.Acceleration, wave.SpreadAngle = Vector3.zero, Vector2.zero
	wave.Rotation, wave.RotSpeed = NumberRange.new(0), NumberRange.new(0)
	wave.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.7),
		NumberSequenceKeypoint.new(.75, move.radius * 2),
		NumberSequenceKeypoint.new(1, move.radius * 2),
	})
	wave:Emit(1)
	if lastWave then
		task.delay(.75, function()
			if host.Parent then
				emit(host, fire, if low then 2 else 4, violet, soot, 3.2,
					NumberRange.new(1, 5), NumberRange.new(.25, .6), .62)
			end
		end)
	end
	if near then
		local light = Instance.new("PointLight")
		light.Color, light.Brightness, light.Range = violet, 5.0, 19
		light.Parent = host
		spr.target(light, 1, 3.7, { Brightness = 0 })
		host.Destroying:Once(function() spr.stop(light) end)
	end
	Debris:AddItem(host, if lastWave then 1.46 else .85)
end

local portalFractions = { 0, .40, .75 }
local function updatePortal(portals, parent, index, sky, landing, lead, low)
	local fraction = portalFractions[index]
	local age = move.portalLead - lead - (index - 1) * .06
	if age < 0 then return end
	local crossTime = move.fall * (math.sqrt(fraction) - 1)
	local sinceCross = -lead - crossTime
	local fade = math.clamp(sinceCross / .25, 0, 1)
	local portal = portals[index]
	if fade >= 1 then
		if portal then portal.host:Destroy(); portals[index] = nil end
		return
	end
	if not portal then
		local host = part(parent, "PortalMeteoro", sky:Lerp(landing, fraction))
		portal = { host = host, border = circle(host, .46, violet, 4),
			arc = if low then nil else circle(host, .24, lilac, 3) }
		if index == 1 and age < .16 then
			emit(host, stars, 1, lilac, violet, 9.2, NumberRange.new(0), NumberRange.new(.11), .9)
		end
		portals[index] = portal
	end
	local opened = 1 - (1 - math.clamp(age / .16, 0, 1)) ^ 3
	local radius = (4 - (index - 1) * .5) * (.18 + .82 * opened) * (1 + fade * .48)
	shapeCircle(portal.border, radius, 0, .09 + .91 * fade)
	if portal.arc then
		shapeCircle(portal.arc, radius * .85, age * (if index % 2 == 0 then -5 else 5), .24 + .76 * fade)
	end
end

function Meteor.Charge(parent, origin, t, low, corona)
	if t >= 1.53 then
		if corona then corona.host:Destroy() end
		return nil
	end
	if not corona then
		local host = part(parent, "CoronaMeteoro", origin + Vector3.yAxis * .25)
		corona = { host = host, outer = circle(host, .36, violet, 4), inner = circle(host, .19, lilac, 3) }
		local motes = emit(host, stars, 0, lilac, flame, 1.4, NumberRange.new(5, 14), NumberRange.new(.38, .85), .83)
		motes.Acceleration = Vector3.yAxis * 10
		motes.Shape, motes.ShapeStyle = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Surface
		host.Size = Vector3.new(8, .1, 8)
		motes.Rate, motes.Enabled = if low then 12 else 28, true
		local fragments = emit(host, fragment, 0, violet, soot, .95,
			NumberRange.new(2, 5), NumberRange.new(.42, .7), .26)
		fragments.Shape, fragments.Acceleration = Enum.ParticleEmitterShape.Disc, Vector3.yAxis * 14
		fragments.Rate, fragments.Enabled = if low then 5 else 12, true
	end
	local rise = math.clamp((t - .20) / 1.33, 0, 1)
	corona.host.Position = origin + Vector3.yAxis * (.25 + 9 * rise ^ 2)
	shapeCircle(corona.outer, 2 + 3.8 * rise, t, .20 + .8 * rise ^ 3)
	shapeCircle(corona.inner, 1.4 + 2.9 * rise, -t * 4, .35 + .65 * rise ^ 3)
	return corona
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
					if entry.sphere then entry.sphere:Destroy(); entry.sphere = nil end
					if entry.warning then entry.warning:Destroy(); entry.warning = nil end
					for _, portal in entry.portals or {} do portal.host:Destroy() end
					entry.portals = nil
					if lead >= -.18 then
						local range = if observer then Config.Flat(observer - ground).Magnitude else math.huge
						impact(parent, ground, low, range <= 24, i == #move.hits)
						if range <= 24 and (not nearest or range < nearest.range) then
							nearest = { point = ground, range = range }
						end
					end
				end
			else
				if not entry.warning then entry.warning, entry.outline, entry.timer = warning(parent, ground) end
				shapeCircle(entry.timer, .5 + (move.radius - .8) * lead / move.warning, 0, .46)
				if not entry.urgent and lead <= .30 then
					entry.urgent = true
					for _, strip in entry.outline.strips do
						strip.Width0, strip.Width1 = .46, .46
						strip.Color = ColorSequence.new(lilac)
					end
				end
				if lead <= move.portalLead then
					local landing = ground + Vector3.yAxis * 2.55
					local sky = ground + Config.Unpack(data.drift) + Vector3.yAxis * data.height
					local progress = math.clamp(1 - lead / move.fall, 0, 1)
					entry.portals = entry.portals or {}
					for index = 1, if low then 1 else 3 do
						updatePortal(entry.portals, parent, index, sky, landing, lead, low)
					end
					if lead <= move.fall then
						if not entry.sphere then entry.sphere = projectile(parent, sky, landing, low) end
						entry.sphere.Position = sky:Lerp(landing, progress ^ 2)
					end
				end
			end
		end
	end
	return nearest and nearest.point
end

return Meteor
