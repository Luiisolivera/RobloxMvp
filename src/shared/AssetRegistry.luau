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

-- Busca un modelo de enemigo primero en ReplicatedStorage.Assets.Enemies y luego en la raíz de Assets (compatibilidad con CommonEnemy)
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

	local foundInRoot = root:FindFirstChild(templateName)
	if foundInRoot and foundInRoot:IsA("Model") then
		return foundInRoot
	end

	return nil
end

return AssetRegistry
