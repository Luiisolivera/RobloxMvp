--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local NarutoLayout = require(script.Parent.Maps.Naruto.NarutoLayout)
local NarutoStage = require(script.Parent.Maps.Naruto.NarutoStage)
local remote = ReplicatedStorage:WaitForChild("PainPreviewAction") :: RemoteEvent
local origin = Vector3.zero

local stage = NarutoStage.Build({ Origin = origin, ApplyLighting = true, CreateSpawnLocation = true, UseBlenderLandmarks = true })
for i = 1, 4 do NarutoStage.SetZoneGatesLocked(stage, NarutoStage.GetZoneIdForRound(i), false, false, true) end

local mockBoss: Model? = nil
local function spawnMockBoss()
	if mockBoss and mockBoss.Parent then mockBoss:Destroy() end
	local model = Instance.new("Model")
	model.Name = "PainMockBoss"
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"; hrp.Anchored = true; hrp.Size = Vector3.new(3, 6, 2)
	hrp.Position = NarutoStage.GetBossSpawn(stage, "Naruto_Z5", origin) + Vector3.new(0, 3, 0)
	hrp.Color = Color3.fromRGB(168, 112, 255); hrp.Parent = model
	local hum = Instance.new("Humanoid"); hum.MaxHealth = 100; hum.Health = 100; hum.DisplayName = "Pain (Prueba)"; hum.Parent = model
	model.PrimaryPart = hrp; model.Parent = workspace; mockBoss = model
	NarutoStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "PortalEntered", "Transición lista hacia la Cueva del Sabio (Kabuto)")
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
		local zoneId = NarutoStage.GetZoneIdForRound(math.clamp(math.floor(value), 1, NarutoLayout.TOTAL_CHAMBERS))
		NarutoStage.ApplyZoneLighting(zoneId)
		teleport(player, NarutoStage.GetZoneEntryPosition(zoneId, origin))
	elseif action == "DefeatBoss" then
		if mockBoss and mockBoss.Parent then
			local hum = mockBoss:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = 0; mockBoss:Destroy() end
		else
			NarutoStage.SetExitPortalActive(stage, true, false)
		end
	elseif action == "ResetBoss" then
		spawnMockBoss()
	end
end)
