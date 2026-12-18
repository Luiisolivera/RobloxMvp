--!strict
-- Efectos visuales en cliente del Shinobi del Zorro (NAR_FoxNinja):
--   Sustitución (tronco + humo + "¡SUSTITUCIÓN!"), humo de Clones de Sombra,
--   esfera y explosión espiral del Rasengan, y manto dorado del Modo Kurama.
-- Todo ocurre en el cliente (Regla 4 de GEMINI.md).
-- Propietario: Rol 4 (UI, Cámara, VFX, Animación y Audio) en coordinación con Rol 2.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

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
function FoxNinjaVFX.SpawnRasenganCharge(
	casterUserId: number,
	origin: Vector3,
	direction: Vector3,
	duration: number,
	odama: boolean
)
	local size = if odama then 4.2 else 2.8
	local orb = makePart(
		"RasenganHandOrb",
		Enum.PartType.Ball,
		Vector3.new(size, size, size),
		Color3.fromRGB(75, 205, 255),
		Enum.Material.Neon,
		0.08
	)
	orb.Position = origin + direction * 2.5

	local inner = makePart(
		"RasenganCore",
		Enum.PartType.Ball,
		Vector3.new(size * 0.55, size * 0.55, size * 0.55),
		Color3.fromRGB(235, 250, 255),
		Enum.Material.Neon,
		0.05
	)
	inner.Position = orb.Position

	local caster = Players:GetPlayerByUserId(casterUserId)
	local endsAt = os.clock() + duration
	task.spawn(function()
		while os.clock() < endsAt and orb.Parent do
			local char = caster and caster.Character
			local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
			if root then
				local handPos = root.Position + root.CFrame.LookVector * 2.6 + root.CFrame.RightVector * 1.1
				orb.Position = handPos
				inner.Position = handPos
			end
			RunService.RenderStepped:Wait()
		end
		if orb.Parent then
			orb:Destroy()
		end
		if inner.Parent then
			inner:Destroy()
		end
	end)
end

function FoxNinjaVFX.SpawnRasenganImpact(position: Vector3, radius: number, odama: boolean)
	local sphere = makePart(
		"RasenganExplosion",
		Enum.PartType.Ball,
		Vector3.new(2.2, 2.2, 2.2),
		Color3.fromRGB(65, 195, 255),
		Enum.Material.Neon,
		0.12
	)
	sphere.Position = position

	local spiralRing = makePart(
		"RasenganSpiralRing",
		Enum.PartType.Cylinder,
		Vector3.new(0.28, 2.5, 2.5),
		Color3.fromRGB(205, 245, 255),
		Enum.Material.Neon,
		0.2
	)
	spiralRing.CFrame = CFrame.new(position.X, position.Y - 2.3, position.Z) * CFrame.Angles(0, 0, math.rad(90))

	CameraController.TriggerScreenShake(if odama then 1.25 else 0.75, 0.24)

	local d = radius * 2
	local expand = TweenService:Create(
		sphere,
		TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = Vector3.new(d, d, d), Transparency = 1 }
	)
	local ringOut = TweenService:Create(
		spiralRing,
		TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(0.28, d * 1.2, d * 1.2), Transparency = 1 }
	)
	expand:Play()
	ringOut:Play()
	expand.Completed:Connect(function()
		sphere:Destroy()
	end)
	ringOut.Completed:Connect(function()
		spiralRing:Destroy()
	end)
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
