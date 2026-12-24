--!strict
-- Efectos visuales en cliente del Shinobi del Zorro (NAR_FoxNinja):
--   Sustitución (tronco + humo + "¡SUSTITUCIÓN!"), humo de Clones de Sombra,
--   esfera y explosión espiral del Rasengan, y manto dorado del Modo Kurama.
-- Todo ocurre en el cliente (Regla 4 de GEMINI.md).
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio) en coordinación con Rol 2.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local CameraController = require(script.Parent.Parent.Parent:WaitForChild("CameraController"))

local FoxNinjaVFX = {}

type KuramaRig = {
	Highlight: Highlight,
	Ring: BasePart,
}

local kuramaAuras: { [Model]: KuramaRig } = {}

local function getVfxFolder(): Folder
	local existing = workspace:FindFirstChild("ClientVFX")
	if existing and existing:IsA("Folder") then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "ClientVFX"
	folder.Parent = workspace
	return folder
end

local function makePart(
	name: string,
	shape: Enum.PartType,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	transparency: number
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Shape = shape
	p.Anchored = true
	p.CanCollide = false
	p.CastShadow = false
	p.Material = material
	p.Color = color
	p.Transparency = transparency
	p.Size = size
	p.Parent = getVfxFolder()
	return p
end

--------------------------------------------------------------------
-- HUMO SHINOBI (aparición / desaparición de Clones y Sustitución)
--------------------------------------------------------------------
function FoxNinjaVFX.SpawnSmokePuff(position: Vector3, accentOrange: boolean)
	local count = 4
	for i = 1, count do
		local angle = (i / count) * math.pi * 2 + math.random() * 0.6
		local offset = Vector3.new(math.cos(angle) * 1.1, (i % 2) * 0.6, math.sin(angle) * 1.1)
		local col = if accentOrange and i == 1
			then Color3.fromRGB(255, 175, 75)
			else Color3.fromRGB(235, 238, 245)
		local puff = makePart(
			"NinjaSmokePuff",
			Enum.PartType.Ball,
			Vector3.new(1.8, 1.8, 1.8),
			col,
			Enum.Material.SmoothPlastic,
			0.2
		)
		puff.Position = position + offset

		local expand = TweenService:Create(
			puff,
			TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{
				Position = puff.Position + offset * 1.2 + Vector3.new(0, 1.4, 0),
				Size = Vector3.new(4.2, 4.2, 4.2),
				Transparency = 1,
			}
		)
		expand:Play()
		expand.Completed:Connect(function()
			puff:Destroy()
		end)
	end
end

--------------------------------------------------------------------
-- PASIVA SUSTITUCIÓN: Tronco de madera + nube de humo + texto flotante
--------------------------------------------------------------------
function FoxNinjaVFX.SpawnSubstitutionDodge(position: Vector3)
	FoxNinjaVFX.SpawnSmokePuff(position, false)

	local logPart = makePart(
		"SubstitutionLog",
		Enum.PartType.Cylinder,
		Vector3.new(3.4, 1.5, 1.5),
		Color3.fromRGB(115, 72, 40),
		Enum.Material.Wood,
		0
	)
	logPart.CFrame = CFrame.new(position + Vector3.new(0, 0.5, 0))
		* CFrame.Angles(math.rad(25), math.rad(math.random(0, 360)), math.rad(65))

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.new(0, 130, 0, 34)
	gui.StudsOffset = Vector3.new(0, 2.8, 0)
	gui.AlwaysOnTop = true
	gui.Parent = logPart

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Text = "¡SUSTITUCIÓN!"
	lbl.TextColor3 = Color3.fromRGB(255, 215, 95)
	lbl.TextStrokeTransparency = 0.15
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextScaled = true
	lbl.Parent = gui

	local hop = TweenService:Create(
		logPart,
		TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ CFrame = logPart.CFrame * CFrame.new(0, 1.6, 0), Transparency = 1 }
	)
	local fadeText = TweenService:Create(
		lbl,
		TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	)
	hop:Play()
	fadeText:Play()
	hop.Completed:Connect(function()
		logPart:Destroy()
	end)
end

--------------------------------------------------------------------
-- RASENGAN: Esfera espiral en mano durante la carga + explosión de viento
--------------------------------------------------------------------
local charges: {[number]: {id: number, stop: () -> ()}} = {}

function FoxNinjaVFX.EndRasenganCharge(userId: number, castId: number)
	local charge = charges[userId]
	if charge and charge.id == castId then charge.stop() end
end

