--!strict
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("BossRelojConfig"))
local ThirdParty = ReplicatedStorage:WaitForChild("ThirdParty")
local spr = require(ThirdParty:WaitForChild("spr"))
local CameraShaker = require(ThirdParty:WaitForChild("CameraShaker"))
local Meteor = require(script.Parent:WaitForChild("BossRelojMeteorVFX"))
local cameraShake = CameraShaker.new(Enum.RenderPriority.Camera.Value, function() end)
local VFX = {}

local ice = Color3.fromRGB(218, 240, 255)
local blue = Color3.fromRGB(130, 155, 239)
local amber = Color3.fromRGB(255, 196, 107)
local dark = Color3.fromRGB(22, 21, 35)
local spark = "rbxasset://textures/particles/sparkles_main.dds"
local smoke = "rbxasset://textures/particles/smoke_main.dds"
local player = Players.LocalPlayer

local function lightSettings()
	local quality = UserSettings().GameSettings.SavedQualityLevel.Value
	return UserInputService.TouchEnabled or (quality > 0 and quality <= 3)
end

local function anchor(parent, position)
	local part = Instance.new("Part")
	part.Name = "VFX_Reloj"
	part.Size, part.Position = Vector3.one, position
	part.Anchored, part.Transparency = true, 1
	part.CanQuery, part.CanTouch, part.CanCollide = false, false, false
	part.Parent = parent
	Debris:AddItem(part, 12)
	return part
end

local function attachment(parent, worldPosition)
	local object = Instance.new("Attachment")
	object.Position = parent.CFrame:PointToObjectSpace(worldPosition)
	object.Parent = parent
	return object
end

local function line(a, b, parent, width, color, transparency)
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Width0, beam.Width1 = width, width
	beam.Color, beam.Transparency = ColorSequence.new(color), NumberSequence.new(transparency)
	beam.FaceCamera, beam.LightEmission, beam.LightInfluence = true, .55, 0
	beam.Parent = parent
	return beam
end

local function draw(parent, a, b, arena, width, color, opacity)
	-- Recorta los tramos que cruzan un borde de la arena.
	local aInside = Config.InArena(arena, a)
	local bInside = Config.InArena(arena, b)
	if not aInside and not bInside then
		local center = Config.Unpack(arena.center)
		local d = b - a
		local u = math.clamp((center - a):Dot(d) / math.max(d:Dot(d), 0.0001), 0, 1)
		local middle = a:Lerp(b, u)
		if not Config.InArena(arena, middle) then return end
		draw(parent, a, middle, arena, width, color, opacity)
		draw(parent, middle, b, arena, width, color, opacity)
		return
	end
	if aInside ~= bInside then
		local inside, outside = if aInside then a else b, if aInside then b else a
		for _ = 1, 9 do
			local middle = inside:Lerp(outside, .5)
			if Config.InArena(arena, middle) then inside = middle else outside = middle end
		end
		if aInside then b = inside else a = inside end
	end
	if (b - a).Magnitude < .04 then return end
	local first, last = attachment(parent, a), attachment(parent, b)
	if opacity < .55 then line(first, last, parent, width * 1.85, dark, .24).ZOffset = -0.03 end
	return line(first, last, parent, width, color, opacity)
end

local function ring(parent, center, radius, arena, danger, dashed, color, width)
	local count = if lightSettings() then 36 else 60
	local function point(index)
		local angle = index * math.tau / count
		return center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
	end
	for i = 0, count - 1 do
		local a, b = point(i), point(i + 1)
		if not danger or danger(a:Lerp(b, .5)) then
			if not dashed or i % 2 == 0 then
				draw(parent, a, b, arena, width, color, if dashed then .45 else .12)
			end
		end
	end
end

local function ticks(parent, center, radius, count, arena, clock)
	for i = 0, count - 1 do
		local angle = (i / count - .25) * math.tau
		local direction = Vector3.new(math.cos(angle), 0, math.sin(angle))
		clock[i + 1] = draw(parent, center + direction * (radius - 1.2), center + direction * (radius - .18), arena,
			if i % 3 == 0 then .27 else .17, ice, .27)
	end
