--!strict
-- Constructor de apariencia cosmética para personajes con Humanoid (HumanoidDescription + partes CustomLook).
-- Todas las piezas creadas tienen CanCollide/CanQuery/CanTouch = false, Massless = true y atributo CosmeticOnly = true
-- para no alterar hitboxes, raycasts ni físicas de combate.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Types = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Types"))

local AppearanceBuilder = {}

local FOLDER_NAME = "CustomLook"

-- Crea una parte estrictamente cosmética sin colisión, sin raycast ni peso físico
local function makePart(name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part:SetAttribute("CosmeticOnly", true)
	return part
end

-- Posiciona y suelda la parte cosmética respecto a una pieza base del rig
local function attach(part: Part, base: BasePart, offset: CFrame, parent: Instance)
	part.CFrame = base.CFrame * offset
	part.Parent = parent

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = base
	weld.Part1 = part
	weld.Parent = part
end

-- Construye venda/visor sobre los ojos (opt-in: requiere Blindfold.Enabled == true)
local function buildBlindfold(folder: Folder, head: BasePart, appearance: Types.AppearanceDef)
	local cfg = appearance.Blindfold
	if not cfg or cfg.Enabled ~= true then
		return
	end

	local color = cfg.Color or Color3.fromRGB(15, 15, 15)
	local heightScale = cfg.HeightScale or 0.34

	local band = makePart(
		"Blindfold",
		Vector3.new(head.Size.X + 0.12, head.Size.Y * heightScale, head.Size.Z + 0.12),
		color,
		Enum.Material.Fabric
	)
	attach(band, head, CFrame.new(0, head.Size.Y * 0.08, 0), folder)

	local front = makePart(
		"BlindfoldFront",
		Vector3.new(head.Size.X * 0.92, head.Size.Y * (heightScale * 0.76), 0.12),
		color,
		Enum.Material.Fabric
	)
	attach(front, head, CFrame.new(0, head.Size.Y * 0.08, -(head.Size.Z / 2 + 0.08)), folder)
end

-- Construye cuello alto del uniforme (opt-in: requiere Collar.Enabled == true)
local function buildCollar(folder: Folder, torso: BasePart, appearance: Types.AppearanceDef)
	local cfg = appearance.Collar
	if not cfg or cfg.Enabled ~= true then
		return
	end

	local color = cfg.Color or appearance.TorsoColor or Color3.fromRGB(22, 18, 30)
	local trimColor = cfg.TrimColor or Color3.fromRGB(110, 60, 170)
	local height = cfg.Height or 0.55
	local widthScale = cfg.WidthScale or 0.62

	local collar = makePart(
		"HighCollar",
		Vector3.new(torso.Size.X * widthScale, height, torso.Size.Z + 0.12),
		color,
		Enum.Material.Fabric
	)
	attach(collar, torso, CFrame.new(0, torso.Size.Y / 2 + 0.12, 0), folder)

	local trim = makePart(
		"CollarTrim",
		Vector3.new(torso.Size.X * widthScale + 0.04, 0.08, torso.Size.Z + 0.16),
		trimColor,
		Enum.Material.Fabric
	)
	attach(trim, torso, CFrame.new(0, torso.Size.Y / 2 + 0.12 + height / 2, 0), folder)
end

-- Construye pelo puntiagudo con partes (opt-in: requiere Hair.Enabled == true y sin HairAccessory)
local function buildSpikyHair(folder: Folder, head: BasePart, appearance: Types.AppearanceDef)
	local cfg = appearance.Hair
	if not cfg or cfg.Enabled ~= true then
		return
	end

	local catalogHair = appearance.HairAccessory
	if catalogHair ~= nil and catalogHair ~= "" then
		return
	end

	local baseColor = cfg.BaseColor or Color3.fromRGB(245, 245, 255)
	local tipColor = cfg.TipColor or Color3.fromRGB(205, 195, 235)
	local spikeCount = cfg.SpikeCount or 14
	local sideBaseLength = cfg.SideSpikeBaseLength or 0.8
	local sideLengthStep = cfg.SideSpikeLengthStep or 0.25
	local sideLift = cfg.SideSpikeLift or 1.1
	local topCount = cfg.TopSpikeCount or 5
	local topBaseLength = cfg.TopSpikeBaseLength or 1.0
	local thickness = cfg.SpikeThickness or 0.22

	local topY = head.Size.Y / 2

	local cap = makePart("HairCap", Vector3.new(head.Size.X + 0.16, 0.45, head.Size.Z + 0.16), baseColor)
	attach(cap, head, CFrame.new(0, topY - 0.05, 0), folder)

	local bangs = makePart("HairBangs", Vector3.new(head.Size.X * 0.9, 0.3, 0.2), baseColor)
	attach(bangs, head, CFrame.new(0, topY - 0.2, -(head.Size.Z / 2 + 0.05)), folder)

	local radius = head.Size.X * 0.42
	for i = 1, spikeCount do
		local angle = (i / spikeCount) * math.pi * 2
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local length = sideBaseLength + (i % 3) * sideLengthStep
		local color = if i % 2 == 0 then tipColor else baseColor

		local spike = makePart("HairSpike" .. i, Vector3.new(thickness, thickness, length), color)
		local basePos = Vector3.new(0, topY, 0) + dir * radius
		local pointTo = basePos + dir * 0.7 + Vector3.new(0, sideLift, 0)
		local offset = CFrame.lookAt(basePos, pointTo) * CFrame.new(0, 0, -length / 2)
		attach(spike, head, offset, folder)
	end

	for i = 1, topCount do
		local angle = (i / topCount) * math.pi * 2
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local length = topBaseLength + (i % 2) * 0.3

		local spike = makePart(
			"HairTopSpike" .. i,
			Vector3.new(thickness + 0.02, thickness + 0.02, length),
			baseColor
		)
		local basePos = Vector3.new(0, topY, 0) + dir * (radius * 0.4)
		local pointTo = basePos + dir * 0.3 + Vector3.new(0, 1.2, 0)
		local offset = CFrame.lookAt(basePos, pointTo) * CFrame.new(0, 0, -length / 2)
		attach(spike, head, offset, folder)
	end
end

-- Aplica ropa, colores de cuerpo, accesorios y escalas mediante HumanoidDescription
local function applyBodyAndClothes(humanoid: Humanoid, appearance: Types.AppearanceDef): boolean
	local okGet, currentDesc = pcall(function()
		return humanoid:GetAppliedDescription()
	end)

	local desc: HumanoidDescription = if okGet and currentDesc and currentDesc:IsA("HumanoidDescription")
		then currentDesc
		else Instance.new("HumanoidDescription")

	local hasShirt = (appearance.Shirt or 0) ~= 0
	local skinColor = appearance.SkinColor or appearance.HeadColor

	if skinColor ~= nil then
		desc.HeadColor = skinColor
	end
	if appearance.HeadColor ~= nil then
		desc.HeadColor = appearance.HeadColor
	end
	if appearance.LeftLegColor ~= nil then
		desc.LeftLegColor = appearance.LeftLegColor
	end
	if appearance.RightLegColor ~= nil then
		desc.RightLegColor = appearance.RightLegColor
	end

	if hasShirt then
		-- Con camisa con textura: dejar torso y brazos en color piel para respetar mangas cortas
		if skinColor ~= nil then
			desc.TorsoColor = skinColor
			desc.LeftArmColor = skinColor
			desc.RightArmColor = skinColor
		end
	else
		if appearance.TorsoColor ~= nil then
			desc.TorsoColor = appearance.TorsoColor
		end
		if appearance.LeftArmColor ~= nil then
			desc.LeftArmColor = appearance.LeftArmColor
		end
		if appearance.RightArmColor ~= nil then
			desc.RightArmColor = appearance.RightArmColor
		end
	end

	desc.Shirt = appearance.Shirt or 0
	desc.Pants = appearance.Pants or 0
	if appearance.GraphicTShirt ~= nil then
		desc.GraphicTShirt = appearance.GraphicTShirt
	end
	if appearance.Face ~= nil then
		desc.Face = appearance.Face
	end

	-- Limpiar accesorios base del avatar para evitar mezclas no deseadas con el héroe
	desc.HairAccessory = appearance.HairAccessory or ""
	desc.FaceAccessory = appearance.FaceAccessory or ""
	desc.HatAccessory = appearance.HatAccessory or ""
	desc.NeckAccessory = appearance.NeckAccessory or ""
	if appearance.ShouldersAccessory ~= nil then
		desc.ShouldersAccessory = appearance.ShouldersAccessory
	end
	if appearance.FrontAccessory ~= nil then
		desc.FrontAccessory = appearance.FrontAccessory
	end
	if appearance.BackAccessory ~= nil then
		desc.BackAccessory = appearance.BackAccessory
	end
	if appearance.WaistAccessory ~= nil then
		desc.WaistAccessory = appearance.WaistAccessory
	end

	if appearance.HeightScale ~= nil then
		desc.HeightScale = appearance.HeightScale
	end
	if appearance.WidthScale ~= nil then
		desc.WidthScale = appearance.WidthScale
	end
	if appearance.DepthScale ~= nil then
		desc.DepthScale = appearance.DepthScale
	end
	if appearance.HeadScale ~= nil then
		desc.HeadScale = appearance.HeadScale
	end

	local okApply, err = pcall(function()
		humanoid:ApplyDescription(desc)
	end)
	if not okApply then
		warn("[AppearanceBuilder] Error al aplicar HumanoidDescription: " .. tostring(err))
		return false
	end

	return true
end

-- Elimina cualquier carpeta CustomLook previa del modelo
function AppearanceBuilder.Clear(character: Model)
	local existing = character:FindFirstChild(FOLDER_NAME)
	if existing then
		existing:Destroy()
	end
end

-- Aplica apariencia completa (HumanoidDescription + partes CustomLook habilitadas)
function AppearanceBuilder.Apply(character: Model, appearance: Types.AppearanceDef): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		warn("[AppearanceBuilder] El personaje no tiene Humanoid")
		return false
	end

	local applied = applyBodyAndClothes(humanoid, appearance)
	AppearanceBuilder.Clear(character)

	local needsHair = appearance.Hair ~= nil
		and appearance.Hair.Enabled == true
		and (appearance.HairAccessory == nil or appearance.HairAccessory == "")
	local needsBlindfold = appearance.Blindfold ~= nil and appearance.Blindfold.Enabled == true
	local needsCollar = appearance.Collar ~= nil and appearance.Collar.Enabled == true

	if needsHair or needsBlindfold or needsCollar then
		local head = character:FindFirstChild("Head")
		local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
		if head and head:IsA("BasePart") and torso and torso:IsA("BasePart") then
			local folder = Instance.new("Folder")
			folder.Name = FOLDER_NAME
			folder.Parent = character

			buildBlindfold(folder, head, appearance)
			buildCollar(folder, torso, appearance)
			buildSpikyHair(folder, head, appearance)
		else
			warn("[AppearanceBuilder] Faltan Head/Torso para construir CustomLook")
		end
	end

	return applied
end

return AppearanceBuilder
