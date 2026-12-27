--!strict
-- Trampas únicas de Konoha bajo Asedio / Cráter de Pain:
--   1. Hilo Receptor del Rinnegan (RinneganRodTripwire): dos barras negras cargan 1.0 s y disparan un Beam violeta-carmesí por 2.2 s.
--   2. Pozo de Gravedad (GravityPulseWell): atrae cuerpos durante 0.95 s y luego detona empuje Shinra Tensei.
--   3. Impacto de Escombro Chibaku (ChibakuDebrisSlam): roca flotante se alza sobre aro de aviso 1.1 s y cae con onda expansiva.

local TweenService = game:GetService("TweenService")

local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local NarutoLayout = require(script.Parent:WaitForChild("NarutoLayout"))
local Palette = NarutoLayout.Palette

local NarutoHazards = {}

NarutoHazards.Sounds = {
	RodCharge = "",
	GravityPulse = "",
	DebrisSlam = "",
}

local function makeBeamBetween(parent: Instance, pA: Vector3, pB: Vector3, color: Color3, width: number, transparency: number): Part
	local host = HazardCore.MakePart(Vector3.new(0.4, 0.4, 0.4), CFrame.new(pA), {
		Name = "RinneganBeamHost", Transparency = 1,
	})
	HazardCore.MarkDecor(host)
	local a0 = Instance.new("Attachment"); a0.WorldPosition = pA; a0.Parent = host
	local a1 = Instance.new("Attachment"); a1.WorldPosition = pB; a1.Parent = host
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0; beam.Attachment1 = a1
	beam.Width0 = width; beam.Width1 = width
	beam.Color = ColorSequence.new(color)
	beam.Transparency = NumberSequence.new(transparency)
	beam.LightEmission = 0.85
	beam.FaceCamera = true
	beam.Parent = host
	host.Parent = parent
	return host
end

local function triggerRodTripwire(stage: Model, token: number, orig: Vector3, z: NarutoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = NarutoLayout.GROUND_Y
	local span = if z.Shape == "Circle" then (z.Radius or 66) * 0.62 else (z.MaxX - z.MinX) * 0.40
	local laneF = z.CenterF + math.random(-28, 28)
	local pA = NarutoLayout.ToWorld(orig, -span, g + 3.4, laneF)
	local pB = NarutoLayout.ToWorld(orig, span, g + 3.4, laneF)

	local rodA = HazardCore.MakePart(Vector3.new(1.1, 7.6, 1.1), CFrame.new(pA - Vector3.new(0, 0.2, 0)), { Name = "TripwireRodA", Material = Enum.Material.Metal, Color = Palette.BlackSteel })
	local rodB = HazardCore.MakePart(Vector3.new(1.1, 7.6, 1.1), CFrame.new(pB - Vector3.new(0, 0.2, 0)), { Name = "TripwireRodB", Material = Enum.Material.Metal, Color = Palette.BlackSteel })
	HazardCore.MarkDecor(rodA); HazardCore.MarkDecor(rodB)
	rodA.Parent = hazardsFolder; rodB.Parent = hazardsFolder

	local teleHost = makeBeamBetween(hazardsFolder, pA, pB, Palette.RinneganViolet, 0.4, 0.6)
	task.wait(1.0)
	if teleHost.Parent then teleHost:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		if rodA.Parent then rodA:Destroy() end
		if rodB.Parent then rodB:Destroy() end
		return
	end

	HazardCore.PlayOptionalSound(NarutoHazards.Sounds, "RodCharge", (pA + pB) * 0.5, 0.55)
	local beamHost = makeBeamBetween(hazardsFolder, pA, pB, Palette.AkatsukiCrimson, 1.75, 0.12)
	local ticks = 0
	while ticks < 10 and HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent do
		HazardCore.ApplyLineDamage(pA, pB, 3.4, 6, 16, 0.72, 0.6)
		task.wait(0.22)
		ticks += 1
	end
	if beamHost.Parent then beamHost:Destroy() end
	if rodA.Parent then rodA:Destroy() end
	if rodB.Parent then rodB:Destroy() end
end

local function triggerGravityWell(stage: Model, token: number, orig: Vector3, z: NarutoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = NarutoLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local center = HazardCore.PickSpacedPoint(orig, z, g, 24, avoid, NarutoLayout.ToWorld)
	local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, center, 26.0, Palette.RinneganViolet, Palette.GravityCyan, 0.56, 0.72)

	local elapsed = 0
	while elapsed < 0.95 and HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent do
		HazardCore.PullBodiesToward(center, 22, 24, 14)
		task.wait(0.10)
		elapsed += 0.10
	end
	if outer.Parent then outer:Destroy() end
	if fill.Parent then fill:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(NarutoHazards.Sounds, "GravityPulse", center, 0.65)
	local wave = HazardCore.MakePart(Vector3.new(3.0, 3.0, 3.0), CFrame.new(center + Vector3.new(0, 2.0, 0)), {
		Name = "ShinraWave", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.GravityCyan, Transparency = 0.28,
	})
	HazardCore.MarkDecor(wave); wave.Parent = hazardsFolder
	TweenService:Create(wave, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(26, 26, 26), Transparency = 1 }):Play()
	HazardCore.ApplyAoE(center, 13.5, 11, 24, 48, 22)
	task.delay(0.42, function() if wave.Parent then wave:Destroy() end end)
