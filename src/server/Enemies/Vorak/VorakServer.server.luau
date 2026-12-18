--!strict
-- Script de arranque en servidor para Vorak, el Soberano de Ceniza.
-- Garantiza la creación inmediata del RemoteEvent en ReplicatedStorage y permite
-- spawnear a Vorak de forma autónoma si VorakConfig.Debug.StandaloneSpawnInWorkspace es true.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VorakConfig = require(Shared:WaitForChild("Configs"):WaitForChild("VorakConfig"))
local VorakController = require(script.Parent:WaitForChild("VorakController"))

-- Inicializar el RemoteEvent de Vorak desde el inicio del servidor
VorakController.GetRemote()

-- Modo autónomo opcional para probar a Vorak en un mapa libre sin entrar a la Grieta
if VorakConfig.Debug.StandaloneSpawnInWorkspace then
	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if not enemiesFolder then
		local folder = Instance.new("Folder")
		folder.Name = "ActiveEnemies"
		folder.Parent = workspace
		enemiesFolder = folder
	end

	VorakController.Spawn({
		SpawnPosition = VorakConfig.Debug.StandaloneSpawnPosition,
		Parent = enemiesFolder,
	})
end
