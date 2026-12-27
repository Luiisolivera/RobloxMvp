--!strict
-- Trampas únicas del Cañón de Arcilla (Deidara):
--   1. Minas de Arcilla C2 en Cadena (ClayChainMines): al detonar una mina, activa en cadena las cercanas (0.35 s).
--   2. Bombardeo Geométrico C1 en Cruz (ClayCrossBarrage): patrón en cruz + o X de prismas de arcilla explosivos.
--   3. Respiraderos Térmicos de Cráter (ThermalCraterVent): pulso periódico de calor y onda expansiva.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local DeidaraLayout = require(script.Parent:WaitForChild("DeidaraLayout"))
local Palette = DeidaraLayout.Palette

local DeidaraHazards = {}

DeidaraHazards.Sounds = {
	ClayArm = "",
	ClayBlast = "",
	VentBlast = "",
}

type ClayMine = {
	Pos: Vector3,
	Disc: Part,
	Core: Part,
	State: "Armed" | "Ticking" | "Detonated",
	DetonateAt: number,
}

local function buildChainMines(orig: Vector3, z: DeidaraLayout.ZoneDef, hazardsFolder: Folder): { ClayMine }
	local g = DeidaraLayout.GROUND_Y
	local list: { ClayMine } = {}
	-- Minas dispuestas cerca entre sí (<= 22 studs) para reaccionar en cadena
	local coords = if z.Category == "Boss"
		then { { -34, 114 }, { -20, 122 }, { -8, 112 }, { 34, 114 }, { 20, 122 }, { 34, 166 }, { 20, 174 } }
		else { { -26, z.CenterF - 12 }, { -12, z.CenterF - 2 }, { 26, z.CenterF + 14 }, { 12, z.CenterF + 24 } }

	for i, pt in ipairs(coords) do
		local wp = DeidaraLayout.ToWorld(orig, pt[1], g, pt[2])
		local disc = HazardCore.MakePart(Vector3.new(0.28, 6.2, 6.2), CFrame.new(wp + Vector3.new(0, 0.50, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "ClayMine_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Limestone, Color = Palette.ClayWhite,
		})
		local core = HazardCore.MakePart(Vector3.new(0.20, 2.4, 2.4), CFrame.new(wp + Vector3.new(0, 0.68, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "ClayMineCore_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.BlastOrange, Transparency = 0.35,
		})
		HazardCore.MarkDecor(disc)
		HazardCore.MarkDecor(core)
		disc.Parent = hazardsFolder
		core.Parent = hazardsFolder
		table.insert(list, { Pos = wp, Disc = disc, Core = core, State = "Armed", DetonateAt = 0 })
	end
	return list
end

local function detonateMine(mine: ClayMine, allMines: { ClayMine }, hazardsFolder: Folder)
	if mine.State == "Detonated" then return end
	mine.State = "Detonated"
	HazardCore.PlayOptionalSound(DeidaraHazards.Sounds, "ClayBlast", mine.Pos, 0.65)

	local ball = HazardCore.MakePart(Vector3.new(3.5, 3.5, 3.5), CFrame.new(mine.Pos + Vector3.new(0, 2.0, 0)), {
		Name = "ClayExplosion", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.BlastOrange, Transparency = 0.14,
	})
	local ring = HazardCore.MakePart(Vector3.new(0.24, 3.5, 3.5), CFrame.new(mine.Pos + Vector3.new(0, 0.72, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "ClayBlastRing", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = Palette.BlastYellow, Transparency = 0.25,
	})
	HazardCore.MarkDecor(ball); HazardCore.MarkDecor(ring)
	ball.Parent = hazardsFolder; ring.Parent = hazardsFolder
	HazardCore.EmitBurst(ball, Palette.BlastYellow, 2.2, 16, 10, 26, 0.55)

	TweenService:Create(ball, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(18, 18, 18), Transparency = 1 }):Play()
	TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.2, 22, 22), Transparency = 1 }):Play()
	HazardCore.ApplyAoE(mine.Pos, 10.5, 13, 34, 30, 18)

	mine.Disc:Destroy(); mine.Core:Destroy()
	task.delay(0.65, function()
		if ball.Parent then ball:Destroy() end
		if ring.Parent then ring:Destroy() end
	end)

	-- Reacción en cadena: activa otras minas dentro de 22 studs
	local now = os.clock()
	for _, other in ipairs(allMines) do
		if other.State == "Armed" then
			local d = Vector3.new(other.Pos.X - mine.Pos.X, 0, other.Pos.Z - mine.Pos.Z).Magnitude
			if d <= 22 then
				other.State = "Ticking"
				other.DetonateAt = now + 0.35
			end
		end
	end
end

