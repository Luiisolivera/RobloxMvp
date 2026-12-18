--!strict
-- Script de arranque en servidor para Vael, el Soberano del Abismo.
-- Garantiza la creación del RemoteEvent en ReplicatedStorage y permite
-- spawnear a Vael de forma autónoma si VaelConfig.Debug.StandaloneSpawnInWorkspace es true.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VaelConfig = require(Shared:WaitForChild("Configs"):WaitForChild("VaelConfig"))
local VaelController = require(script.Parent:WaitForChild("VaelController"))

-- Inicializar RemoteEvent desde el arranque del servidor
VaelController.GetRemote()

if VaelConfig.Debug.StandaloneSpawnInWorkspace then
	local enemiesFolder = workspace:FindFirstChild("ActiveEnemies")
	if not enemiesFolder then
		local folder = Instance.new("Folder")
		folder.Name = "ActiveEnemies"
		folder.Parent = workspace
		enemiesFolder = folder
	end

	VaelController.Spawn({
		SpawnPosition = VaelConfig.Debug.StandaloneSpawnPosition,
		Parent = enemiesFolder,
	})
end
