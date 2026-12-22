--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local MadaraLayout = require(script.Parent.Maps.Madara.MadaraLayout)
local MadaraStage = require(script.Parent.Maps.Madara.MadaraStage)
local remote = ReplicatedStorage:WaitForChild("MadaraPreviewAction") :: RemoteEvent
local origin = Vector3.zero

local stage = MadaraStage.Build({ Origin = origin, ApplyLighting = true, CreateSpawnLocation = true, UseHunyuanMeshes = true })
for i = 1, 4 do MadaraStage.SetZoneGatesLocked(stage, MadaraStage.GetZoneIdForRound(i), false, false, true) end

local mockBoss: Model? = nil
local function spawnMockBoss()
	if mockBoss and mockBoss.Parent then mockBoss:Destroy() end
	local model = Instance.new("Model")
	model.Name = "MadaraMockBoss"
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"; hrp.Anchored = true; hrp.Size = Vector3.new(3.2, 6.2, 2.0)
	hrp.Position = MadaraStage.GetBossSpawn(stage, origin) + Vector3.new(0, 3.1, 0)
	hrp.Color = Color3.fromRGB(168, 36, 48); hrp.Parent = model
	local hum = Instance.new("Humanoid"); hum.MaxHealth = 100; hum.Health = 100; hum.DisplayName = "Madara (Prueba)"; hum.Parent = model
	model.PrimaryPart = hrp; model.Parent = workspace; mockBoss = model
	MadaraStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "PortalEntered", "Portal final activo — ¡Victoria del Arco de Naruto!")
	end)
end
spawnMockBoss()

local function teleport(player: Player, pos: Vector3)
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then root.AssemblyLinearVelocity = Vector3.zero; root.CFrame = CFrame.new(pos) end
end

remote.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
	if action == "JumpChamber" and typeof(value) == "number" then
		local zoneId = MadaraStage.GetZoneIdForRound(math.clamp(math.floor(value), 1, MadaraLayout.TOTAL_CHAMBERS))
		MadaraStage.ApplyZoneLighting(zoneId)
		teleport(player, MadaraStage.GetZoneEntryPosition(zoneId, origin))
	elseif action == "DefeatBoss" then
		if mockBoss and mockBoss.Parent then
			local hum = mockBoss:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = 0; mockBoss:Destroy() end
		else
			MadaraStage.SetExitPortalActive(stage, true, false)
		end
	elseif action == "ResetBoss" then
		spawnMockBoss()
	end
end)
