--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local ObitoLayout = require(script.Parent.Maps.Obito.ObitoLayout)
local ObitoStage = require(script.Parent.Maps.Obito.ObitoStage)
local remote = ReplicatedStorage:WaitForChild("ObitoPreviewAction") :: RemoteEvent
local origin = Vector3.zero

local stage = ObitoStage.Build({ Origin = origin, ApplyLighting = true, CreateSpawnLocation = true, UseHunyuanMeshes = true })
for i = 1, 4 do ObitoStage.SetZoneGatesLocked(stage, ObitoStage.GetZoneIdForRound(i), false, false, true) end

local mockBoss: Model? = nil
local function spawnMockBoss()
	if mockBoss and mockBoss.Parent then mockBoss:Destroy() end
	local model = Instance.new("Model")
	model.Name = "ObitoMockBoss"
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"; hrp.Anchored = true; hrp.Size = Vector3.new(3, 6, 2)
	hrp.Position = ObitoStage.GetBossSpawn(stage, origin) + Vector3.new(0, 3, 0)
	hrp.Color = Color3.fromRGB(224, 98, 42); hrp.Parent = model
	local hum = Instance.new("Humanoid"); hum.MaxHealth = 100; hum.Health = 100; hum.DisplayName = "Obito (Prueba)"; hum.Parent = model
	model.PrimaryPart = hrp; model.Parent = workspace; mockBoss = model
	ObitoStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "PortalEntered", "Transición lista hacia el Campo de Guerra (Madara)")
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
		local zoneId = ObitoStage.GetZoneIdForRound(math.clamp(math.floor(value), 1, ObitoLayout.TOTAL_CHAMBERS))
		ObitoStage.ApplyZoneLighting(zoneId)
		teleport(player, ObitoStage.GetZoneEntryPosition(zoneId, origin))
	elseif action == "DefeatBoss" then
		if mockBoss and mockBoss.Parent then
			local hum = mockBoss:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = 0; mockBoss:Destroy() end
		else
			ObitoStage.SetExitPortalActive(stage, true, false)
		end
	elseif action == "ResetBoss" then
		spawnMockBoss()
	end
end)