end

local function hatch(parent, cast, index, center, radius, right, forward)
	local step = if lightSettings() then 4.5 else 3.3
	for x = -radius, radius, step do
		for z = -radius, radius, step do
			local a = center + right * x + forward * z
			local b = a + (right + forward) * (step * .47)
			if Config.Contains(cast, index, a) and Config.Contains(cast, index, b) then
				draw(parent, a, b, cast.arena, .13, blue, .68)
			end
		end
	end
end

local function marker(parent, cast, index, dashed, progress, clock)
	local move = Config.Moves[cast.move]
	local color = if dashed then blue else if progress > .80 then amber else ice
	local origin = Config.Unpack(cast.origin) + Vector3.yAxis * .22
	local front = Config.Unpack(cast.forward)
	local right = front:Cross(Vector3.yAxis)
	local width = if progress > .80 and not dashed then .43 else .27
	if cast.move == "Segundero" then
		local left, edge = origin - right * 4, origin + right * 4
		local along = front * move.length
		draw(parent, left, left + along, cast.arena, width, color, .12)
		draw(parent, edge, edge + along, cast.arena, width, color, .12)
		draw(parent, left, edge, cast.arena, width, color, .12)
		draw(parent, left + along, edge + along, cast.arena, width, color, .12)
		for z = 5, move.length - 2, 5 do
			local center = origin + front * z
			draw(parent, center - right * 2, center + front * 1.6, cast.arena, .17, color, .49)
			draw(parent, center + right * 2, center + front * 1.6, cast.arena, .17, color, .49)
		end
		return
	end
	if cast.move == "Eco" then
		local point = if index == 1 then cast.b else cast.a
		if not point then return end
		origin = Config.Unpack(point) + Vector3.yAxis * .22
	end
	local radius = if cast.move == "Medianoche" and index == 2 then move.inner else move.radius
	if cast.move == "Pendulo" then
		local side = if index == 1 then -1 else 1
		local limit = move.gap / 2
		local reach = math.sqrt(radius * radius - limit * limit)
		local a = origin + right * side * limit
		draw(parent, a - front * reach, a + front * reach, cast.arena, width, color, if dashed then .52 else .12)
		local centerAngle = if side == 1 then 0 else math.pi
		local span = math.acos(limit / radius)
		local previous
		for i = 0, 24 do
			local angle = centerAngle - span + 2 * span * i / 24
			local p = origin + (right * math.cos(angle) + front * math.sin(angle)) * radius
			if previous and (not dashed or i % 2 == 1) then
				draw(parent, previous, p, cast.arena, width, color, if dashed then .45 else .12)
			end
			previous = p
		end
	else
		ring(parent, origin, radius, cast.arena, nil, dashed, color, width)
		if cast.move == "Medianoche" and index == 1 then
			ring(parent, origin, move.inner, cast.arena, nil, false, color, width)
		end
		if cast.move == "Pulso" or cast.move == "Medianoche" then
			ticks(parent, origin, radius, 12, cast.arena, clock)
		elseif cast.move == "Eco" then
			for i = 1, if index == 1 then 1 else 2 do
				local mark = origin + Vector3.new((i - 1) * .8, 0, -radius + .7)
				draw(parent, mark, mark + Vector3.zAxis * 1.1, cast.arena, .33, color, .15)
			end
		end
	end
	if not dashed then hatch(parent, cast, index, origin, radius, right, front) end
end

