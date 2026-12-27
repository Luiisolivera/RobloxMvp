--!strict
-- Trampas únicas del Estadio Chunin (Gaara):
--   1. Embudo de Arenas Movedizas (QuicksandVortex): atrae jugadores y enemigos 1.4 s y cierra con estallido.
--   2. Géiseres de Arena Presurizada (SandGeyser): aviso en el suelo y columna vertical con empuje aéreo.
--   3. Ola Rasante de Arena (SandWaveSweep): ola baja que barre horizontalmente un carril telegrafiado.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local GaaraLayout = require(script.Parent:WaitForChild("GaaraLayout"))
local Palette = GaaraLayout.Palette

local GaaraHazards = {}

GaaraHazards.Sounds = {
	SandPull = "",
	SandBurst = "",
	SandWave = "",
}

type QuicksandPit = {
	Pos: Vector3,
	Radius: number,
	Ring: Part,
	Core: Part,
	State: "Armed" | "Pulling" | "Cooldown",
	EndsAt: number,
}

local function buildQuicksandPits(orig: Vector3, z: GaaraLayout.ZoneDef, hazardsFolder: Folder): { QuicksandPit }
	local groundY = GaaraLayout.GROUND_Y
	local pits: { QuicksandPit } = {}
	local defs = if z.Category == "Boss"
		then { { -56, 118 }, { 56, 118 }, { -48, 198 }, { 48, 198 } }
		else { { -28, z.CenterF - 14 }, { 28, z.CenterF + 16 } }

	for i, pt in ipairs(defs) do
		local wp = GaaraLayout.ToWorld(orig, pt[1], groundY, pt[2])
		local ring = HazardCore.MakePart(Vector3.new(0.24, 18, 18), CFrame.new(wp + Vector3.new(0, 0.34, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "QuicksandRing_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sand, Color = Palette.SandShadow,
		})
		local core = HazardCore.MakePart(Vector3.new(0.18, 11, 11), CFrame.new(wp + Vector3.new(0, 0.52, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "QuicksandCore_" .. tostring(i), Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sand, Color = Palette.SandstoneShade,
		})
		HazardCore.MarkDecor(ring)
		HazardCore.MarkDecor(core)
		ring.Parent = hazardsFolder
		core.Parent = hazardsFolder
		table.insert(pits, { Pos = wp, Radius = 9.0, Ring = ring, Core = core, State = "Armed", EndsAt = 0 })
	end
	return pits
end

local function triggerSandGeyser(stage: Model, token: number, orig: Vector3, z: GaaraLayout.ZoneDef, hazardsFolder: Folder, avoid: { Vector3 })
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local groundY = GaaraLayout.GROUND_Y
	local candidate = HazardCore.PickSpacedPoint(orig, z, groundY, 26, avoid, GaaraLayout.ToWorld)
	local surfY = HazardCore.RaycastSurfaceY(hazardsFolder.Parent, candidate.X, candidate.Z, groundY)
	local pos = Vector3.new(candidate.X, surfY, candidate.Z)

	local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, pos, 16, Palette.SandWaveCrest, Palette.BrazierFlame, 0.54, 0.70)
	TweenService:Create(fill, TweenInfo.new(0.95, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.14, 15.6, 15.6), Transparency = 0.36,
	}):Play()

	task.wait(0.95)
	if outer.Parent then outer:Destroy() end
	if fill.Parent then fill:Destroy() end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(GaaraHazards.Sounds, "SandBurst", pos, 0.6)
	local col = HazardCore.MakePart(Vector3.new(2, 10, 10), CFrame.new(pos + Vector3.new(0, 1, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
		Name = "SandGeyserColumn", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Sand, Color = Palette.SandGolden, Transparency = 0.12,
	})
	HazardCore.MarkDecor(col)
	col.Parent = hazardsFolder
	HazardCore.EmitBurst(col, Palette.SandWaveCrest, 2.2, 14, 8, 22, 0.65)
	TweenService:Create(col, TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = Vector3.new(22, 12, 12), Position = pos + Vector3.new(0, 11, 0), Transparency = 0.55,
	}):Play()

	HazardCore.ApplyAoE(pos, 8.2, 12, 30, 16, 30)
	task.delay(0.32, function()
		if col.Parent then HazardCore.FadeAndDestroy(col, 0.35) end
	end)
end

