--!strict
-- Trampas únicas de la Cueva Ryuchi (Kabuto):
--   1. Charco de Veneno Expansivo (VenomPoolSurge): charco jade que se expande aplicando daño continuo y lentitud.
--   2. Onda de Cristal Sónico (SonicCrystalRing): anillo translúcido expansivo que aturde y empuja.
--   3. Estalactita de Cristal (FallingStalactite): aviso 0.95 s -> caída -> pilar temporal 3.5 s.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local KabutoLayout = require(script.Parent:WaitForChild("KabutoLayout"))
local Palette = KabutoLayout.Palette

local KabutoHazards = {}

KabutoHazards.Sounds = {
	VenomSurge = "",
	SonicPulse = "",
	StalactiteDrop = "",
}

local function triggerVenomPool(stage: Model, token: number, orig: Vector3, z: KabutoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = KabutoLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local center = HazardCore.PickSpacedPoint(orig, z, g, 20, avoid, KabutoLayout.ToWorld)
	local pool = HazardCore.MakePart(Vector3.new(0.18, 4.0, 4.0), CFrame.new(center + Vector3.new(0, 0.56, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "VenomSurgePool", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.VenomLime, Transparency = 0.42,
	})
	HazardCore.MarkDecor(pool); pool.Parent = hazardsFolder
	TweenService:Create(pool, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.18, 22, 22) }):Play()
	HazardCore.PlayOptionalSound(KabutoHazards.Sounds, "VenomSurge", center, 0.5)

	local elapsed = 0
	while elapsed < 3.4 and HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent do
		local radius = math.min(11, 2.0 + elapsed * 8)
		for _, p in ipairs(Players:GetPlayers()) do
			local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
			if r and h and h.Health > 0 then
				if Vector3.new(r.Position.X - center.X, 0, r.Position.Z - center.Z).Magnitude <= radius and math.abs(r.Position.Y - center.Y) <= 6 then
					HazardCore.DamagePlayerSafe(p, 4, 1)
					HazardCore.ApplyTempSlow(h, 0.65, 0.8)
				end
			end
		end
		task.wait(0.45)
		elapsed += 0.45
	end
	HazardCore.FadeAndDestroy(pool, 0.35)
end

local function triggerSonicRing(stage: Model, token: number, orig: Vector3, z: KabutoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = KabutoLayout.GROUND_Y
	local center = KabutoLayout.ToWorld(orig, 0, g, z.CenterF)
	local ring = HazardCore.MakePart(Vector3.new(0.28, 6.0, 6.0), CFrame.new(center + Vector3.new(0, 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "SonicCrystalRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.SonicCyan, Transparency = 0.36,
	})
	HazardCore.MarkDecor(ring); ring.Parent = hazardsFolder
	HazardCore.PlayOptionalSound(KabutoHazards.Sounds, "SonicPulse", center, 0.55)

	local steps = 16
	for i = 1, steps do
		if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then break end
		local r = 3.0 + (i / steps) * 32.0
		ring.Size = Vector3.new(0.28, r * 2, r * 2)
		ring.Transparency = 0.34 + (i / steps) * 0.52
		for _, p in ipairs(Players:GetPlayers()) do
			local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local flat = Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z)
				if math.abs(flat.Magnitude - r) <= 3.2 and math.abs(root.Position.Y - center.Y) <= 7 then
					HazardCore.DamagePlayerSafe(p, 6, 1)
					HazardCore.PushBody(root, flat, 26, 10)
				end
			end
		end
		task.wait(0.08)
	end
	if ring.Parent then ring:Destroy() end
end

local function triggerFallingStalactite(stage: Model, token: number, orig: Vector3, z: KabutoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = KabutoLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local target = HazardCore.PickSpacedPoint(orig, z, g, 18, avoid, KabutoLayout.ToWorld)
	local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, target, 14.0, Palette.JadeBright, Palette.SonicCyan, 0.54, 0.70)
	TweenService:Create(fill, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.14, 13.6, 13.6), Transparency = 0.30 }):Play()
	task.wait(0.95)
	if outer.Parent then outer:Destroy() end
	if fill.Parent then fill:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(KabutoHazards.Sounds, "StalactiteDrop", target, 0.6)
	local pillar = HazardCore.MakePart(Vector3.new(4.2, 11.5, 4.2), CFrame.new(target + Vector3.new(0, 26, 0)), {
		Name = "CrystalStalactite", Material = Enum.Material.Neon, Color = Palette.JadeMid, Transparency = 0.16,
		CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
	})
	pillar.Parent = hazardsFolder
	TweenService:Create(pillar, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target + Vector3.new(0, 5.5, 0) }):Play()
	task.wait(0.22)
	HazardCore.EmitBurst(pillar, Palette.SonicCyan, 2.0, 14, 8, 20, 0.5)
	HazardCore.ApplyAoE(target, 7.6, 12, 26, 20, 14)

	task.delay(3.5, function()
		if pillar.Parent then HazardCore.FadeAndDestroy(pillar, 0.4) end
	end)
end

function KabutoHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function KabutoHazards.StartForChamber(stage: Model, chamber: Model, z: KabutoLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards"); if existing then existing:Destroy() end
	if z.Category == "Event" then return end

	local hazardsFolder = Instance.new("Folder"); hazardsFolder.Name = "Hazards"; hazardsFolder.Parent = chamber
	local orig = stage:GetPivot().Position
	local g = KabutoLayout.GROUND_Y
	local safePos = KabutoLayout.ToWorld(orig, 0, g + 3.2, z.EntryF)

	local nextVenom = os.clock() + 3.4
	local nextSonic = os.clock() + 6.0
	local nextStalactite = os.clock() + 8.4

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, g, safePos, 300)

			if now >= nextVenom then
				nextVenom = now + 7.2
				task.spawn(triggerVenomPool, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextSonic then
				nextSonic = now + 8.6
				task.spawn(triggerSonicRing, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextStalactite then
				nextStalactite = now + 6.6
				task.spawn(triggerFallingStalactite, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.15)
		end
	end)
end

return KabutoHazards
