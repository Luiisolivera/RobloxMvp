--!strict
-- Utilidades compartidas para sistemas de trampas interactivas en mapas del arco de Naruto.
-- Garantiza:
--   * 1 solo loop cancelable por token por escenario.
--   * Emisores puntuales (Rate = 0 + :Emit) y destrucción limpia de efectos temporales.
--   * Raycast filtrado a Structures para apoyar avisos sobre elevaciones.
--   * Separación mínima entre telegraphs y recuperación segura contra caídas.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local HazardCore = {}

local stageTokens: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any

function HazardCore.NextToken(stage: Model): number
	local token = (stageTokens[stage] or 0) + 1
	stageTokens[stage] = token
	return token
end

function HazardCore.IsTokenValid(stage: Model, token: number): boolean
	return stage.Parent ~= nil and stageTokens[stage] == token
end

function HazardCore.StopStage(stage: Model)
	stageTokens[stage] = (stageTokens[stage] or 0) + 1
end

function HazardCore.MakePart(size: Vector3, cf: CFrame, props: { [string]: any }?): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	return p
end

function HazardCore.MakeWedge(size: Vector3, cf: CFrame, props: { [string]: any }?): WedgePart
	local p = Instance.new("WedgePart")
	p.Anchored = true
	p.Size = size
	p.CFrame = cf
	if props then
		for k, v in pairs(props) do
			(p :: any)[k] = v
		end
	end
	return p
end

function HazardCore.MarkDecor(p: BasePart)
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
end

function HazardCore.DamagePlayerSafe(player: Player, amount: number, minHp: number?)
	local char = player.Character
	local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
	if not hum or hum.Health <= 0 then
		return
	end
	if minHp then
		hum.Health = math.max(minHp, hum.Health - amount)
	else
		hum:TakeDamage(amount)
	end
end

function HazardCore.PushBody(root: BasePart, dir: Vector3, speed: number, upLift: number)
	local flat = Vector3.new(dir.X, 0, dir.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, -1)
	else
		flat = flat.Unit
	end
	pcall(function()
		root.AssemblyLinearVelocity = flat * speed + Vector3.new(0, upLift, 0)
	end)
end

-- Atrae jugadores y enemigos vivos hacia un centro (arenas movedizas, gravedad Rinnegan, etc.)
function HazardCore.PullBodiesToward(center: Vector3, radius: number, pullSpeed: number, maxDeltaY: number?)
	local yLimit = maxDeltaY or 14
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root then
			local delta = center - root.Position
			local flat = Vector3.new(delta.X, 0, delta.Z)
			if flat.Magnitude > 1.2 and flat.Magnitude <= radius and math.abs(delta.Y) <= yLimit then
				pcall(function()
					root.AssemblyLinearVelocity = flat.Unit * pullSpeed + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
				end)
			end
		end
	end

	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if enemiesFolder then
		for _, enemy in ipairs(enemiesFolder:GetChildren()) do
			if enemy:IsA("Model") then
				local eHum = enemy:FindFirstChildOfClass("Humanoid")
				local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
				if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") then
					local delta = center - eRoot.Position
					local flat = Vector3.new(delta.X, 0, delta.Z)
					if flat.Magnitude > 1.2 and flat.Magnitude <= radius and math.abs(delta.Y) <= yLimit then
						pcall(function()
							eRoot.AssemblyLinearVelocity = flat.Unit * (pullSpeed * 0.85) + Vector3.new(0, eRoot.AssemblyLinearVelocity.Y, 0)
						end)
					end
				end
			end
		end
	end
end

-- Ralentización temporal segura (guarda WalkSpeed base en atributo para evitar deriva acumulativa)
function HazardCore.ApplyTempSlow(hum: Humanoid, factor: number, duration: number)
	if hum.Health <= 0 then
		return
	end
	local baseSpeed = (hum:GetAttribute("HazardBaseSpeed") :: number?) or hum.WalkSpeed
	hum:SetAttribute("HazardBaseSpeed", baseSpeed)
	local token = ((hum:GetAttribute("HazardSlowToken") :: number?) or 0) + 1
	hum:SetAttribute("HazardSlowToken", token)
	hum.WalkSpeed = math.max(6, baseSpeed * math.clamp(factor, 0.35, 1.0))
	task.delay(duration, function()
		if hum.Parent and hum:GetAttribute("HazardSlowToken") == token then
			hum.WalkSpeed = baseSpeed
			hum:SetAttribute("HazardBaseSpeed", nil)
		end
	end)
end

