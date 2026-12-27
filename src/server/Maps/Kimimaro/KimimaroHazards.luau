--!strict
-- Trampas únicas del Bosque de Kimimaro (SIN bombas de papel de Zabuza, 0 luces dinámicas continuas):
--   1. Parches de Espinas Óseas Latentes (SawarabiSnare): al pisarlos crujen 0.65 s y brotan púas.
--   2. Obeliscos de Falanges (TeshiSendan): tótems laterales trazan una línea Beam y disparan ráfagas de hueso.
--   3. Oleada Lineal de Helecho Óseo (SawarabiWave): línea progresiva de 4 brotes óseos cruzando la sala.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Core = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("NonLinearMapCore"))
local HazardCore = require(script.Parent.Parent:WaitForChild("Shared"):WaitForChild("HazardCore"))
local KimimaroLayout = require(script.Parent:WaitForChild("KimimaroLayout"))
local Palette = KimimaroLayout.Palette

local KimimaroHazards = {}

KimimaroHazards.Sounds = {
	BoneCrack = "",
	BoneErupt = "",
	BoneDart = "",
}

local TEMPLATE_BONE_PATCHES: { [string]: { { X: number, F: number } } } = {
	Combat_ClaroFlores = { { X = -26, F = 44 }, { X = 26, F = 72 } },
	Combat_AvenidaCostillas = { { X = -20, F = 58 }, { X = 20, F = 96 } },
	Combat_SantuarioHuesos = { { X = -34, F = 46 }, { X = 34, F = 46 }, { X = -24, F = 82 } },
	Combat_BarrancoQuebrado = { { X = -24, F = 48 }, { X = 24, F = 74 } },
	Combat_ArboledaBambu = { { X = -22, F = 50 }, { X = 22, F = 86 } },
}

local function buildBoneClusterModel(centerPos: Vector3, scale: number): Model
	local m = Instance.new("Model")
	m.Name = "EruptingBoneCluster"
	local cf = CFrame.new(centerPos)
	local specs = {
		{ Off = Vector3.new(0, 0, 0), W = 1.9 * scale, H = 8.4 * scale, Tilt = Vector3.new(6, 0, -4) },
		{ Off = Vector3.new(-1.9 * scale, 0, 1.0 * scale), W = 1.4 * scale, H = 5.8 * scale, Tilt = Vector3.new(-16, 20, 22) },
		{ Off = Vector3.new(1.9 * scale, 0, -0.9 * scale), W = 1.5 * scale, H = 6.4 * scale, Tilt = Vector3.new(14, -24, -20) },
	}
	for i, sp in ipairs(specs) do
		local spike = HazardCore.MakeWedge(
			Vector3.new(sp.W, sp.H, sp.W),
			cf * CFrame.new(sp.Off + Vector3.new(0, sp.H * 0.5, 0))
				* CFrame.Angles(math.rad(sp.Tilt.X), math.rad(sp.Tilt.Y), math.rad(sp.Tilt.Z)),
			{
				Name = "BoneSpike_" .. tostring(i),
				Material = Enum.Material.SmoothPlastic,
				Color = if i == 1 then Palette.BoneIvory else Palette.BoneMid,
			}
		)
		HazardCore.MarkDecor(spike)
		spike.Parent = m
	end
	m.WorldPivot = cf
	return m
end

local function spawnBoneEruption(hazardsFolder: Folder, groundPos: Vector3, scale: number, radius: number, playerDmg: number, enemyDmg: number)
	HazardCore.PlayOptionalSound(KimimaroHazards.Sounds, "BoneErupt", groundPos, 0.6)
	local startCf = CFrame.new(groundPos + Vector3.new(0, -7.2 * scale, 0))
	local upCf = CFrame.new(groundPos + Vector3.new(0, -0.2, 0))
	local cluster = buildBoneClusterModel(startCf.Position, scale)
	cluster.Parent = hazardsFolder

	local dustHost = HazardCore.MakePart(Vector3.new(1, 1, 1), CFrame.new(groundPos + Vector3.new(0, 0.6, 0)), {
		Name = "BoneDustHost", Transparency = 1,
	})
	HazardCore.MarkDecor(dustHost)
	dustHost.Parent = hazardsFolder
	HazardCore.EmitBurst(dustHost, Palette.BoneMid, 1.5 * scale, 12, 6, 16, 0.6)

	local alpha = Instance.new("NumberValue")
	local conn = alpha:GetPropertyChangedSignal("Value"):Connect(function()
		if cluster.Parent then
			cluster:PivotTo(startCf:Lerp(upCf, alpha.Value))
		end
	end)
	local riseTw = TweenService:Create(alpha, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Value = 1 })
	riseTw:Play()
	riseTw.Completed:Once(function()
		conn:Disconnect()
		alpha:Destroy()
		task.delay(0.7, function()
			if dustHost.Parent then dustHost:Destroy() end
			if cluster.Parent then
				for _, d in ipairs(cluster:GetDescendants()) do
					if d:IsA("BasePart") then
						HazardCore.FadeAndDestroy(d, 0.42)
					end
				end
				task.delay(0.46, function()
					if cluster.Parent then cluster:Destroy() end
				end)
			end
		end)
	end)

	HazardCore.ApplyAoE(groundPos, radius, playerDmg, enemyDmg, 24, 18)