local function triggerCrossBarrage(stage: Model, token: number, orig: Vector3, z: DeidaraLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = DeidaraLayout.GROUND_Y
	local avoid: { Vector3 } = {}
	local center = HazardCore.PickSpacedPoint(orig, z, g, 20, avoid, DeidaraLayout.ToWorld)
	local diag = math.random() < 0.5
	local step = 14
	local offsets = if diag
		then { Vector3.zero, Vector3.new(step, 0, step), Vector3.new(-step, 0, step), Vector3.new(step, 0, -step), Vector3.new(-step, 0, -step) }
		else { Vector3.zero, Vector3.new(step, 0, 0), Vector3.new(-step, 0, 0), Vector3.new(0, 0, step), Vector3.new(0, 0, -step) }

	local visuals: { Instance } = {}
	local targets: { Vector3 } = {}
	for _, off in ipairs(offsets) do
		local wp = center + off
		local surfY = HazardCore.RaycastSurfaceY(hazardsFolder.Parent, wp.X, wp.Z, g)
		local tp = Vector3.new(wp.X, surfY, wp.Z)
		table.insert(targets, tp)
		local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, tp, 11.5, Palette.ClayWhite, Palette.BlastOrange, 0.54, 0.70)
		TweenService:Create(fill, TweenInfo.new(1.05, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.14, 11.2, 11.2), Transparency = 0.35 }):Play()
		local prism = HazardCore.MakePart(Vector3.new(3.2, 3.2, 3.2), CFrame.new(tp + Vector3.new(0, 34, 0)) * CFrame.Angles(math.rad(45), math.rad(45), 0), {
			Name = "FallingClayPrism", Material = Enum.Material.Limestone, Color = Palette.ClayWhite,
		})
		HazardCore.MarkDecor(prism); prism.Parent = hazardsFolder
		TweenService:Create(prism, TweenInfo.new(1.05, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = tp + Vector3.new(0, 1.4, 0) }):Play()
		table.insert(visuals, outer); table.insert(visuals, fill); table.insert(visuals, prism)
	end

	task.wait(1.05)
	for _, v in ipairs(visuals) do if v.Parent then v:Destroy() end end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	for _, tp in ipairs(targets) do
		local boom = HazardCore.MakePart(Vector3.new(3, 3, 3), CFrame.new(tp + Vector3.new(0, 1.6, 0)), {
			Name = "CrossClayBlast", Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.BlastYellow, Transparency = 0.16,
		})
		HazardCore.MarkDecor(boom); boom.Parent = hazardsFolder
		TweenService:Create(boom, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(12, 12, 12), Transparency = 1 }):Play()
		HazardCore.ApplyAoE(tp, 6.2, 11, 28, 22, 14)
		task.delay(0.36, function() if boom.Parent then boom:Destroy() end end)
	end
end

local function triggerThermalVent(stage: Model, token: number, orig: Vector3, z: DeidaraLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = DeidaraLayout.GROUND_Y
	local side = if math.random() < 0.5 then -1 else 1
	local ventPos = DeidaraLayout.ToWorld(orig, side * 32, g, z.CenterF)
	local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, ventPos, 15.5, Palette.BlastOrange, Palette.BlastYellow, 0.54, 0.70)
	TweenService:Create(fill, TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.14, 15.2, 15.2), Transparency = 0.34 }):Play()
	task.wait(0.9)
	outer:Destroy(); fill:Destroy()
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(DeidaraHazards.Sounds, "VentBlast", ventPos, 0.55)
	local host = HazardCore.MakePart(Vector3.new(1, 1, 1), CFrame.new(ventPos + Vector3.new(0, 0.8, 0)), { Name = "ThermalVentHost", Transparency = 1 })
	HazardCore.MarkDecor(host); host.Parent = hazardsFolder
	HazardCore.EmitBurst(host, Palette.BlastOrange, 2.4, 16, 10, 24, 0.55)
	HazardCore.ApplyAoE(ventPos, 8.2, 11, 28, 24, 22)
	task.delay(0.7, function() if host.Parent then host:Destroy() end end)
end

function DeidaraHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function DeidaraHazards.StartForChamber(stage: Model, chamber: Model, z: DeidaraLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards"); if existing then existing:Destroy() end
	if z.Category == "Event" then return end

	local hazardsFolder = Instance.new("Folder"); hazardsFolder.Name = "Hazards"; hazardsFolder.Parent = chamber
	local orig = stage:GetPivot().Position
	local g = DeidaraLayout.GROUND_Y
	local safePos = DeidaraLayout.ToWorld(orig, 0, g + 3.2, z.EntryF)
	local mines = buildChainMines(orig, z, hazardsFolder)
	local nextCrossAt = os.clock() + 4.4
	local nextVentAt = os.clock() + 6.8

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, g, safePos, 300)

			for _, mine in ipairs(mines) do
				if mine.State == "Ticking" then
					mine.Core.Color = if math.sin(now * 38) > 0 then Palette.BlastYellow else Palette.BlastOrange
					if now >= mine.DetonateAt then
						detonateMine(mine, mines, hazardsFolder)
					end
				end
			end

			for _, p in ipairs(Players:GetPlayers()) do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and r.Position.Y >= g - 1 and r.Position.Y <= g + 9 then
					for _, mine in ipairs(mines) do
						if mine.State == "Armed" and Vector3.new(r.Position.X - mine.Pos.X, 0, r.Position.Z - mine.Pos.Z).Magnitude <= 8.5 then
							mine.State = "Ticking"
							mine.DetonateAt = now + 0.85
							HazardCore.PlayOptionalSound(DeidaraHazards.Sounds, "ClayArm", mine.Pos, 0.5)
						end
					end
				end
			end

			if now >= nextCrossAt then
				nextCrossAt = now + 6.4
				task.spawn(triggerCrossBarrage, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextVentAt then
				nextVentAt = now + 7.8
				task.spawn(triggerThermalVent, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.10)
		end
	end)
end

return DeidaraHazards