function HazardCore.ApplyAoE(
	center: Vector3,
	radius: number,
	playerDmg: number,
	enemyDmg: number,
	knockSpeed: number,
	upLift: number?
)
	local lift = upLift or 16
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root then
			local delta = root.Position - center
			local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
			if flatDist <= radius and math.abs(delta.Y) <= 13 then
				HazardCore.DamagePlayerSafe(p, playerDmg, 1)
				if knockSpeed > 0 then
					HazardCore.PushBody(root, delta, knockSpeed, lift)
				end
			end
		end
	end

	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if enemiesFolder then
		for _, enemy in ipairs(enemiesFolder:GetChildren()) do
			if enemy:IsA("Model") then
				local eHum = enemy:FindFirstChildOfClass("Humanoid")
				local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
				if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") then
					local delta = eRoot.Position - center
					local flatDist = Vector3.new(delta.X, 0, delta.Z).Magnitude
					if flatDist <= radius and math.abs(delta.Y) <= 13 then
						eHum:TakeDamage(enemyDmg)
						if knockSpeed > 0 then
							HazardCore.PushBody(eRoot, delta, knockSpeed * 0.78, lift * 0.75)
						end
					end
				end
			end
		end
	end
end

function HazardCore.ApplyLineDamage(
	startPos: Vector3,
	endPos: Vector3,
	halfWidth: number,
	playerDmg: number,
	enemyDmg: number,
	slowFactor: number?,
	slowDuration: number?
)
	local ab = Vector3.new(endPos.X - startPos.X, 0, endPos.Z - startPos.Z)
	local abLenSq = ab.X * ab.X + ab.Z * ab.Z
	if abLenSq < 0.01 then
		return
	end

	local function distToSeg(pt: Vector3): number
		local ap = Vector3.new(pt.X - startPos.X, 0, pt.Z - startPos.Z)
		local t = math.clamp((ap.X * ab.X + ap.Z * ab.Z) / abLenSq, 0, 1)
		local proj = Vector3.new(startPos.X + ab.X * t, 0, startPos.Z + ab.Z * t)
		return Vector3.new(pt.X - proj.X, 0, pt.Z - proj.Z).Magnitude
	end

	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		local hum = if char then char:FindFirstChildOfClass("Humanoid") else nil
		if root and hum and hum.Health > 0 and math.abs(root.Position.Y - startPos.Y) <= 12 then
			if distToSeg(root.Position) <= halfWidth then
				HazardCore.DamagePlayerSafe(p, playerDmg, 1)
				if slowFactor and slowDuration then
					HazardCore.ApplyTempSlow(hum, slowFactor, slowDuration)
				end
			end
		end
	end

	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if enemiesFolder then
		for _, enemy in ipairs(enemiesFolder:GetChildren()) do
			if enemy:IsA("Model") then
				local eHum = enemy:FindFirstChildOfClass("Humanoid")
				local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
				if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") and math.abs(eRoot.Position.Y - startPos.Y) <= 12 then
					if distToSeg(eRoot.Position) <= halfWidth then
						eHum:TakeDamage(enemyDmg)
						if slowFactor and slowDuration then
							HazardCore.ApplyTempSlow(eHum, slowFactor, slowDuration)
						end
					end
				end
			end
		end
	end
end

function HazardCore.EmitBurst(parent: Instance, color: Color3, sizeStart: number, count: number, speedMin: number, speedMax: number, life: number)
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, sizeStart),
		NumberSequenceKeypoint.new(1, 0),
	})
	pe.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.16),
		NumberSequenceKeypoint.new(1, 1),
	})
	pe.Lifetime = NumberRange.new(life * 0.6, life)
	pe.Speed = NumberRange.new(speedMin, speedMax)
	pe.SpreadAngle = Vector2.new(120, 120)
	pe.Rate = 0
	pe.Parent = parent
	pe:Emit(count)
end

function HazardCore.FadeAndDestroy(inst: BasePart, duration: number)
	local tw = TweenService:Create(inst, TweenInfo.new(duration, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
	})
	tw:Play()
	tw.Completed:Once(function()
		if inst.Parent then
			inst:Destroy()
		end
	end)
end

function HazardCore.RaycastSurfaceY(chamber: Instance?, worldX: number, worldZ: number, defaultY: number): number
	local structs = if chamber then chamber:FindFirstChild("Structures") else nil
	if not structs then
		return defaultY
	end
	local rp = RaycastParams.new()
	rp.FilterType = Enum.RaycastFilterType.Include
	rp.FilterDescendantsInstances = { structs }
	local hit = workspace:Raycast(Vector3.new(worldX, defaultY + 26, worldZ), Vector3.new(0, -34, 0), rp)
	if hit then
		return hit.Position.Y
	end
	return defaultY
