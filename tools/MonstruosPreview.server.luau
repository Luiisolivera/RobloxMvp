--!strict
-- La escena de prueba usa exactamente la IA y los modelos de la partida.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local server = script.Parent:WaitForChild("Server")
local DemonService = require(server.Enemies.MidRankDemon.MidRankDemonService)
local CombatUtil = require(server.Services.Combat.CombatUtil)
local buildBase = require(server.Enemies.MidRankDemon.Models.CrearBase)

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local effect = Instance.new("RemoteEvent")
effect.Name = "AbilityEffect"
effect.Parent = remotes
remotes.Parent = ReplicatedStorage

CombatUtil.SetArenaBounds({ Shape = "Rect", Center = Vector3.new(-4, 0, 0), HalfSizeX = 35, HalfSizeZ = 27 })
local reference = buildBase(CFrame.new(5, 3.05, 2)) :: Model
reference.Parent = workspace

local enemies = Instance.new("Folder")
enemies.Name = "ActiveEnemies"
enemies.Parent = workspace
DemonService.Spawn({
	Variant = "Archer",
	Phase = 1,
	SpawnPosition = Vector3.new(-8, 0, 7),
	Parent = enemies,
	OnDied = function() end,
})

local function trackCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid
	local initial = humanoid.Health
	humanoid.HealthChanged:Connect(function(health)
		if health < initial then
			print(string.format("Prueba de arquero: %s recibió %.0f de daño confirmado en servidor.", character.Name, initial - health))
		end
		initial = health
	end)
end
local function trackPlayer(player: Player)
	player.CharacterAdded:Connect(trackCharacter)
	if player.Character then
		task.spawn(trackCharacter, player.Character)
	end
end
Players.PlayerAdded:Connect(trackPlayer)
for _, player in ipairs(Players:GetPlayers()) do
	trackPlayer(player)
end
