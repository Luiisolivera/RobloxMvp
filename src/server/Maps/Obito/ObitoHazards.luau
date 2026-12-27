--!strict
-- Trampas únicas de la Dimensión Kamui (Obito), reestilizadas a la paleta auténtica de concreto frío,
-- distorsión pálida y acentos carmesí Sharingan (sin neón morado):
--   1. Par de Distorsiones Kamui (KamuiWarpPair): dos vórtices concéntricos blanco-abismo (cooldown 2.5 s).
--   2. Zonas de Desfase del Concreto (PhasingVoidZones): losas que parpadean 1.1 s y se desfasan 2.4 s.
--   3. Barrido de Haz Sharingan-Kamui (SweepingKamuiBeam): barrido en arco de 80° durante 2.4 s.

local Players = game:GetService("Players")

local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local ObitoLayout = require(script.Parent:WaitForChild("ObitoLayout"))
local Palette = ObitoLayout.Palette

local ObitoHazards = {}

ObitoHazards.Sounds = {
	KamuiWarp = "",
	VoidPhase = "",
	BeamSweep = "",
}

type WarpNode = {
	Pos: Vector3,
	Disc: Part,
}

local function buildWarpPair(orig: Vector3, z: ObitoLayout.ZoneDef, hazardsFolder: Folder): (WarpNode, WarpNode)
	local g = ObitoLayout.DECK_Y
	local offset = if z.Category == "Boss" then 54 else 30
	local pA = ObitoLayout.ToWorld(orig, -offset, g, z.CenterF - 14)
	local pB = ObitoLayout.ToWorld(orig, offset, g, z.CenterF + 14)
	local function makeDisc(name: string, pos: Vector3, ringCol: Color3): Part
		local outer = HazardCore.MakePart(Vector3.new(0.18, 11.4, 11.4), CFrame.new(pos + Vector3.new(0, 0.24, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = name .. "_Rim", Shape = Enum.PartType.Cylinder, Material = Enum.Material.Neon, Color = ringCol, Transparency = 0.42,
		})
		local inner = HazardCore.MakePart(Vector3.new(0.20, 7.6, 7.6), CFrame.new(pos + Vector3.new(0, 0.40, 0)) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = name, Shape = Enum.PartType.Cylinder, Material = Enum.Material.SmoothPlastic, Color = Palette.AbyssBlack, Transparency = 0.14,
		})
		HazardCore.MarkDecor(outer)
		HazardCore.MarkDecor(inner)
		outer.Parent = hazardsFolder
		inner.Parent = hazardsFolder
		return inner
	end
	return { Pos = pA, Disc = makeDisc("KamuiWarpA", pA, Palette.RiftSpiral) },
		{ Pos = pB, Disc = makeDisc("KamuiWarpB", pB, Palette.RiftSpiral) }
end

