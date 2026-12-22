--!strict
-- Servicio híbrido de apariencia y skins para personajes jugables y NPCs/enemigos.
-- Prioridad 1: Modelo 3D riggeado en ReplicatedStorage.Assets.Characters (ModelTemplateName).
-- Prioridad 2: Apariencia por IDs de ropa/accesorios/colores mediante HumanoidDescription (Appearance).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared:WaitForChild("Types"))
local AssetRegistry = require(Shared:WaitForChild("AssetRegistry"))
local Skins = require(Shared:WaitForChild("Definitions"):WaitForChild("Skins"))
local AppearanceBuilder = require(script.Parent:WaitForChild("AppearanceBuilder"))
local CharacterModelBuilder = require(script.Parent:WaitForChild("CharacterModelBuilder"))

local AppearanceService = {}

-- Aplica una definición AppearanceDef a cualquier Humanoid usando HumanoidDescription
function AppearanceService.ApplyToHumanoid(humanoid: Humanoid, appearance: Types.AppearanceDef): boolean
	local okGet, currentDesc = pcall(function()
		return humanoid:GetAppliedDescription()
	end)

	local desc: HumanoidDescription = if okGet and currentDesc and currentDesc:IsA("HumanoidDescription")
		then currentDesc
		else Instance.new("HumanoidDescription")

	if appearance.Shirt ~= nil then
		desc.Shirt = appearance.Shirt
	end
	if appearance.Pants ~= nil then
		desc.Pants = appearance.Pants
	end
	if appearance.GraphicTShirt ~= nil then
		desc.GraphicTShirt = appearance.GraphicTShirt
	end
	if appearance.Face ~= nil then
		desc.Face = appearance.Face
	end

	if appearance.HeadColor ~= nil then
		desc.HeadColor = appearance.HeadColor
	end
	if appearance.TorsoColor ~= nil then
		desc.TorsoColor = appearance.TorsoColor
	end
	if appearance.LeftArmColor ~= nil then
		desc.LeftArmColor = appearance.LeftArmColor
	end
	if appearance.RightArmColor ~= nil then
		desc.RightArmColor = appearance.RightArmColor
	end
	if appearance.LeftLegColor ~= nil then
		desc.LeftLegColor = appearance.LeftLegColor
	end
	if appearance.RightLegColor ~= nil then
		desc.RightLegColor = appearance.RightLegColor
	end

	if appearance.HairAccessory ~= nil then
		desc.HairAccessory = appearance.HairAccessory
	end
	if appearance.HatAccessory ~= nil then
		desc.HatAccessory = appearance.HatAccessory
	end
	if appearance.FaceAccessory ~= nil then
		desc.FaceAccessory = appearance.FaceAccessory
	end
	if appearance.NeckAccessory ~= nil then
		desc.NeckAccessory = appearance.NeckAccessory
	end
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
		warn("[AppearanceService] Error al aplicar HumanoidDescription: " .. tostring(err))
		return false
	end

	return true
end

-- Mezcla dos tablas de apariencia con copia profunda de 1 nivel para sub-tablas (Hair, Blindfold, Collar)
local function mergeAppearance(base: Types.AppearanceDef?, override: Types.AppearanceDef?): Types.AppearanceDef?
	if not base and not override then
		return nil
	end
	local merged: { [string]: any } = {}
	if base then
		for k, v in pairs(base :: { [string]: any }) do
			if typeof(v) == "table" then
				local copy: { [string]: any } = {}
				for sk, sv in pairs(v) do
					copy[sk] = sv
				end
				merged[k] = copy
			else
				merged[k] = v
			end
		end
	end
	if override then
		for k, v in pairs(override :: { [string]: any }) do
			if typeof(v) == "table" and typeof(merged[k]) == "table" then
				local sub = merged[k] :: { [string]: any }
				for sk, sv in pairs(v) do
					sub[sk] = sv
				end
			elseif typeof(v) == "table" then
				local copy: { [string]: any } = {}
				for sk, sv in pairs(v) do
					copy[sk] = sv
				end
				merged[k] = copy
			else
				merged[k] = v
			end
		end
	end
	return merged :: Types.AppearanceDef
end

-- Precarga en caché una plantilla 3D (por ejemplo *MeshData) antes de que los jugadores la seleccionen
function AppearanceService.PrewarmCharacterTemplate(templateName: string)
	if templateName ~= "" then
		CharacterModelBuilder.EnsureCharacterTemplate(templateName)
	end
end

