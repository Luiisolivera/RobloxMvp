--!strict
-- Ensayo aislado del escenario de Kimimaro en Roblox Studio (sin modificar GameServer).
-- Permite recorrer las 5 cámaras y derrotar un muñeco de prueba de Kimimaro para verificar
-- que el portal 3D envuelto en huesos detrás de él se activa con energía dorada hacia Gaara.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local KimimaroLayout = require(script.Parent.Maps.Kimimaro.KimimaroLayout)
local KimimaroStage = require(script.Parent.Maps.Kimimaro.KimimaroStage)

local remote = ReplicatedStorage:WaitForChild("KimimaroPreviewAction") :: RemoteEvent
local origin = Vector3.zero

local stage = KimimaroStage.Build({
	Origin = origin,
	ApplyLighting = true,
	CreateSpawnLocation = true,
	UseHunyuanMeshes = true,
})

for chamberNum = 1, 4 do
	local zoneId = KimimaroStage.GetZoneIdForRound(chamberNum)
	KimimaroStage.SetZoneGatesLocked(stage, zoneId, false, false, true)
end

local mockBoss: Model? = nil

local function spawnMockKimimaro()
	if mockBoss and mockBoss.Parent then
		mockBoss:Destroy()
	end
	local bossPos = KimimaroStage.GetBossSpawn(stage, origin)

	local model = Instance.new("Model")
	model.Name = "KimimaroMockBoss"

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Anchored = true
	hrp.Size = Vector3.new(2.8, 5.8, 1.8)
	hrp.Position = bossPos + Vector3.new(0, 2.9, 0)
	hrp.Color = Color3.fromRGB(234, 232, 224)
	hrp.Material = Enum.Material.SmoothPlastic
	hrp.Parent = model

	local boneLance = Instance.new("Part")
	boneLance.Name = "BoneLancePlaceholder"
	boneLance.Anchored = true
	boneLance.CanCollide = false
	boneLance.Size = Vector3.new(0.65, 6.8, 0.65)
	boneLance.CFrame = hrp.CFrame * CFrame.new(1.9, 0.6, 0.4) * CFrame.Angles(0, 0, math.rad(-18))
	boneLance.Color = Color3.fromRGB(242, 236, 220)
	boneLance.Material = Enum.Material.SmoothPlastic
	boneLance.Parent = model

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = 100
	hum.Health = 100
	hum.DisplayName = "Kimimaro (Prueba)"
	hum.Parent = model

	model.PrimaryPart = hrp
	model.Parent = workspace
	mockBoss = model

	KimimaroStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "PortalEntered", "Transición lista hacia la Arena de Gaara")
	end)
end

spawnMockKimimaro()

local function teleport(player: Player, pos: Vector3)
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = CFrame.new(pos)
	end
end

remote.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
	if action == "JumpChamber" and typeof(value) == "number" then
		local chamber = math.clamp(math.floor(value), 1, KimimaroLayout.TOTAL_CHAMBERS)
		local zoneId = KimimaroStage.GetZoneIdForRound(chamber)
		KimimaroStage.ApplyZoneLighting(zoneId)
		teleport(player, KimimaroStage.GetZoneEntryPosition(zoneId, origin))
	elseif action == "DefeatKimimaro" then
		if mockBoss and mockBoss.Parent then
			local hum = mockBoss:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum.Health = 0
				mockBoss:Destroy()
			end
		else
			KimimaroStage.SetExitPortalActive(stage, true, false)
		end
	elseif action == "ResetBoss" then
		spawnMockKimimaro()
	end
end)