local function triggerPhasingVoid(stage: Model, token: number, orig: Vector3, z: ObitoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = ObitoLayout.DECK_Y
	local avoid: { Vector3 } = {}
	local center = HazardCore.PickSpacedPoint(orig, z, g, 24, avoid, ObitoLayout.ToWorld)
	local zone = HazardCore.MakePart(Vector3.new(18, 0.20, 18), CFrame.new(center + Vector3.new(0, 0.30, 0)), {
		Name = "PhasingVoidTile", Material = Enum.Material.Concrete, Color = Palette.AbyssBlack, Transparency = 0.65,
	})
	HazardCore.MarkDecor(zone); zone.Parent = hazardsFolder

	-- Parpadeo de aviso (1.1 s)
	local t = 0
	while t < 1.1 and HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent do
		zone.Transparency = if math.floor(t * 8) % 2 == 0 then 0.28 else 0.78
		task.wait(0.12)
		t += 0.12
	end
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		if zone.Parent then zone:Destroy() end
		return
	end

	-- Distorsión activa (2.4 s) con borde carmesí de peligro legible sobre el concreto frío
	zone.Material = Enum.Material.Neon
	zone.Color = Palette.SharinganAccent
	zone.Transparency = 0.32
	HazardCore.PlayOptionalSound(ObitoHazards.Sounds, "VoidPhase", center, 0.55)
	local elapsed = 0
	while elapsed < 2.4 and HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent do
		HazardCore.ApplyAoE(center, 9.6, 5, 14, 24, 14)
		task.wait(0.4)
		elapsed += 0.4
	end
	HazardCore.FadeAndDestroy(zone, 0.3)
end

local function triggerSweepingBeam(stage: Model, token: number, orig: Vector3, z: ObitoLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then return end
	local g = ObitoLayout.DECK_Y
	local pivotPos = ObitoLayout.ToWorld(orig, 0, g + 4.0, z.CenterF - 24)
	local length = if z.Category == "Boss" then 92 else 58
	local startAngle = math.rad(-40)

	local host = HazardCore.MakePart(Vector3.new(0.4, 0.4, 0.4), CFrame.new(pivotPos), { Name = "KamuiSweepHost", Transparency = 1 })
	HazardCore.MarkDecor(host)
	local a0 = Instance.new("Attachment"); a0.WorldPosition = pivotPos; a0.Parent = host
	local a1 = Instance.new("Attachment"); a1.WorldPosition = pivotPos + Vector3.new(math.sin(startAngle) * length, 0, -math.cos(startAngle) * length); a1.Parent = host
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0; beam.Attachment1 = a1
	beam.Width0 = 0.6; beam.Width1 = 0.6
	beam.Color = ColorSequence.new(Palette.RiftSpiral)
	beam.Transparency = NumberSequence.new(0.58)
	beam.LightEmission = 0.72; beam.FaceCamera = true; beam.Parent = host
	host.Parent = hazardsFolder

	task.wait(0.9)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		if host.Parent then host:Destroy() end
		return
	end

	HazardCore.PlayOptionalSound(ObitoHazards.Sounds, "BeamSweep", pivotPos, 0.6)
	beam.Color = ColorSequence.new(Palette.SharinganAccent, Palette.RiftSpiral)
	beam.Width0 = 2.0; beam.Width1 = 2.2
	beam.Transparency = NumberSequence.new(0.12)

	local dur = 2.4
	local dt = 0.1
	local elapsed = 0
	while elapsed < dur and HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent do
		local ang = math.rad(-40 + (elapsed / dur) * 80)
		local endPos = pivotPos + Vector3.new(math.sin(ang) * length, 0, -math.cos(ang) * length)
		a1.WorldPosition = endPos
		HazardCore.ApplyLineDamage(pivotPos, endPos, 3.6, 5, 16, 0.72, 0.5)
		task.wait(dt)
		elapsed += dt
	end
	if host.Parent then host:Destroy() end
end

function ObitoHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function ObitoHazards.StartForChamber(stage: Model, chamber: Model, z: ObitoLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards"); if existing then existing:Destroy() end
	if z.Category == "Event" then return end

	local hazardsFolder = Instance.new("Folder"); hazardsFolder.Name = "Hazards"; hazardsFolder.Parent = chamber
	local orig = stage:GetPivot().Position
	local g = ObitoLayout.DECK_Y
	local safePos = ObitoLayout.ToWorld(orig, 0, g + 3.2, z.EntryF)
	local warpA, warpB = buildWarpPair(orig, z, hazardsFolder)
	local warpCooldown: { [Player]: number } = {}

	local nextPhase = os.clock() + 3.2
	local nextBeam = os.clock() + 6.4

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, g, safePos, 300)

			-- Teletransporte Kamui con cooldown de 2.5 s por jugador
			for _, p in ipairs(Players:GetPlayers()) do
				local r = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if r and (warpCooldown[p] or 0) <= now and math.abs(r.Position.Y - g) <= 9 then
					if Vector3.new(r.Position.X - warpA.Pos.X, 0, r.Position.Z - warpA.Pos.Z).Magnitude <= 5.2 then
						warpCooldown[p] = now + 2.5
						r.CFrame = CFrame.new(warpB.Pos + Vector3.new(0, 3.2, 0))
						HazardCore.PlayOptionalSound(ObitoHazards.Sounds, "KamuiWarp", warpB.Pos, 0.55)
					elseif Vector3.new(r.Position.X - warpB.Pos.X, 0, r.Position.Z - warpB.Pos.Z).Magnitude <= 5.2 then
						warpCooldown[p] = now + 2.5
						r.CFrame = CFrame.new(warpA.Pos + Vector3.new(0, 3.2, 0))
						HazardCore.PlayOptionalSound(ObitoHazards.Sounds, "KamuiWarp", warpA.Pos, 0.55)
					end
				end
			end

			if now >= nextPhase then
				nextPhase = now + 5.8
				task.spawn(triggerPhasingVoid, stage, token, orig, z, hazardsFolder)
			end
			if now >= nextBeam then
				nextBeam = now + 8.6
				task.spawn(triggerSweepingBeam, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.12)
		end
	end)
end

return ObitoHazards