function FoxNinjaVFX.SpawnRasenganCharge(data: {[string]: any})
	local userId: number = data.CasterUserId
	local previous = charges[userId]
	if previous then previous.stop() end
	local player = Players:GetPlayerByUserId(userId)
	local char = player and player.Character
	if not player or not char then return end
	local hand = char:FindFirstChild("RightHand") or char:FindFirstChild("Right Arm")
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hand or not hand:IsA("BasePart") or not hum then return end

	local center = Instance.new("Attachment")
	center.Name = "RasenganCore"
	center.Parent = hand
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(42, 163, 255)
	light.Range = 7
	light.Brightness = 0
	light.Parent = center

	-- Capas de luz ancladas a la palma y arcos que giran en tres planos.
	local layers: {ParticleEmitter} = {}
	local function glow(color: Color3, opacity: number)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = if #layers == 1 then "rbxasset://textures/particles/forcefield_vortex_main.dds"
			else "rbxasset://textures/particles/forcefield_glow_main.dds"
		emitter.LockedToPart = true
		emitter.Speed = NumberRange.new(0)
		emitter.Lifetime = NumberRange.new(0.12)
		emitter.Rate = 32
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.RotSpeed = NumberRange.new(-200, 200)
		emitter.LightInfluence = 0
		emitter.LightEmission = 0.45
		emitter.Color = ColorSequence.new(color)
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - opacity),
			NumberSequenceKeypoint.new(0.55, 1 - opacity),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Size = NumberSequence.new(0.1)
		emitter.Parent = center
		emitter:Emit(2)
		table.insert(layers, emitter)
	end
	glow(Color3.fromRGB(0, 72, 255), 0.62)
	glow(Color3.fromRGB(0, 183, 255), 0.88)
	glow(Color3.fromRGB(195, 250, 255), 0.97)
	local arcs: {Beam} = {}
	local points: {Attachment} = {}
	for i = 1, 3 do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = hand, hand
		table.insert(points, a)
		table.insert(points, b)
		for half = 1, 2 do
			local beam = Instance.new("Beam")
			beam.Attachment0 = if half == 1 then a else b
			beam.Attachment1 = if half == 1 then b else a
			beam.FaceCamera = true
			beam.Segments = 12
			beam.LightEmission = 0.8
			beam.Color = ColorSequence.new(Color3.fromRGB(30, 119, 255), Color3.fromRGB(156, 251, 255))
			beam.Width0, beam.Width1 = 0.02, 0.09
			beam.Parent = center
			table.insert(arcs, beam)
		end
	end
	local connection: RBXScriptConnection
	local function stop()
		connection:Disconnect()
		center:Destroy()
		for _, point in points do point:Destroy() end
		charges[userId] = nil
	end
	charges[userId] = {id = data.CastId, stop = stop}
	local sizes = {4.6, 2.9, 1.5}
	connection = RunService.RenderStepped:Connect(function()
		local t = math.max(0, workspace:GetServerTimeNow() - data.StartedAt)
		if not hand.Parent or player.Character ~= char or hum.Health <= 0 or t > data.Windup + data.Duration + 0.15 then
			stop()
			return
		end
		local power = math.clamp(t / data.Windup, 0, 1)
		local radius = (if data.Odama then 1.75 else 1.08) * (0.12 + 0.88 * power) * (1 + 0.035 * math.sin(t * 45))
		center.Position = Vector3.new(0, -hand.Size.Y * 0.45 - radius * 0.65, 0)
		light.Brightness = power * 1.8
		for i, layer in layers do layer.Size = NumberSequence.new(radius * sizes[i]) end
		for i = 1, 3 do
			local cf = center.CFrame * CFrame.Angles(i * 1.07 + t * 7, t * 12, i + t * 10)
			points[2*i-1].CFrame = cf * CFrame.new(0, radius, 0)
			points[2*i].CFrame = cf * CFrame.new(0, -radius, 0) * CFrame.Angles(0, 0, math.pi)
		end
		for _, beam in arcs do
			beam.CurveSize0, beam.CurveSize1 = radius * 4/3, radius * 4/3
		end
	end)
end