end

-- 1. Parches de espinas óseas latentes (top BaseRing = +0.42 | Core = +0.58, holgura limpia >= 0.16)
type BonePatchState = {
	Pos: Vector3,
	Radius: number,
	BaseRing: Part,
	InnerPlate: Part,
	State: "Armed" | "Telegraph" | "Cooldown",
	StateEndsAt: number,
}

local function buildBonePatches(orig: Vector3, z: KimimaroLayout.ZoneDef, hazardsFolder: Folder): { BonePatchState }
	local groundY = KimimaroLayout.GROUND_Y
	local defs = TEMPLATE_BONE_PATCHES[z.Id]
	local list: { BonePatchState } = {}
	if not defs then
		return list
	end
	for i, pt in ipairs(defs) do
		local worldPos = KimimaroLayout.ToWorld(orig, pt.X, groundY, pt.F)
		local cf = CFrame.new(worldPos)
		local baseRing = HazardCore.MakePart(Vector3.new(0.28, 10.6, 10.6), cf * CFrame.new(0, 0.28, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BoneSnareRing_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Rock,
			Color = Palette.MossStoneDark,
		})
		local innerPlate = HazardCore.MakePart(Vector3.new(0.18, 8.2, 8.2), cf * CFrame.new(0, 0.49, 0) * CFrame.Angles(0, 0, math.rad(90)), {
			Name = "BoneSnareCore_" .. tostring(i),
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BoneJoint,
		})
		HazardCore.MarkDecor(baseRing)
		HazardCore.MarkDecor(innerPlate)
		baseRing.Parent = hazardsFolder
		innerPlate.Parent = hazardsFolder

		table.insert(list, {
			Pos = worldPos,
			Radius = 5.4,
			BaseRing = baseRing,
			InnerPlate = innerPlate,
			State = "Armed",
			StateEndsAt = 0,
		})
	end
	return list
end

-- 2. Obeliscos de falanges (TeshiSendan): tótems laterales que disparan proyectiles de hueso telegrafiados
type ObeliskTurret = {
	Origin: Vector3,
	Dir: Vector3,
	Length: number,
	Core: Part,
}

local function buildBoneObelisks(orig: Vector3, z: KimimaroLayout.ZoneDef, hazardsFolder: Folder): { ObeliskTurret }
	local groundY = KimimaroLayout.GROUND_Y
	local turrets: { ObeliskTurret } = {}
	local halfW = if z.Shape == "Circle" and z.Radius then z.Radius - 12 else (z.MaxX - z.MinX) * 0.5 - 6
	local fireFDefs = if z.Category == "Boss"
		then { { -1, z.CenterF - 24 }, { 1, z.CenterF + 22 } }
		else { { -1, z.CenterF - 14 }, { 1, z.CenterF + 18 } }

	for idx, fd in ipairs(fireFDefs) do
		local side = fd[1]
		local pf = fd[2]
		local worldBase = KimimaroLayout.ToWorld(orig, side * halfW, groundY, pf)
		local yaw = if side == -1 then -90 else 90
		local cf = CFrame.new(worldBase) * CFrame.Angles(0, math.rad(yaw), 0)

		local plinth = HazardCore.MakePart(Vector3.new(3.8, 1.4, 3.8), cf * CFrame.new(0, 0.7, 0), {
			Name = "TeshiPlinth_" .. tostring(idx), Material = Enum.Material.Rock, Color = Palette.MossStoneDark,
		})
		local body = HazardCore.MakePart(Vector3.new(2.2, 7.2, 2.2), cf * CFrame.new(0, 4.6, 0), {
			Name = "TeshiBody_" .. tostring(idx), Material = Enum.Material.SmoothPlastic, Color = Palette.BoneMid,
		})
		local core = HazardCore.MakePart(Vector3.new(1.2, 1.2, 1.2), cf * CFrame.new(0, 4.2, -1.3), {
			Name = "TeshiEmitter_" .. tostring(idx), Shape = Enum.PartType.Ball, Material = Enum.Material.Neon, Color = Palette.BoneIvory,
		})
		HazardCore.MarkDecor(plinth)
		HazardCore.MarkDecor(body)
		HazardCore.MarkDecor(core)
		plinth.Parent = hazardsFolder
		body.Parent = hazardsFolder
		core.Parent = hazardsFolder

		table.insert(turrets, {
			Origin = worldBase + Vector3.new(0, 3.4, 0),
			Dir = Vector3.new(-side, 0, 0),
			Length = halfW * 1.9,
			Core = core,
		})
	end
	return turrets
