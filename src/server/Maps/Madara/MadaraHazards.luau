--!strict
-- Trampas únicas del Campo de Guerra / Cráter de Madara:
--   1. Fisura de Magma Bifurcada (ForkingMagmaFissure): grieta carmesí en forma de Y que erupciona por 3 brazos.
--   2. Doble Impacto de Meteoro (DoubleMeteorStrike): sombra 1.25 s -> impacto -> 0.8 s segunda onda expansiva.
--   3. Anillo de Raíces Divinas (GodTreeRootRing): aro de raíces que brotan dejando el centro seguro.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local MadaraLayout = require(script.Parent:WaitForChild("MadaraLayout"))
local Palette = MadaraLayout.Palette

local MadaraHazards = {}

MadaraHazards.Sounds = {
	FissureErupt = "",
	MeteorImpact = "",
	RootRing = "",
}

local function triggerForkingFissure(stage: Model, token: number, orig: Vector3, z: MadaraLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = MadaraLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local center = HazardCore.PickSpacedPoint(orig, z, g, 24, avoid, MadaraLayout.ToWorld)
	local baseAngle = math.random() * math.pi * 2
	local armAngles = { baseAngle, baseAngle + math.rad(120), baseAngle + math.rad(240) }
	local armLen = 28

	local visuals: { Part } = {}
	for _, ang in ipairs(armAngles) do
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local mid = center + dir * (armLen * 0.5)
		local strip = HazardCore.MakePart(Vector3.new(3.2, 0.22, armLen), CFrame.lookAt(mid + Vector3.new(0, 0.44, 0), center + dir * armLen + Vector3.new(0, 0.44, 0)), {
			Name = "MagmaFissureWarn", Material = Enum.Material.Neon, Color = Palette.MagmaOrange, Transparency = 0.52,
		})
		HazardCore.MarkDecor(strip); strip.Parent = hazardsFolder
		table.insert(visuals, strip)
	end

	task.wait(1.0)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		for _, v in ipairs(visuals) do if v.Parent then v:Destroy() end end
		return
	end

	HazardCore.PlayOptionalSound(MadaraHazards.Sounds, "FissureErupt", center, 0.65)
	for i, ang in ipairs(armAngles) do
		local dir = Vector3.new(math.cos(ang), 0, math.sin(ang))
		local v = visuals[i]
		if v and v.Parent then
			v.Color = Palette.MagmaCrimson
			v.Transparency = 0.14
			v.Size = Vector3.new(3.8, 3.2, armLen)
			v.CFrame = CFrame.lookAt(center + dir * (armLen * 0.5) + Vector3.new(0, 1.6, 0), center + dir * armLen + Vector3.new(0, 1.6, 0))
		end
		HazardCore.ApplyLineDamage(center, center + dir * armLen, 3.4, 12, 28, 0.72, 0.8)
	end
	task.wait(0.45)
	for _, v in ipairs(visuals) do if v.Parent then HazardCore.FadeAndDestroy(v, 0.3) end end
end

local function triggerDoubleMeteor(stage: Model, token: number, orig: Vector3, z: MadaraLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = MadaraLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local target = HazardCore.PickSpacedPoint(orig, z, g, 26, avoid, MadaraLayout.ToWorld)
	local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, target, 24.0, Palette.RockDark, Palette.MagmaCrimson, 0.44, 0.60)
	local meteor = HazardCore.MakePart(Vector3.new(10, 10, 10), CFrame.new(target + Vector3.new(0, 56, 0)) * CFrame.Angles(math.rad(20), math.rad(35), 0), {
		Name = "FallingMeteor", Shape = Enum.PartType.Ball, Material = Enum.Material.Rock, Color = Palette.MeteorRock,
	})
	HazardCore.MarkDecor(meteor); meteor.Parent = hazardsFolder
	TweenService:Create(fill, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.14, 23.6, 23.6), Transparency = 0.28 }):Play()
	TweenService:Create(meteor, TweenInfo.new(1.25, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target + Vector3.new(0, 3.2, 0) }):Play()

	task.wait(1.25)
	if outer.Parent then outer:Destroy() end
	if fill.Parent then fill:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		if meteor.Parent then meteor:Destroy() end
		return
	end

	HazardCore.PlayOptionalSound(MadaraHazards.Sounds, "MeteorImpact", target, 0.7)
	HazardCore.EmitBurst(meteor, Palette.MagmaOrange, 3.0, 18, 12, 28, 0.65)
	HazardCore.ApplyAoE(target, 12.2, 14, 34, 32, 22)

	-- Segunda onda expansiva tras 0.8 s
	task.wait(0.8)
	if meteor.Parent then meteor:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local ring = HazardCore.MakePart(Vector3.new(0.32, 12, 12), CFrame.new(target + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "SecondMeteorWave", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.MagmaCrimson, Transparency = 0.25,
	})
	HazardCore.MarkDecor(ring); ring.Parent = hazardsFolder
	TweenService:Create(ring, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.24, 38, 38), Transparency = 1 }):Play()
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local flat = Vector3.new(root.Position.X - target.X, 0, root.Position.Z - target.Z)
			if flat.Magnitude >= 8 and flat.Magnitude <= 19 and math.abs(root.Position.Y - target.Y) <= 10 then
				HazardCore.DamagePlayerSafe(p, 11, 1)
				HazardCore.PushBody(root, flat, 34, 16)
			end
		end
	end
	task.delay(0.5, function() if ring.Parent then ring:Destroy() end end)