-- Aplica la skin del personaje seleccionado al jugador (Modelo 3D en Assets o AppearanceBuilder)
function AppearanceService.ApplyCharacterSkin(
	player: Player,
	charDef: Types.CharacterDef,
	skinDef: Types.SkinDef?
): boolean
	local oldCharacter = player.Character
	local defaultSkin = Skins.GetDefaultForCharacter(charDef.Id)
	local activeKey = if skinDef then (charDef.Id .. ":" .. skinDef.Id) else charDef.Id

	-- Prioridad 1: Modelo 3D de la skin en ReplicatedStorage.Assets.Skins
	-- Prioridad 2: Modelo 3D predeterminado en Default.luau o CharacterDef.ModelTemplateName
	local template: Model? = nil
	local resolvedTemplateName: string? = nil
	if skinDef and skinDef.ModelTemplateName and skinDef.ModelTemplateName ~= "" then
		template = AssetRegistry.GetSkinTemplate(skinDef.ModelTemplateName)
		resolvedTemplateName = skinDef.ModelTemplateName
	end
	if not template and defaultSkin and defaultSkin.ModelTemplateName and defaultSkin.ModelTemplateName ~= "" then
		template = AssetRegistry.GetCharacterTemplate(defaultSkin.ModelTemplateName)
		resolvedTemplateName = defaultSkin.ModelTemplateName
	end
	if not template and charDef.ModelTemplateName and charDef.ModelTemplateName ~= "" then
		template = AssetRegistry.GetCharacterTemplate(charDef.ModelTemplateName)
		resolvedTemplateName = charDef.ModelTemplateName
	end
	if not template and resolvedTemplateName and resolvedTemplateName ~= "" then
		template = CharacterModelBuilder.EnsureCharacterTemplate(resolvedTemplateName)
		-- EnsureCharacterTemplate puede ceder el hilo al hornear mallas MeshData
		if not player.Parent then
			return false
		end
		oldCharacter = player.Character
	end

	if template then
		local templateHum = template:FindFirstChildOfClass("Humanoid")
		local templateRoot = template:FindFirstChild("HumanoidRootPart") or template.PrimaryPart
		if templateHum and templateRoot and templateRoot:IsA("BasePart") then
			local savedCFrame: CFrame? = nil
			if oldCharacter then
				local oldRoot = oldCharacter:FindFirstChild("HumanoidRootPart") or oldCharacter.PrimaryPart
				if oldRoot and oldRoot:IsA("BasePart") then
					savedCFrame = oldRoot.CFrame
				end
			end

			local clone = template:Clone()
			clone.Name = player.Name
			clone:SetAttribute("CustomCharacterId", activeKey)
			clone:SetAttribute("HeroId", charDef.Id)

			for _, desc in ipairs(clone:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.Anchored = false
				end
			end

			local cloneHum = clone:FindFirstChildOfClass("Humanoid")
			if cloneHum and not cloneHum:FindFirstChildOfClass("Animator") then
				local animator = Instance.new("Animator")
				animator.Parent = cloneHum
			end

			local cloneRoot = clone:FindFirstChild("HumanoidRootPart") or clone.PrimaryPart
			if cloneRoot and cloneRoot:IsA("BasePart") then
				clone.PrimaryPart = cloneRoot
			end

			-- Conservar el script Animate del avatar si el modelo 3D no incluye animaciones propias
			if not clone:FindFirstChild("Animate") and oldCharacter then
				local oldAnimate = oldCharacter:FindFirstChild("Animate")
				if oldAnimate then
					oldAnimate:Clone().Parent = clone
				end
			end

			if savedCFrame then
				clone:PivotTo(savedCFrame)
			end

			player.Character = clone
			clone.Parent = workspace

			if oldCharacter and oldCharacter ~= clone then
				oldCharacter:Destroy()
			end

			return true
		else
			warn("[AppearanceService] El modelo 3D '" .. tostring(resolvedTemplateName) .. "' no tiene Humanoid o HumanoidRootPart.")
		end
	end

	-- Prioridad 3: Mezcla de Appearance (Character -> Default.luau -> Skin) aplicada con AppearanceBuilder
	local mergedAppearance = mergeAppearance(charDef.Appearance, if defaultSkin then defaultSkin.Appearance else nil)
	mergedAppearance = mergeAppearance(mergedAppearance, if skinDef then skinDef.Appearance else nil)
	if oldCharacter then
		if mergedAppearance then
			local applied = AppearanceBuilder.Apply(oldCharacter, mergedAppearance)
			if applied then
				oldCharacter:SetAttribute("AppliedAppearanceId", activeKey)
				oldCharacter:SetAttribute("HeroId", charDef.Id)
				return true
			end
		else
			AppearanceBuilder.Clear(oldCharacter)
			oldCharacter:SetAttribute("HeroId", charDef.Id)
		end
	end

	return false
end

return AppearanceService