end

local function fireObeliskVolley(stage: Model, token: number, hazardsFolder: Folder, turret: ObeliskTurret)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		return
	end
	local endPos = turret.Origin + turret.Dir * turret.Length
	turret.Core.Color = Color3.fromRGB(240, 102, 72)

	-- Línea de aviso con Beam durante 0.9 s
	local beamHost = HazardCore.MakePart(Vector3.new(0.2, 0.2, 0.2), CFrame.new(turret.Origin), {
		Name = "TeshiWarnHost", Transparency = 1,
	})
	HazardCore.MarkDecor(beamHost)
	beamHost.Parent = hazardsFolder
	local a0 = Instance.new("Attachment")
	a0.WorldPosition = turret.Origin
	a0.Parent = beamHost
	local a1 = Instance.new("Attachment")
	a1.WorldPosition = endPos
	a1.Parent = beamHost
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.FaceCamera = true
	beam.Width0 = 0.85
	beam.Width1 = 0.85
	beam.LightEmission = 0.8
	beam.Color = ColorSequence.new(Color3.fromRGB(245, 118, 78))
	beam.Transparency = NumberSequence.new(0.35)
	beam.Parent = beamHost

	HazardCore.PlayOptionalSound(KimimaroHazards.Sounds, "BoneCrack", turret.Origin, 0.45)
	task.wait(0.9)
	beamHost:Destroy()
	turret.Core.Color = Palette.BoneIvory

	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		return
	end

	-- Ráfaga horizontal de 3 proyectiles de hueso (esquivables lateralmente)
	for shot = 1, 3 do
		if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
			return
		end
		HazardCore.PlayOptionalSound(KimimaroHazards.Sounds, "BoneDart", turret.Origin, 0.45)
		local dart = HazardCore.MakePart(Vector3.new(0.9, 0.9, 4.2), CFrame.lookAt(turret.Origin, endPos), {
			Name = "BoneDart",
			Material = Enum.Material.SmoothPlastic,
			Color = Palette.BoneIvory,
		})
		HazardCore.MarkDecor(dart)
		dart.Parent = hazardsFolder

		local travelTime = turret.Length / 68
		local tw = TweenService:Create(dart, TweenInfo.new(travelTime, Enum.EasingStyle.Linear), {
			CFrame = CFrame.lookAt(endPos, endPos + turret.Dir),
		})
		tw:Play()

		local hitPlayers: { [Player]: boolean } = {}
		local hitEnemies: { [Model]: boolean } = {}
		local stepStart = os.clock()
		task.spawn(function()
			while dart.Parent and os.clock() - stepStart < travelTime do
				local pos = dart.Position
				for _, p in ipairs(Players:GetPlayers()) do
					if not hitPlayers[p] then
						local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
						if root and (root.Position - pos).Magnitude <= 3.6 then
							hitPlayers[p] = true
							HazardCore.DamagePlayerSafe(p, 10, 1)
						end
					end
				end
				local ef = workspace:FindFirstChild("ActiveEnemies")
				if ef then
					for _, e in ipairs(ef:GetChildren()) do
						if e:IsA("Model") and not hitEnemies[e] then
							local eRoot = (e:FindFirstChild("HumanoidRootPart") or e.PrimaryPart) :: BasePart?
							local eHum = e:FindFirstChildOfClass("Humanoid")
							if eRoot and eRoot:IsA("BasePart") and eHum and eHum.Health > 0 and (eRoot.Position - pos).Magnitude <= 4.0 then
								hitEnemies[e] = true
								eHum:TakeDamage(20)
							end
						end
					end
				end
				task.wait(0.06)
			end
			if dart.Parent then
				dart:Destroy()
			end
		end)
		if shot < 3 then
			task.wait(0.22)
		end
	end
end

