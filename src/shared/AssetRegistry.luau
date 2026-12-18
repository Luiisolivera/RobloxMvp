--!strict
-- Registro centralizado de assets predefinidos en Roblox Studio y rutas de ReplicatedStorage.Assets.
-- Garantiza trazabilidad entre los modelos 3D alojados en el Place en la nube y el código en GitHub.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AssetRegistry = {}

-- Metadatos del Place principal colaborativo (Team Create en la nube)
AssetRegistry.StudioPlace = {
	ProjectName = "SalvandoDimensiones",
	PlaceId = 71010396569731,
	UniverseId = 10789141073,
}

-- IDs publicados en Roblox para recuperación o referencia rápida
AssetRegistry.PublishedAssets = {
	-- Malla base generada para el enemigo común tipo clon / zetsu
	CommonCloneEnemyMesh = "rbxassetid://100577561713051",
}

-- Subcarpetas estándar dentro de ReplicatedStorage.Assets (protegidas con $ignoreUnknownInstances)
AssetRegistry.Folders = {
	Root = "Assets",
	Enemies = "Enemies",
	Bosses = "Bosses",
	Characters = "Characters",
	Skins = "Skins",
	Items = "Items",
	VFX = "VFX",
	Animations = "Animations",
	Audio = "Audio",
}

-- Asegura que exista la estructura de carpetas en ReplicatedStorage.Assets sin borrar ningún modelo de Studio
function AssetRegistry.EnsureAssetFolders(): Folder
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if not root or not root:IsA("Folder") then
		local newRoot = Instance.new("Folder")
		newRoot.Name = AssetRegistry.Folders.Root
		newRoot.Parent = ReplicatedStorage
		root = newRoot
	end

	local subFolders = {
		AssetRegistry.Folders.Enemies,
		AssetRegistry.Folders.Bosses,
		AssetRegistry.Folders.Characters,
		AssetRegistry.Folders.Skins,
		AssetRegistry.Folders.Items,
		AssetRegistry.Folders.VFX,
		AssetRegistry.Folders.Animations,
		AssetRegistry.Folders.Audio,
	}

	for _, folderName in ipairs(subFolders) do
		if not root:FindFirstChild(folderName) then
			local sub = Instance.new("Folder")
			sub.Name = folderName
			sub.Parent = root
		end
	end

	return root :: Folder
end

-- Busca un modelo de personaje en ReplicatedStorage.Assets.Characters
function AssetRegistry.GetCharacterTemplate(templateName: string): Model?
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if not root then
		return nil
	end

	local charsFolder = root:FindFirstChild(AssetRegistry.Folders.Characters)
	if charsFolder then
		local found = charsFolder:FindFirstChild(templateName)
		if found and found:IsA("Model") then
			return found
		end
	end

	return nil
end

-- Busca un modelo de skin en ReplicatedStorage.Assets.Skins y si no existe cae en Assets.Characters
function AssetRegistry.GetSkinTemplate(templateName: string): Model?
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if root then
		local skinsFolder = root:FindFirstChild(AssetRegistry.Folders.Skins)
		if skinsFolder then
			local found = skinsFolder:FindFirstChild(templateName)
			if found and found:IsA("Model") then
				return found
			end
		end
	end

	return AssetRegistry.GetCharacterTemplate(templateName)
end

-- Busca un modelo de enemigo en ReplicatedStorage.Assets.Enemies, Bosses y luego en la raíz de Assets
function AssetRegistry.GetEnemyTemplate(templateName: string): Model?
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if not root then
		return nil
	end

	local enemiesFolder = root:FindFirstChild(AssetRegistry.Folders.Enemies)
	if enemiesFolder then
		local foundInEnemies = enemiesFolder:FindFirstChild(templateName)
		if foundInEnemies and foundInEnemies:IsA("Model") then
			return foundInEnemies
		end
	end

	local bossesFolder = root:FindFirstChild(AssetRegistry.Folders.Bosses)
	if bossesFolder then
		local foundInBosses = bossesFolder:FindFirstChild(templateName)
		if foundInBosses and foundInBosses:IsA("Model") then
			return foundInBosses
		end
	end

	local foundInRoot = root:FindFirstChild(templateName)
	if foundInRoot and foundInRoot:IsA("Model") then
		return foundInRoot
	end

	return nil
end

return AssetRegistry
