local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Configs"):WaitForChild("BossRelojConfig"))
local ThirdParty = ReplicatedStorage:WaitForChild("ThirdParty")
local spr = require(ThirdParty:WaitForChild("spr"))
local CameraShaker = require(ThirdParty:WaitForChild("CameraShaker"))
local Meteor = require(script.Parent:WaitForChild("BossRelojMeteorVFX"))
local Tajo = require(script.Parent:WaitForChild("BossRelojTajoVFX"))
local cameraShake = CameraShaker.new(Enum.RenderPriority.Camera.Value, function() end)
local VFX = {}

local ice = Color3.fromRGB(218, 240, 255)
local blue = Color3.fromRGB(130, 155, 239)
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
	if visual.tajo then Tajo.Clear(visual.tajo) end
	if visual.charge then
		for _, point in visual.charge.points do point:Destroy() end
	end
	if visual.light then spr.stop(visual.light); visual.light:Destroy() end
	if visual.folder then visual.folder:Destroy() end
	table.clear(visual)
end

function VFX.Update(visual, model, cast, now)
	local t = now - cast.start
	if t < 0 then return end
	local move = Config.Moves[cast.move]
	local duration = if cast.move == "TajoVacio" then Config.VoidSweepDuration(cast) + move.fade else move.duration
	if t >= duration then VFX.Clear(visual); return end
	if visual.id ~= cast.id then
		VFX.Clear(visual)
		visual.id = cast.id
		local folder = Instance.new("Folder")
		folder.Name, folder.Parent = "BossRelojLocal", workspace
		visual.folder = folder
		visual.hit = {}
		if cast.move == "TajoVacio" then
			visual.tajo = Tajo.Start(folder, model, cast)
		else
			buildCharge(visual, model, cast)
			if visual.light then spr.target(visual.light, .85, 3, { Brightness = .75 }) end
		end
	end
	if visual.tajo then
		Tajo.Update(visual.tajo, cast, t, lightSettings())
		local character = player.Character
		local hit = character and character:GetAttribute("RelojTajoImpacto")
		if hit and hit >= cast.start and now - hit < .25 and visual.tajoHit ~= hit then
			visual.tajoHit = hit
			visual.shake = shake(character:GetPivot().Position, false)
		end
		return
	end
	if cast.move == "Meteoros" then
		visual.meteors = visual.meteors or {}
		local low = lightSettings()
		visual.corona = Meteor.Charge(visual.folder, Config.Unpack(cast.origin), t, low, visual.corona)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local impactPoint = Meteor.Update(visual.meteors, visual.folder, cast, t, root and root.Position, low)
		if impactPoint then
			if visual.shake then visual.shake:StartFadeOut(.05) end
			visual.shake = shake(impactPoint, false)
		end
		for index, time in move.hits do
			if t >= time and not visual.hit[index] then
				visual.hit[index] = true
				if visual.light and t - time < .18 then
					visual.light.Brightness = 2.8
					spr.target(visual.light, 1, 4, { Brightness = if index == #move.hits then 0 else .65 })
				end
			end
		end
		if visual.charge then
			for _, ray in visual.charge.beams do ray.Enabled = t > .20 and t < 3.87 end
		end
		if visual.crystal and t < 3.87 and t - (visual.lastCharge or -1) > .24 then
			visual.lastCharge = t
			local motes = emitter(visual.crystal, spark, if lightSettings() then 2 else 5, 1.1, 1, 6,
				Color3.fromRGB(201, 129, 255))
			Debris:AddItem(motes, .58)
		end
		return
	end
	if visual.charge then
		for _, beam in visual.charge.beams do beam.Enabled = t > .35 and t < 1.16 end
	end
end

return VFX