local function emitter(parent, texture, count, size, lowSpeed, highSpeed, tint)
	local object = Instance.new("ParticleEmitter")
	object.Texture, object.Enabled, object.Rate = texture, false, 0
	object.EmissionDirection, object.SpreadAngle = Enum.NormalId.Top, Vector2.new(44, 44)
	object.Lifetime = NumberRange.new(.22, if texture == smoke then .57 else .44)
	object.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * .28), NumberSequenceKeypoint.new(.25, size), NumberSequenceKeypoint.new(1, size * .35) })
	object.Speed = NumberRange.new(lowSpeed, highSpeed)
	object.Acceleration = Vector3.new(0, -20, 0)
	object.Drag = 3
	object.Rotation, object.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-170, 170)
	object.Color = ColorSequence.new(tint, blue)
	object.Transparency = NumberSequence.new({NumberSequenceKeypoint.new(0, .13), NumberSequenceKeypoint.new(.38, .38), NumberSequenceKeypoint.new(1, 1)})
	object.LightEmission = if texture == smoke then .04 else .82
	object.Parent = parent
	object:Emit(count)
	return object
end

local function flash(parent, position, intense)
	local host = anchor(parent, position)
	local low = lightSettings()
	emitter(host, spark, if low then 7 else 16, if intense then 2.5 else 1.55, 13, if intense then 41 else 29, ice)
	if not low then emitter(host, smoke, 5, 3.5, 7, 14, Color3.fromRGB(118, 127, 157)) end
	Debris:AddItem(host, .65)
end

local function shake(position, heavy)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or player:GetAttribute("ReducedMotion") == true then return end
	local attenuation = math.clamp(1 - Config.Flat(root.Position - position).Magnitude / 45, 0, 1)
	local magnitude = (if heavy then .85 else .45) * attenuation * (if UserInputService.TouchEnabled then .5 else 1)
	if magnitude <= .01 then return end
	return cameraShake:ShakeOnce(magnitude, 14, .025, if heavy then .28 else .18, Vector3.zero, Vector3.one)
end

function VFX.CameraOffset(dt)
	return cameraShake:Update(dt)
end

function VFX.Death(position)
	local host = anchor(workspace, position + Vector3.yAxis * .24)
	local arena = { center = Config.Pack(position), radius = 80 }
	ring(host, host.Position, 7, arena, nil, true, ice, .24)
	task.delay(.13, function()
		for _, object in host:GetChildren() do
			if object:IsA("Beam") then object.Transparency = NumberSequence.new(.75) end
		end
	end)
	Debris:AddItem(host, .35)
end

local function buildCharge(visual, model, cast)
	local staff = model:FindFirstChild("ArmaReloj")
	local grip = staff and staff.PrimaryPart
	local halo = model:FindFirstChild("Halo")
	visual.tip = grip and grip:FindFirstChild("Tip")
	visual.crystal = grip and grip:FindFirstChild("Crystal")
	if visual.tip and visual.crystal then
		visual.trails = {}
		for i = 1, if lightSettings() then 1 else 2 do
			local trail = Instance.new("Trail")
			trail.Name = "EstelaDelReloj"
			trail.Attachment0, trail.Attachment1 = visual.crystal, visual.tip
			trail.Texture = spark
			trail.Lifetime, trail.MinLength = if i == 1 then .09 else .22, .12
			trail.Color = ColorSequence.new(if i == 1 then ice else blue)
			trail.WidthScale = NumberSequence.new(1, 0)
			trail.Transparency = NumberSequence.new(if i == 1 then .10 else .59, 1)
			trail.LightEmission, trail.Enabled = .65, false
			trail.Parent = visual.folder
			table.insert(visual.trails, trail)
		end
	end
	if halo then
		local light = Instance.new("PointLight")
		local chargeColor = if cast.move == "Meteoros" then Color3.fromRGB(172, 71, 249) else blue
		light.Color, light.Range, light.Brightness = chargeColor, 15, 0
		light.Parent = halo
		visual.light = light
		local center = attachment(halo, halo.Position)
		visual.charge = { points = { center }, beams = {} }
		local count = if lightSettings() then 6 else 12
		for i = 1, count do
			local angle = i * math.tau / count
			local point = Instance.new("Attachment")
			point.Position = Vector3.new(math.cos(angle) * 4, math.sin(angle) * 4, -.25)
			point.Parent = halo
			table.insert(visual.charge.points, point)
			local ray = line(point, center, visual.folder, .11, chargeColor, .55)
			ray.Texture, ray.TextureSpeed, ray.Enabled = spark, 2, false
			table.insert(visual.charge.beams, ray)
		end
	end