-- 3. Oleada lineal de helecho óseo (SawarabiWave): 4 brotes progresivos cruzando el claro
local function triggerSawarabiWave(stage: Model, token: number, orig: Vector3, z: KimimaroLayout.ZoneDef, hazardsFolder: Folder)
	if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
		return
	end
	local groundY = KimimaroLayout.GROUND_Y
	local chamber = hazardsFolder.Parent
	local minF = z.EntryF + 26
	local maxF = if z.Shape == "Circle" and z.Radius then z.CenterF + z.Radius * 0.42 else z.MaxF - 24
	if maxF <= minF then
		return
	end
	local targetF = minF + math.random() * (maxF - minF)
	local halfSpan = if z.Shape == "Circle" and z.Radius then z.Radius * 0.48 else (z.MaxX - z.MinX) * 0.36
	local dir = if math.random() < 0.5 then 1 else -1

	for step = 0, 3 do
		if not HazardCore.IsTokenValid(stage, token) or not hazardsFolder.Parent then
			return
		end
		local t = step / 3
		local lx = dir * (-halfSpan + t * halfSpan * 2)
		local wp = KimimaroLayout.ToWorld(orig, lx, groundY, targetF)
		local surfY = HazardCore.RaycastSurfaceY(chamber, wp.X, wp.Z, groundY)
		local pos = Vector3.new(wp.X, surfY, wp.Z)

		local outer, fill = HazardCore.CreateTelegraphDisc(hazardsFolder, pos, 14.5, Palette.BoneIvory, Color3.fromRGB(224, 96, 68), 0.56, 0.72)
		TweenService:Create(fill, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(0.14, 14.2, 14.2),
			Transparency = 0.36,
		}):Play()

		task.delay(0.85, function()
			if outer.Parent then outer:Destroy() end
			if fill.Parent then fill:Destroy() end
			if HazardCore.IsTokenValid(stage, token) and hazardsFolder.Parent then
				spawnBoneEruption(hazardsFolder, pos, 1.15, 7.6, 12, 28)
			end
		end)
		task.wait(0.32)
	end
end

function KimimaroHazards.StopChamber(stage: Model)
	HazardCore.StopStage(stage)
end

function KimimaroHazards.StopAll(stage: Model)
	HazardCore.StopStage(stage)
end

function KimimaroHazards.StartForChamber(stage: Model, chamber: Model, z: KimimaroLayout.ZoneDef)
	local token = HazardCore.NextToken(stage)
	local existing = chamber:FindFirstChild("Hazards")
	if existing then
		existing:Destroy()
	end
	if z.Category == "Event" then
		return
	end

	local hazardsFolder = Instance.new("Folder")
	hazardsFolder.Name = "Hazards"
	hazardsFolder.Parent = chamber

	local orig = stage:GetPivot().Position
	local groundY = KimimaroLayout.GROUND_Y
	local safePos = KimimaroLayout.ToWorld(orig, 0, groundY + 3.2, z.EntryF)

	local patches = buildBonePatches(orig, z, hazardsFolder)
	local turrets = buildBoneObelisks(orig, z, hazardsFolder)
	local nextVolleyAt = os.clock() + 3.8
	local turretIdx = 1
	local nextWaveAt = os.clock() + 6.0

	task.spawn(function()
		while stage.Parent and chamber.Parent and hazardsFolder.Parent and HazardCore.IsTokenValid(stage, token) do
			local now = os.clock()
			HazardCore.EnsureFallSafety(orig, groundY, safePos, 260)

			for _, patch in ipairs(patches) do
				if patch.State == "Telegraph" then
					if now >= patch.StateEndsAt then
						patch.State = "Cooldown"
						patch.StateEndsAt = now + 7.0
						patch.InnerPlate.Color = Palette.CliffShade
						patch.InnerPlate.Transparency = 0.55
						spawnBoneEruption(hazardsFolder, patch.Pos, 1.0, patch.Radius + 1.4, 12, 30)
					else
						patch.InnerPlate.Color = if math.sin(now * 34) > 0 then Color3.fromRGB(224, 96, 68) else Palette.BoneIvory
					end
				elseif patch.State == "Cooldown" and now >= patch.StateEndsAt then
					patch.State = "Armed"
					patch.InnerPlate.Color = Palette.BoneJoint
					patch.InnerPlate.Transparency = 0
				end
			end

			for _, p in ipairs(Players:GetPlayers()) do
				local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
				if root and root.Position.Y >= groundY - 1 and root.Position.Y <= groundY + 8 then
					for _, patch in ipairs(patches) do
						if patch.State == "Armed" then
							local dist = Vector3.new(root.Position.X - patch.Pos.X, 0, root.Position.Z - patch.Pos.Z).Magnitude
							if dist <= patch.Radius then
								patch.State = "Telegraph"
								patch.StateEndsAt = now + 0.65
								HazardCore.PlayOptionalSound(KimimaroHazards.Sounds, "BoneCrack", patch.Pos, 0.5)
							end
						end
					end
				end
			end

			if #turrets > 0 and now >= nextVolleyAt then
				nextVolleyAt = now + 5.8
				local turret = turrets[((turretIdx - 1) % #turrets) + 1]
				turretIdx += 1
				task.spawn(fireObeliskVolley, stage, token, hazardsFolder, turret)
			end

			if z.Category ~= "Event" and now >= nextWaveAt then
				nextWaveAt = now + 6.4
				task.spawn(triggerSawarabiWave, stage, token, orig, z, hazardsFolder)
			end

			task.wait(0.10)
		end
	end)
end

return KimimaroHazards