end

local function triggerChibakuSlam(stage: Model, token: number, orig: Vector3, z: NarutoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = NarutoLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local target = HazardCore.PickSpacedPoint(orig, z, g, 20, avoid, NarutoLayout.ToWorld)
	local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, target, 18.0, Palette.RinneganViolet, Palette.AkatsukiCrimson, 0.54, 0.70)
	local rock = HazardCore.MakePart(Vector3.new(6.8, 5.4, 6.2), CFrame.new(target + Vector3.new(0, 12, 0)) * CFrame.Angles(math.rad(16), math.rad(32), 0), {
		Name = "ChibakuDebris", Material = Enum.Material.Slate, Color = Palette.ConcreteCrater,
	})
	HazardCore.MarkDecor(rock); rock.Parent = hazardsFolder
	TweenService:Create(rock, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = target + Vector3.new(0, 26, 0) }):Play()
	TweenService:Create(fill, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.14, 17.6, 17.6), Transparency = 0.30 }):Play()
	task.wait(0.75)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		if outer.Parent then outer:Destroy() end
		if fill.Parent then fill:Destroy() end
		if rock.Parent then rock:Destroy() end
		return
	end
	TweenService:Create(rock, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = target + Vector3.new(0, 2.2, 0) }):Play()
	task.wait(0.35)
	if outer.Parent then outer:Destroy() end
	if fill.Parent then fill:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		if rock.Parent then rock:Destroy() end
		return
	end

	HazardCore.PlayOptionalSound(NarutoHazards.Sounds, "DebrisSlam", target, 0.65)
	HazardCore.EmitBurst(rock, Palette.AshTint, 2.4, 16, 10, 22, 0.55)
	HazardCore.ApplyAoE(target, 9.5, 13, 30, 28, 18)
	task.delay(0.8, function() if rock.Parent then rock:Destroy() end end)
end

function NarutoHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function NarutoHazards.StartForChamber(stage: Model, chamber: Model, z: NarutoLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards"); if existing then existing:Destroy() end
	if z.Category == "Event" then return end

	local hazardsFolder = Instance.new("Folder"); hazardsFolder.Name = "Hazards"; hazardsFolder.Parent = chamber
	local orig = stage:GetPivot().Position
	local g = NarutoLayout.GROUND_Y
	local safePos = NarutoLayout.ToWorld(orig, 0, g + 3.2, z.EntryF)

	local nextTripwire = os.clock() + 3.5
	local nextGravity = os.clock() + 6.2
	local nextSlam = os.clock() + 8.6

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, g, safePos, 300)

			if now >= nextTripwire then
				nextTripwire = now + 7.5
				task.spawn(triggerRodTripwire, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextGravity then
				nextGravity = now + 8.8
				task.spawn(triggerGravityWell, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextSlam then
				nextSlam = now + 6.8
				task.spawn(triggerChibakuSlam, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.15)
		end
	end)
end

return NarutoHazards