end

function HazardCore.PickSpacedPoint(
	orig: Vector3,
	z: any,
	defaultY: number,
	minSpacing: number,
	avoidPositions: { Vector3 },
	toWorld: (Vector3, number, number, number) -> Vector3
): Vector3
	local rx = if z.Shape == "Circle" and z.Radius then z.Radius * 0.48 else (z.MaxX - z.MinX) * 0.34
	local minF = z.EntryF + 26
	local maxF = if z.Shape == "Circle" and z.Radius then z.CenterF + z.Radius * 0.40 else z.MaxF - 24
	if maxF <= minF then
		return toWorld(orig, 0, defaultY, z.CenterF)
	end

	local chosen = toWorld(orig, 0, defaultY, z.CenterF)
	for _ = 1, 14 do
		local dropX = (math.random() * 2 - 1) * rx
		local dropF = minF + math.random() * (maxF - minF)
		local candidate = toWorld(orig, dropX, defaultY, dropF)
		local tooClose = false
		for _, other in ipairs(avoidPositions) do
			local dx = candidate.X - other.X
			local dz = candidate.Z - other.Z
			if math.sqrt(dx * dx + dz * dz) < minSpacing then
				tooClose = true
				break
			end
		end
		chosen = candidate
		if not tooClose then
			break
		end
	end
	table.insert(avoidPositions, chosen)
	return chosen
end

function HazardCore.EnsureFallSafety(orig: Vector3, floorY: number, safePos: Vector3, maxRadius: number?)
	local rad = maxRadius or 280
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
		if root and root.Position.Y <= floorY - 12 and math.abs(root.Position.X - orig.X) < rad then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(safePos)
		end
	end

	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if enemiesFolder then
		for _, enemy in ipairs(enemiesFolder:GetChildren()) do
			if enemy:IsA("Model") then
				local eHum = enemy:FindFirstChildOfClass("Humanoid")
				local eRoot = (enemy:FindFirstChild("HumanoidRootPart") or enemy.PrimaryPart) :: BasePart?
				if eHum and eHum.Health > 0 and eRoot and eRoot:IsA("BasePart") then
					if eRoot.Position.Y <= floorY - 12 and math.abs(eRoot.Position.X - orig.X) < rad then
						eHum.Health = 0
					end
				end
			end
		end
	end
end

function HazardCore.CreateTelegraphDisc(
	parent: Instance,
	pos: Vector3,
	diameter: number,
	outerColor: Color3,
	fillColor: Color3,
	yOffsetOuter: number?,
	yOffsetFill: number?
): (Part, Part)
	local yo = yOffsetOuter or 0.56
	local yf = yOffsetFill or 0.72
	local outer = HazardCore.MakePart(
		Vector3.new(0.14, diameter, diameter),
		CFrame.new(pos + Vector3.new(0, yo, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		{
			Name = "HazardWarnOuter",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = outerColor,
			Transparency = 0.56,
		}
	)
	local fill = HazardCore.MakePart(
		Vector3.new(0.14, 1.8, 1.8),
		CFrame.new(pos + Vector3.new(0, yf, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		{
			Name = "HazardWarnFill",
			Shape = Enum.PartType.Cylinder,
			Material = Enum.Material.Neon,
			Color = fillColor,
			Transparency = 0.52,
		}
	)
	HazardCore.MarkDecor(outer)
	HazardCore.MarkDecor(fill)
	outer.Parent = parent
	fill.Parent = parent
	return outer, fill
end

function HazardCore.PlayOptionalSound(soundsTable: { [string]: string }, key: string, pos: Vector3, volume: number?)
	local id = soundsTable[key]
	if not id or id == "" then
		return
	end
	local anchor = HazardCore.MakePart(Vector3.new(0.2, 0.2, 0.2), CFrame.new(pos), {
		Name = "HazardSfxAnchor",
		Transparency = 1,
	})
	HazardCore.MarkDecor(anchor)
	anchor.Parent = workspace

	local sound = Instance.new("Sound")
	sound.Name = "HazardSfx_" .. key
	sound.SoundId = id
	sound.Volume = volume or 0.55
	sound.RollOffMaxDistance = 150
	sound.Parent = anchor
	sound:Play()

	task.delay(4.0, function()
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

return HazardCore