function FoxNinjaVFX.SpawnRasenganImpact(position: Vector3, radius: number, odama: boolean)
	-- Soporte invisible de las partículas. El efecto se dibuja por capas.
	local host = makePart("RasenganShockwave", Enum.PartType.Block, Vector3.one,
		Color3.new(1, 1, 1), Enum.Material.SmoothPlastic, 1)
	host.Position = position
	host.CanQuery = false
	host.CanTouch = false

	local ground = Instance.new("Attachment")
	ground.Position = Vector3.new(0, -2.3, 0)
	ground.Parent = host

	local diameter = radius * 2
	local function emitRing(texture: string, tint: Color3, duration: number, sizeScale: number)
		local ring = Instance.new("ParticleEmitter")
		ring.Texture = texture
		ring.Enabled = false
		ring.Rate = 0
		ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		ring.EmissionDirection = Enum.NormalId.Top
		ring.Speed = NumberRange.new(0.001)
		ring.Lifetime = NumberRange.new(duration)
		ring.LightInfluence = 0
		ring.LightEmission = 0.65
		ring.Color = ColorSequence.new(tint)
		ring.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2),
			NumberSequenceKeypoint.new(0.45, diameter * sizeScale * 0.78),
			NumberSequenceKeypoint.new(1, diameter * sizeScale),
		})
		ring.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.7, 0.22),
			NumberSequenceKeypoint.new(1, 1),
		})
		ring.Parent = ground
		ring:Emit(1)
	end

	emitRing("rbxasset://textures/particles/explosion01_shockwave_main.dds",
		Color3.fromRGB(33, 143, 255), 0.42, 1)
	emitRing("rbxasset://textures/particles/forcefield_vortex_main.dds",
		Color3.fromRGB(183, 246, 255), 0.34, 0.98)

	-- Destello breve en el punto de contacto y chispas que salen en todas direcciones.
	local flash = Instance.new("ParticleEmitter")
	flash.Texture = "rbxasset://textures/particles/forcefield_glow_main.dds"
	flash.Enabled = false
	flash.Rate = 0
	flash.Lifetime = NumberRange.new(0.18)
	flash.Speed = NumberRange.new(0)
	flash.LightEmission = 0.85
	flash.LightInfluence = 0
	flash.Color = ColorSequence.new(Color3.fromRGB(188, 247, 255), Color3.fromRGB(35, 135, 255))
	flash.Size = NumberSequence.new(diameter * 0.2, diameter * 0.58)
	flash.Transparency = NumberSequence.new(0.05, 1)
	flash.Parent = host
	flash:Emit(1)

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Enabled = false
	sparks.Rate = 0
	sparks.Speed = NumberRange.new(radius * 1.2, radius * 2.9)
	sparks.Lifetime = NumberRange.new(0.2, 0.42)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.Drag = 4
	sparks.LightInfluence = 0
	sparks.LightEmission = 0.8
	sparks.Color = ColorSequence.new(Color3.fromRGB(151, 242, 255), Color3.fromRGB(38, 135, 255))
	sparks.Size = NumberSequence.new(0.55, 0)
	sparks.Transparency = NumberSequence.new(0, 1)
	sparks.Parent = host
	sparks:Emit(if odama then 28 else 18)

	CameraController.ShakeOnce(if odama then 1.25 else 0.75, 12, 0.02, 0.24, position)
	Debris:AddItem(host, 0.65)
end

--------------------------------------------------------------------
-- MODO KURAMA: Estallido de activación + manto continuo dorado
--------------------------------------------------------------------
function FoxNinjaVFX.SpawnKuramaActivation(position: Vector3)
	local pillar = makePart(
		"KuramaChakraPillar",
		Enum.PartType.Cylinder,
		Vector3.new(26, 4, 4),
		Color3.fromRGB(255, 165, 35),
		Enum.Material.Neon,
		0.18
	)
	pillar.CFrame = CFrame.new(position + Vector3.new(0, 8, 0)) * CFrame.Angles(0, 0, math.rad(90))

	local wave = makePart(
		"KuramaShockwave",
		Enum.PartType.Cylinder,
		Vector3.new(0.35, 3, 3),
		Color3.fromRGB(255, 215, 75),
		Enum.Material.Neon,
		0.15
	)
	wave.CFrame = CFrame.new(position.X, position.Y - 2.4, position.Z) * CFrame.Angles(0, 0, math.rad(90))

	CameraController.TriggerScreenShake(1.35, 0.35)

	local pOut = TweenService:Create(
		pillar,
		TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(30, 16, 16), Transparency = 1 }
	)
	local wOut = TweenService:Create(
		wave,
		TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.35, 26, 26), Transparency = 1 }
	)
	pOut:Play()
	wOut:Play()
	pOut.Completed:Connect(function()
		pillar:Destroy()
	end)
	wOut.Completed:Connect(function()
		wave:Destroy()
	end)
end

RunService.RenderStepped:Connect(function()
	local activeChars: { [Model]: boolean } = {}
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		if char and char:GetAttribute("ActiveBuffId") == "KuramaMode" then
			local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
			local hum = char:FindFirstChildOfClass("Humanoid")
			if root and hum and hum.Health > 0 then
				activeChars[char] = true
				local rig = kuramaAuras[char]
				if not rig or not rig.Ring.Parent then
					local hl = Instance.new("Highlight")
					hl.Name = "KuramaCloakHighlight"
					hl.FillColor = Color3.fromRGB(255, 165, 30)
					hl.FillTransparency = 0.38
					hl.OutlineColor = Color3.fromRGB(255, 225, 95)
					hl.OutlineTransparency = 0
					hl.Parent = char

					local ring = makePart(
						"KuramaChakraRing",
						Enum.PartType.Cylinder,
						Vector3.new(0.18, 9, 9),
						Color3.fromRGB(255, 180, 45),
						Enum.Material.Neon,
						0.45
					)
					rig = { Highlight = hl, Ring = ring }
					kuramaAuras[char] = rig
				end
				local pulse = 8.5 + math.sin(os.clock() * 9) * 0.8
				rig.Ring.Size = Vector3.new(0.18, pulse, pulse)
				rig.Ring.CFrame = CFrame.new(root.Position.X, root.Position.Y - 2.7, root.Position.Z)
					* CFrame.Angles(0, 0, math.rad(90))
			end
		end
	end

	for char, rig in pairs(kuramaAuras) do
		if not activeChars[char] then
			if rig.Highlight.Parent then
				rig.Highlight:Destroy()
			end
			if rig.Ring.Parent then
				rig.Ring:Destroy()
			end
			kuramaAuras[char] = nil
		end
	end
end)

return FoxNinjaVFX
