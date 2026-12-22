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

-- Nombre del contenedor de mallas comprimidas de la galería en ReplicatedStorage
AssetRegistry.GalleryModelsName = "GalleryModels"

-- Modelos de jefes montados explícitamente en ServerStorage (excluidos de ReplicatedStorage.Assets.Bosses para evitar duplicados)
AssetRegistry.ServerBossAssets = {
	BossReloj = "BossRelojAsset",
	Vetto = "VettoRig",
	Pain = "PainAsset",
	Jogo = "JogoAsset",
}

-- Jefes guardados aún como *MeshData.rbxmx en ReplicatedStorage.GalleryModels (requieren Allow Mesh / Image APIs).
-- Al importarlos desde sus .glb locales como <Nombre>Asset.rbxmx en ServerStorage, mover su entrada a ServerBossAssets.
AssetRegistry.GalleryMeshDataBosses = {
	"DemonioBlanco",
	"Sukuna",
	"Madara",
	"Fana",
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

-- Busca un Model por nombre dentro de una carpeta, soportando subcarpetas por personaje o enemigo.
-- Primero comprueba coincidencia directa y luego busca en descendientes, ignorando Folders homónimos.
local function findModelRecursive(container: Instance, templateName: string): Model?
	local direct = container:FindFirstChild(templateName)
	if direct and direct:IsA("Model") then
		return direct
	end

	for _, descendant in ipairs(container:GetDescendants()) do
		if descendant.Name == templateName and descendant:IsA("Model") then
			return descendant
		end
	end

	return nil
end

-- Busca un modelo de personaje en ReplicatedStorage.Assets.Characters (soporta subcarpetas por personaje)
function AssetRegistry.GetCharacterTemplate(templateName: string): Model?
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if not root then
		return nil
	end

	local charsFolder = root:FindFirstChild(AssetRegistry.Folders.Characters)
	if charsFolder then
		return findModelRecursive(charsFolder, templateName)
	end

	return nil
end

-- Busca una carpeta <templateName>MeshData en ReplicatedStorage.Assets.Characters para reconstruir el rig en runtime
function AssetRegistry.GetCharacterMeshData(templateName: string): Folder?
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if not root then
		return nil
	end

	local charsFolder = root:FindFirstChild(AssetRegistry.Folders.Characters)
	if not charsFolder then
		return nil
	end

	local meshDataName = templateName .. "MeshData"

	-- Prioridad 1: subcarpeta <templateName>/<templateName>MeshData
	local subFolder = charsFolder:FindFirstChild(templateName)
	if subFolder and subFolder:IsA("Folder") then
		local nested = subFolder:FindFirstChild(meshDataName)
		if nested and nested:IsA("Folder") then
			return nested
		end
	end

	-- Prioridad 2: hijo directo <templateName>MeshData
	local direct = charsFolder:FindFirstChild(meshDataName)
	if direct and direct:IsA("Folder") then
		return direct
	end

	-- Prioridad 3: búsqueda recursiva en descendientes
	for _, descendant in ipairs(charsFolder:GetDescendants()) do
		if descendant.Name == meshDataName and descendant:IsA("Folder") then
			return descendant
		end
	end

	return nil
end

-- Busca un modelo de skin en ReplicatedStorage.Assets.Skins, luego en subcarpetas de Assets.Characters
function AssetRegistry.GetSkinTemplate(templateName: string): Model?
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if root then
		local skinsFolder = root:FindFirstChild(AssetRegistry.Folders.Skins)
		if skinsFolder then
			local found = findModelRecursive(skinsFolder, templateName)
			if found then
				return found
			end
		end
	end

	return AssetRegistry.GetCharacterTemplate(templateName)
end

-- Busca un modelo de enemigo en ReplicatedStorage.Assets.Enemies, Bosses (recursivo) y raíz de Assets
function AssetRegistry.GetEnemyTemplate(templateName: string): Model?
	local root = ReplicatedStorage:FindFirstChild(AssetRegistry.Folders.Root)
	if not root then
		return nil
	end

	local enemiesFolder = root:FindFirstChild(AssetRegistry.Folders.Enemies)
	if enemiesFolder then
		local foundInEnemies = findModelRecursive(enemiesFolder, templateName)
		if foundInEnemies then
			return foundInEnemies
		end
	end

	local bossesFolder = root:FindFirstChild(AssetRegistry.Folders.Bosses)
	if bossesFolder then
		local foundInBosses = findModelRecursive(bossesFolder, templateName)
		if foundInBosses then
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