end

function VFX.Clear(visual)
	if visual.shake then visual.shake:StartFadeOut(.06) end
	if visual.meteors then Meteor.Clear(visual.meteors) end
	if visual.charge then
		for _, point in visual.charge.points do point:Destroy() end
	end
	if visual.light then spr.stop(visual.light); visual.light:Destroy() end
	if visual.folder then visual.folder:Destroy() end
	table.clear(visual)
end

local function impact(visual, cast, index)
	local origin = Config.Unpack(cast.origin)
	if cast.move == "Eco" then origin = Config.Unpack(if index == 1 then cast.b else cast.a) end
	if cast.move == "Segundero" then
		local host = anchor(visual.folder, origin + Vector3.yAxis * 2)
		local tip = visual.tip and visual.tip.WorldPosition or host.Position
		local endPoint = host.Position + Config.Unpack(cast.forward) * Config.Moves.Segundero.length
		local core = draw(host, host.Position, endPoint, cast.arena, .85, ice, .12)
		if core then core.LightEmission = 1 end
		flash(visual.folder, tip, false)
		Debris:AddItem(host, .16)
	elseif cast.move == "Medianoche" and index == 1 then
		local number = if lightSettings() then 6 else 12
		for i = 1, number do
			local angle = i * math.tau / number
			local p = origin + Vector3.new(math.cos(angle) * 27, .28, math.sin(angle) * 27)
			if Config.InArena(cast.arena, p) then flash(visual.folder, p, true) end
		end
	elseif cast.move == "Pendulo" then
		local side = if index == 1 then -1 else 1
		flash(visual.folder, origin + Config.Unpack(cast.forward):Cross(Vector3.yAxis) * side * 9 + Vector3.yAxis, false)
	else
		local weight = cast.move == "Pulso" or cast.move == "Medianoche"
		flash(visual.folder, origin + Vector3.yAxis * .35, weight)
		if weight then
			visual.shake = shake(origin, cast.move == "Medianoche")
			visual.wave = { origin = origin, radius = if cast.move == "Pulso" then Config.Moves.Pulso.radius else Config.Moves.Medianoche.inner }
		end
	end
	if visual.light then
		spr.stop(visual.light)
		visual.light.Brightness = if cast.move == "Medianoche" then 3 else 1.8
		spr.target(visual.light, .85, 4, { Brightness = 0 })
	end
end