local function triggerSandWaveSweep(stage: Model, token: number, orig: Vector3, z: GaaraLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local groundY = GaaraLayout.GROUND_Y
	local halfX = if z.Shape == "Circle" and z.Radius then z.Radius * 0.66 else (z.MaxX - z.MinX) * 0.45
	local targetF = z.CenterF + (math.random() * 2 - 1) * 18
	local fromLeft = math.random() < 0.5
	local startX = if fromLeft then -halfX else halfX
	local endX = -startX
	local startPos = GaaraLayout.ToWorld(orig, startX, groundY + 1.8, targetF)
	local endPos = GaaraLayout.ToWorld(orig, endX, groundY + 1.8, targetF)

	local lane = HazardCore.MakePart(Vector3.new(halfX * 2, 0.16, 12), GaaraLayout.ToCFrame(orig, 0, groundY + 0.54, targetF, 0), {
		Name = "SandWaveLane", Material = Enum.Material.Neon, Color = Palette.PortalAmber, Transparency = 0.72,
	})
	HazardCore.MarkDecor(lane)
	lane.Parent = hazardsFolder
	task.wait(0.95)
	lane:Destroy()
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end

	HazardCore.PlayOptionalSound(GaaraHazards.Sounds, "SandWave", startPos, 0.55)
	local wave = HazardCore.MakePart(Vector3.new(5.5, 4.6, 13.5), CFrame.new(startPos), {
		Name = "SweepingSandWave", Material = Enum.Material.Sand, Color = Palette.SandGolden,
	})
	HazardCore.MarkDecor(wave)
	wave.Parent = hazardsFolder
	local dur = 1.65
	TweenService:Create(wave, TweenInfo.new(dur, Enum.EasingStyle.Linear), { Position = endPos }):Play()

	local hitP: { [Player]: boolean } = {}
	local hitE: { [Model]: boolean } = {}
	local t0 = os.clock()
	while wave.Parent and os.clock() - t0 < dur and HazardCore.IsTokenValid(stage, token) do
		local wp = wave.Position
		for _, p in ipairs(Players:GetPlayers()) do
			if not hitP[p] then
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and math.abs(r.Position.X - wp.X) <= 4.5 and math.abs(r.Position.Z - wp.Z) <= 7.2 then
					hitP[p] = true
					HazardCore.DamagePlayerSafe(p, 11, 1)
					HazardCore.PushBody(r, Vector3.new(endX - startX, 0, 0), 28, 12)
				end
			end
		end
		local ef = workspace:FindFirstChild("ActiveEnemies")
		if ef then
			for _, e in ipairs(ef:GetChildren()) do
				if e:IsA("Model") and not hitE[e] then
					local er = (e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart) :: BasePart?
					local eh = e:FindFirstChildOfClass("Humanoid")
					if er and er:IsA("BasePart") and eh and eh.Health > 0 and math.abs(er.Position.X - wp.X) <= 5 and math.abs(er.Position.Z - wp.Z) <= 7.5 then
						hitE[e] = true
						eh:TakeDamage(26)
						HazardCore.PushBody(er, Vector3.new(endX - startX, 0, 0), 24, 10)
					end
				end
			end
		end
		task.wait(0.08)
	end
	if wave.Parent then wave:Destroy() end
end

function GaaraHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function GaaraHazards.StartForChamber(stage: Model, chamber: Model, z: GaaraLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards")
	if existing then existing:Destroy() end
	if z.Category == "Event" then return end

	local hazardsFolder = Instance.new("Folder")
	hazardsFolder.Name = "Hazards"
	hazardsFolder.Parent = chamber

	local orig = stage:GetPivot().Position
	local groundY = GaaraLayout.GROUND_Y
	local safePos = GaaraLayout.ToWorld(orig, 0, groundY + 3.2, z.EntryF)
	local pits = buildQuicksandPits(orig, z, hazardsFolder)
	local nextGeyserAt = os.clock() + 3.6
	local nextWaveAt = os.clock() + 7.2

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, groundY, safePos, 320)

			for _, pit in ipairs(pits) do
				if pit.State == "Pulling" then
					HazardCore.PullBodiesToward(pit.Pos, pit.Radius + 4.5, 22, 12)
					pit.Core.Color = if math.sin(now * 28) > 0 then Palette.PortalAmber else Palette.SandstoneShade
					if now >= pit.EndsAt then
						pit.State = "Cooldown"
						pit.EndsAt = now + 7.5
						pit.Core.Color = Palette.SandShadow
						HazardCore.ApplyAoE(pit.Pos, pit.Radius * 0.85, 13, 30, 14, 22)
						HazardCore.EmitBurst(pit.Core, Palette.SandGolden, 2.2, 12, 8, 20, 0.6)
					end
				elseif pit.State == "Cooldown" and now >= pit.EndsAt then
					pit.State = "Armed"
					pit.Core.Color = Palette.SandstoneShade
				end
			end

			for _, p in ipairs(Players:GetPlayers()) do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and r.Position.Y >= groundY - 1 and r.Position.Y <= groundY + 10 then
					for _, pit in ipairs(pits) do
						if pit.State == "Armed" and Vector3.new(r.Position.X - pit.Pos.X, 0, r.Position.Z - pit.Pos.Z).Magnitude <= pit.Radius then
							pit.State = "Pulling"
							pit.EndsAt = now + 1.4
							HazardCore.PlayOptionalSound(GaaraHazards.Sounds, "SandPull", pit.Pos, 0.5)
						end
					end
				end
			end

			if now >= nextGeyserAt then
				nextGeyserAt = now + 5.2
				local avoid: { Vector3 } = {}
				task.spawn(triggerSandGeyser, stage, token, orig, z, hazardsFolder, avoid)
			end
			if now >= nextWaveAt then
				nextWaveAt = now + 8.6
				task.spawn(triggerSandWaveSweep, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.10)
		end
	end)
end

return GaaraHazards