end

local function triggerGodTreeRootRing(stage: Model, token: number, orig: Vector3, z: MadaraLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = MadaraLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local center = HazardCore.PickSpacedPoint(orig, z, g, 24, avoid, MadaraLayout.ToWorld)
	local ringR = 16.0
	local count = 8
	local roots: { Part } = {}
	for i = 1, count do
		local ang = ((i - 1) / count) * math.pi * 2
		local pos = center + Vector3.new(math.cos(ang) * ringR, 0.35, math.sin(ang) * ringR)
		local root = HazardCore.MakePart(Vector3.new(3.2, 0.6, 3.2), CFrame.new(pos) * CFrame.Angles(0, -ang, 0), {
			Name = "GodTreeTrapRoot_" .. tostring(i), Material = Enum.Material.Wood, Color = Palette.RootWood,
		})
		HazardCore.MarkDecor(root); root.Parent = hazardsFolder
		table.insert(roots, root)
	end
	task.wait(0.95)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		for _, r in ipairs(roots) do if r.Parent then r:Destroy() end end
		return
	end

	HazardCore.PlayOptionalSound(MadaraHazards.Sounds, "RootRing", center, 0.55)
	for _, r in ipairs(roots) do
		TweenService:Create(r, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = Vector3.new(3.6, 12, 3.6), Position = r.Position + Vector3.new(0, 5.8, 0) }):Play()
	end
	-- Daña SOLO la banda del anillo (12..20 studs), dejando el centro seguro
	for _, p in ipairs(Players:GetPlayers()) do
		local pr = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if pr then
			local flat = Vector3.new(pr.Position.X - center.X, 0, pr.Position.Z - center.Z)
			if flat.Magnitude >= 12 and flat.Magnitude <= 20 and math.abs(pr.Position.Y - center.Y) <= 9 then
				HazardCore.DamagePlayerSafe(p, 11, 1)
				HazardCore.PushBody(pr, -flat, 24, 14)
			end
		end
	end
	task.delay(1.8, function()
		for _, r in ipairs(roots) do if r.Parent then HazardCore.FadeAndDestroy(r, 0.35) end end
	end)
end

function MadaraHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function MadaraHazards.StartForChamber(stage: Model, chamber: Model, z: MadaraLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards"); if existing then existing:Destroy() end
	if z.Category == "Event" then return end

	local hazardsFolder = Instance.new("Folder"); hazardsFolder.Name = "Hazards"; hazardsFolder.Parent = chamber
	local orig = stage:GetPivot().Position
	local g = MadaraLayout.GROUND_Y
	local safePos = MadaraLayout.ToWorld(orig, 0, g + 3.2, z.EntryF)

	local nextFissure = os.clock() + 3.8
	local nextMeteor = os.clock() + 6.4
	local nextRoots = os.clock() + 9.0

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, g, safePos, 320)

			if now >= nextFissure then
				nextFissure = now + 7.2
				task.spawn(triggerForkingFissure, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextMeteor then
				nextMeteor = now + 9.4
				task.spawn(triggerDoubleMeteor, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextRoots then
				nextRoots = now + 8.6
				task.spawn(triggerGodTreeRootRing, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.15)
		end
	end)
end

return MadaraHazards
