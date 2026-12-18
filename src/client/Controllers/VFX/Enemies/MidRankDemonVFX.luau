--!strict
-- Efectos cosméticos de los Demonios de Rango Medio.
-- No contiene daño ni decisiones de combate: esas reglas viven en el servidor.

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local VFX = {}
local arrows: { [number]: BasePart } = {}

local function getFolder(): Folder
	local folder = workspace:FindFirstChild("ClientVFX")
	if folder and folder:IsA("Folder") then
		return folder
	end
	local created = Instance.new("Folder")
	created.Name = "ClientVFX"
	created.Parent = workspace
	return created
end

local function makeOrb(position: Vector3, color: Color3, size: number, duration: number): Part
	local orb = Instance.new("Part")
	orb.Name = "DemonEnergyVFX"
	orb.Shape = Enum.PartType.Ball
	orb.Anchored = true
	orb.CanCollide = false
	orb.CanTouch = false
	orb.CanQuery = false
	orb.Material = Enum.Material.Neon
	orb.Color = color
	orb.Size = Vector3.new(size, size, size)
	orb.Position = position
	orb.Parent = getFolder()
	TweenService:Create(orb, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(size * 2.4, size * 2.4, size * 2.4),
		Transparency = 1,
	}):Play()
	Debris:AddItem(orb, duration + 0.1)
	return orb
end

function VFX.SpawnArrow(data: { [string]: any })
	local origin = data.Origin :: Vector3
	local direction = (data.Direction :: Vector3).Unit
	local speed = (data.Speed :: number) or 80
	local range = (data.Range :: number) or 55
	local charged = data.Charged == true
	local wooden = data.Wooden == true
	local id = data.ProjectileId :: number
	local arrow = Instance.new("Part")
	arrow.Name = "DemonArrowVFX"
	arrow.Anchored = true
	arrow.CanCollide = false
	arrow.CanTouch = false
	arrow.CanQuery = false
	arrow.Material = if wooden then Enum.Material.Wood else Enum.Material.Neon
	arrow.Color = if wooden then Color3.fromRGB(142, 104, 67)
		elseif charged then Color3.fromRGB(205, 75, 255) else Color3.fromRGB(155, 85, 210)
	arrow.Size = Vector3.new(if charged then 0.32 else 0.16, if charged then 0.32 else 0.16, if charged then 4 else 2.4)
	arrow.CFrame = CFrame.lookAt(origin, origin + direction)
	arrow.Parent = getFolder()
	arrows[id] = arrow
	if wooden then
		local point = Instance.new("WedgePart")
		point.Name = "Punta"
		point.Size = Vector3.new(0.24, 0.19, 0.42)
		point.Color = Color3.fromRGB(64, 65, 70)
		point.Material = Enum.Material.Metal
		point.CanCollide = false
		point.CanTouch = false
		point.CanQuery = false
		point.Massless = true
		point.CFrame = arrow.CFrame * CFrame.new(0, 0, -1.25)
		point.Parent = arrow
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = arrow
		weld.Part1 = point
		weld.Parent = point
	end
	local duration = range / math.max(1, speed)
	TweenService:Create(arrow, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		CFrame = CFrame.lookAt(origin + direction * range, origin + direction * (range + 2)),
		Transparency = if wooden then 0 else 0.8,
	}):Play()
	task.delay(duration + 0.2, function()
		VFX.StopArrow(id)
	end)
	if charged then
		local trail = Instance.new("Trail")
		trail.Color = ColorSequence.new(arrow.Color)
		trail.Lifetime = 0.18
		local a0 = Instance.new("Attachment")
		a0.Position = Vector3.new(0, 0, 1.5)
		a0.Parent = arrow
		local a1 = Instance.new("Attachment")
		a1.Position = Vector3.new(0, 0, -1.5)
		a1.Parent = arrow
		trail.Attachment0 = a0
		trail.Attachment1 = a1
		trail.Parent = arrow
	end
end

function VFX.StopArrow(id: number)
	local arrow = arrows[id]
	if arrow then
		arrows[id] = nil
		arrow:Destroy()
	end
end

function VFX.SpawnAim(data: { [string]: any })
	local position = data.Position :: Vector3
	local color = if data.Charged then Color3.fromRGB(205, 75, 255) else Color3.fromRGB(135, 75, 175)
	local orb = makeOrb(position + Vector3.new(0, 1.5, 0), color, if data.Charged then 2.6 else 1.0, (data.Duration :: number) or 0.25)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = if data.Charged then 5 else 1.5
	light.Range = if data.Charged then 18 else 8
	light.Parent = orb
end

function VFX.SpawnImpact(data: { [string]: any })
	local position = data.Position :: Vector3
	local radius = (data.Radius :: number) or 4
	local color = if data.Critical then Color3.fromRGB(255, 105, 255) else Color3.fromRGB(165, 60, 220)
	local ring = Instance.new("Part")
	ring.Name = "DemonImpactRingVFX"
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanTouch = false
	ring.CanQuery = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.25
	ring.Size = Vector3.new(0.25, 1, 1)
	ring.CFrame = CFrame.new(position + Vector3.new(0, 0.15, 0)) * CFrame.Angles(0, 0, math.rad(90))
	ring.Parent = getFolder()
	TweenService:Create(ring, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.25, radius * 2, radius * 2),
		Transparency = 1,
	}):Play()
	Debris:AddItem(ring, 0.45)
	makeOrb(position + Vector3.new(0, 1, 0), color, math.max(1, radius * 0.3), 0.25)
end

function VFX.SpawnTelegraph(data: { [string]: any })
	local position = data.Position :: Vector3
	local radius = (data.Radius :: number) or 12
	local telegraph = Instance.new("Part")
	telegraph.Name = "DemonTelegraphVFX"
	telegraph.Shape = Enum.PartType.Cylinder
	telegraph.Anchored = true
	telegraph.CanCollide = false
	telegraph.CanTouch = false
	telegraph.CanQuery = false
	telegraph.Material = Enum.Material.Neon
	telegraph.Color = data.Color or Color3.fromRGB(185, 50, 225)
	telegraph.Transparency = 0.72
	telegraph.Size = Vector3.new(0.12, radius * 2, radius * 2)
	telegraph.CFrame = CFrame.new(position + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
	telegraph.Parent = getFolder()
	local duration = (data.Duration :: number) or 0.45
	TweenService:Create(telegraph, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Transparency = 0.2,
		Size = Vector3.new(0.12, radius * 2.2, radius * 2.2),
	}):Play()
	Debris:AddItem(telegraph, duration + 0.1)
end

function VFX.SpawnDeath(data: { [string]: any })
	local position = data.Position :: Vector3
	local color = Color3.fromRGB(150, 45, 190)
	for index = 1, 6 do
		local offset = Vector3.new(math.cos(index) * 2, index * 0.45, math.sin(index) * 2)
		makeOrb(position + offset, color, 0.5, 0.55)
	end
end

return VFX
