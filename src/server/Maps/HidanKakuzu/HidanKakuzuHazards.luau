--!strict
-- Trampas únicas del Bosque del Ritual de Jashin (Hidan y Kakuzu):
--   1. Vínculo de Jashin (JashinTetherZone): triángulo carmesí unido con Beam a un obelisco; castiga tras 1.5 s si sigues dentro.
--   2. Látigo de Hilos Negros (KakuzuTendrilSnap): hilo oscuro lateral telegrafiado con daño, ralentización y tirón lateral.
--   3. Arco de Rayo entre Faroles (TotemLightningArc): pareja opuesta de faroles carga 1.0 s y activa barrera de rayo temporal.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local HidanKakuzuLayout = require(script.Parent:WaitForChild("HidanKakuzuLayout"))
local Palette = HidanKakuzuLayout.Palette

local HidanKakuzuHazards = {}

HidanKakuzuHazards.Sounds = {
	JashinTick = "",
	TendrilSnap = "",
	LightningArc = "",
}

local function makeBeamBetween(parent: Instance, pA: Vector3, pB: Vector3, color: Color3, width: number, transparency: number): (Part, Beam)
	local host = HazardCore.MakePart(Vector3.new(0.4, 0.4, 0.4), CFrame.new(pA), {
		Name = "HazardBeamHost", Transparency = 1,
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
	return host, beam
end

local function triggerJashinTether(stage: Model, token: number, orig: Vector3, z: HidanKakuzuLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = HidanKakuzuLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local center = HazardCore.PickSpacedPoint(orig, z, g, 24, avoid, HidanKakuzuLayout.ToWorld)
	local obeliskPos = center + Vector3.new(0, 7.5, -16)

	local obelisk = HazardCore.MakePart(Vector3.new(1.8, 9.0, 1.8), CFrame.new(center + Vector3.new(0, 4.5, -16)), {
		Name = "JashinTetherObelisk", Material = Enum.Material.Slate, Color = Palette.StoneDark,
	})
	HazardCore.MarkDecor(obelisk); obelisk.Parent = hazardsFolder
	local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, center, 20.0, Palette.RitualCrimson, Palette.RuneCoral, 0.72, 0.82)
	local beamHost, beam = makeBeamBetween(hazardsFolder, obeliskPos, center + Vector3.new(0, 1.2, 0), Palette.RuneCoral, 0.9, 0.35)
	TweenService:Create(fill, TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.14, 19.6, 19.6), Transparency = 0.30 }):Play()

	task.wait(1.5)
	if beamHost.Parent then beamHost:Destroy() end
	if outer.Parent then outer:Destroy() end
	if fill.Parent then fill:Destroy() end
	if obelisk.Parent then obelisk:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(HidanKakuzuHazards.Sounds, "JashinTick", center, 0.6)
	local burst = HazardCore.MakePart(Vector3.new(1, 1, 1), CFrame.new(center + Vector3.new(0, 1.0, 0)), { Name = "JashinBurstHost", Transparency = 1 })
	HazardCore.MarkDecor(burst); burst.Parent = hazardsFolder
	HazardCore.EmitBurst(burst, Palette.RitualCrimson, 2.2, 16, 8, 22, 0.55)
	HazardCore.ApplyAoE(center, 10.2, 14, 34, 18, 12)
	task.delay(0.7, function() if burst.Parent then burst:Destroy() end end)
end

local function triggerTendrilSnap(stage: Model, token: number, orig: Vector3, z: HidanKakuzuLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = HidanKakuzuLayout.GROUND_Y
	local halfX = if z.Shape == "Circle" then (z.Radius or 64) * 0.72 else (z.MaxX - z.MinX) * 0.44
	local laneF = z.CenterF + math.random(-26, 26)
	local pA = HidanKakuzuLayout.ToWorld(orig, -halfX, g + 2.4, laneF)
	local pB = HidanKakuzuLayout.ToWorld(orig, halfX, g + 2.4, laneF)

	local warnHost, warnBeam = makeBeamBetween(hazardsFolder, pA, pB, Palette.RuneCoral, 0.5, 0.55)
	task.wait(0.95)
	if warnHost.Parent then warnHost:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(HidanKakuzuHazards.Sounds, "TendrilSnap", (pA + pB) * 0.5, 0.6)
	local whipHost, _ = makeBeamBetween(hazardsFolder, pA, pB, Palette.ThreadBlack, 2.2, 0.08)
	local pullDir = (pA - pB).Unit
	HazardCore.ApplyLineDamage(pA, pB, 3.8, 10, 26, 0.62, 1.8)
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local h = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
		if r and h and h.Health > 0 then
			local seg = pB - pA
			local t = math.clamp((r.Position - pA):Dot(seg) / math.max(0.01, seg:Dot(seg)), 0, 1)
			local closest = pA + seg * t
			if Vector3.new(r.Position.X - closest.X, 0, r.Position.Z - closest.Z).Magnitude <= 4.2 and math.abs(r.Position.Y - closest.Y) <= 8 then
				HazardCore.ApplyTempSlow(h, 0.62, 1.8)
				HazardCore.PushBody(r, pullDir, 22, 8)
			end
		end
	end
	task.wait(0.35)
	if whipHost.Parent then whipHost:Destroy() end
end

local function triggerLightningArc(stage: Model, token: number, orig: Vector3, z: HidanKakuzuLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = HidanKakuzuLayout.GROUND_Y
	local span = if z.Shape == "Circle" then (z.Radius or 64) * 0.56 else (z.MaxX - z.MinX) * 0.36
	local pA = HidanKakuzuLayout.ToWorld(orig, -span, g + 5.2, z.CenterF - 14)
	local pB = HidanKakuzuLayout.ToWorld(orig, span, g + 5.2, z.CenterF + 14)

	local teleHost, _ = makeBeamBetween(hazardsFolder, pA, pB, Palette.LightningCyan, 0.45, 0.62)
	task.wait(1.0)
	if teleHost.Parent then teleHost:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(HidanKakuzuHazards.Sounds, "LightningArc", (pA + pB) * 0.5, 0.55)
	local arcHost, _ = makeBeamBetween(hazardsFolder, pA, pB, Palette.LightningCyan, 1.65, 0.1)
	local ticks = 0
	while ticks < 10 and HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent do
		HazardCore.ApplyLineDamage(pA, pB, 3.2, 5, 14, 0.78, 0.5)
		task.wait(0.22)
		ticks += 1
	end
	if arcHost.Parent then arcHost:Destroy() end
end

function HidanKakuzuHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function HidanKakuzuHazards.StartForChamber(stage: Model, chamber: Model, z: HidanKakuzuLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards"); if existing then existing:Destroy() end
	if z.Category == "Event" then return end

	local hazardsFolder = Instance.new("Folder"); hazardsFolder.Name = "Hazards"; hazardsFolder.Parent = chamber
	local orig = stage:GetPivot().Position
	local g = HidanKakuzuLayout.GROUND_Y
	local safePos = HidanKakuzuLayout.ToWorld(orig, 0, g + 3.2, z.EntryF)

	local nextTether = os.clock() + 3.6
	local nextTendril = os.clock() + 5.8
	local nextArc = os.clock() + 8.0

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, g, safePos, 300)

			if now >= nextTether then
				nextTether = now + 7.2
				task.spawn(triggerJashinTether, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextTendril then
				nextTendril = now + 6.4
				task.spawn(triggerTendrilSnap, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextArc then
				nextArc = now + 9.2
				task.spawn(triggerLightningArc, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.15)
		end
	end)
end

return HidanKakuzuHazards