function VFX.Update(visual, model, cast, now)
	local t = now - cast.start
	if t < 0 then return end
	local move = Config.Moves[cast.move]
	if t >= move.duration then VFX.Clear(visual); return end
	if visual.id ~= cast.id then
		VFX.Clear(visual)
		visual.id = cast.id
		local folder = Instance.new("Folder")
		folder.Name, folder.Parent = "BossRelojLocal", workspace
		visual.folder = folder
		visual.hit = {}
		buildCharge(visual, model, cast)
		if visual.light then spr.target(visual.light, .85, 3, { Brightness = .75 }) end
	end
	if cast.move == "Meteoros" then
		visual.meteors = visual.meteors or {}
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local impactPoint = Meteor.Update(visual.meteors, visual.folder, cast, t, root and root.Position, lightSettings())
		if impactPoint then visual.shake = shake(impactPoint, false) end
		if visual.charge then
			for _, ray in visual.charge.beams do ray.Enabled = t > .20 and t < 2.27 end
		end
		if visual.crystal and t < 2.27 and t - (visual.lastCharge or -1) > .24 then
			visual.lastCharge = t
			local motes = emitter(visual.crystal, spark, if lightSettings() then 2 else 5, 1.1, 1, 6,
				Color3.fromRGB(201, 129, 255))
			Debris:AddItem(motes, .58)
		end
		return
	end
	local nextIndex
	for i, time in move.hits do
		if t >= time then
			if not visual.hit[i] and t - time < .19 and (cast.move ~= "Eco" or cast.b) then
				impact(visual, cast, i)
				if visual.wave then visual.wave.start = now end
			end
			visual.hit[i] = true
		elseif not nextIndex then nextIndex = i end
	end
	if visual.trails then
		local sweeping = cast.move == "Pendulo" and ((t >= 1.19 and t <= 1.54) or (t >= 2.56 and t <= 2.94))
		for _, trail in visual.trails do trail.Enabled = sweeping end
	end
	if visual.charge then
		local forming = (cast.move == "Medianoche" and t > .85 and t < move.hits[1])
			or (cast.move == "Transicion" and t > .35 and t < 1.16)
		for _, beam in visual.charge.beams do beam.Enabled = forming end
	end

	local baseTime = if nextIndex == 2 then move.hits[1] else 0
	local progress = if nextIndex then math.clamp((t - baseTime) / (move.hits[nextIndex] - baseTime), 0, 1) else 1
	local urgent = progress > .8
	local markerKey = tostring(nextIndex) .. "/" .. tostring(urgent) .. "/" .. tostring(cast.b ~= nil)
	if visual.markerKey ~= markerKey then
		visual.markerKey = markerKey
		visual.clock, visual.lit = {}, nil
		if visual.notice then visual.notice:Destroy(); visual.notice = nil end
		if nextIndex then
			local parent = anchor(visual.folder, Config.Unpack(cast.origin))
			visual.notice = parent
			if cast.move == "Eco" and not cast.b then
				marker(parent, cast, 2, true, 0, visual.clock)
			else
				local samePoint = cast.a and cast.b and (Config.Unpack(cast.a) - Config.Unpack(cast.b)).Magnitude < .35
				if nextIndex == 1 and (cast.move == "Pendulo" or (cast.move == "Eco" and not samePoint)) then
					marker(parent, cast, 2, true, 0, visual.clock)
				end
				marker(parent, cast, nextIndex, false, progress, visual.clock)
				if nextIndex == 1 and cast.move == "Eco" and not samePoint then
					draw(parent, Config.Unpack(cast.b) + Vector3.yAxis * .25, Config.Unpack(cast.a) + Vector3.yAxis * .25,
						cast.arena, .12, blue, .70)
				end
			end
		end
	end
	local lit = math.floor(progress * 12)
	if visual.lit ~= lit then
		visual.lit = lit
		for index, beam in visual.clock do beam.Color = ColorSequence.new(if index <= lit then amber else ice) end
	end

	if nextIndex and visual.crystal and t - (visual.lastCharge or -1) > (if lightSettings() then .48 else .23) then
		visual.lastCharge = t
		local particles = emitter(visual.crystal, spark, if cast.move == "Medianoche" then 4 else 2, .56, 1, 6, blue)
		Debris:AddItem(particles, .58)
	end

	local wave = visual.wave
	if wave and wave.start then
		local age = now - wave.start
		if age >= .30 then
			if wave.host then wave.host:Destroy() end
			visual.wave = nil
		else
			if not wave.host then
				wave.host = anchor(visual.folder, wave.origin + Vector3.yAxis * .32)
				wave.points, wave.beams = {}, {}
				for i = 1, 32 do wave.points[i] = attachment(wave.host, wave.host.Position) end
				for i = 1, 32, 2 do
					wave.beams[i] = line(wave.points[i], wave.points[i + 1], wave.host, .26, ice, .25)
				end
			end
			local radius = wave.radius * math.max(.10, age / .30)
			for i, point in wave.points do
				local angle = i * math.tau / #wave.points
				point.Position = Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			end
			for i, beam in wave.beams do
				beam.Enabled = Config.InArena(cast.arena, wave.points[i].WorldPosition)
					and Config.InArena(cast.arena, wave.points[i + 1].WorldPosition)
				beam.Transparency = NumberSequence.new(.20 + .75 * age / .30)
			end
		end
	end
end

return VFX
