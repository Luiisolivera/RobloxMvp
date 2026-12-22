--!strict
-- Ensayo aislado del escenario de Zabuza en Roblox Studio (sin modificar GameServer).
-- Permite abrir todas las compuertas, saltar entre las 5 cámaras y vencer un muñeco de prueba
-- de Zabuza para verificar que el portal 3D de Hunyuan detrás de él se activa al derrotarlo.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local ZabuzaLayout = require(script.Parent.Maps.Zabuza.ZabuzaLayout)
local ZabuzaStage = require(script.Parent.Maps.Zabuza.ZabuzaStage)

local remote = ReplicatedStorage:WaitForChild("ZabuzaPreviewAction") :: RemoteEvent
local origin = Vector3.zero

local stage = ZabuzaStage.Build({
	Origin = origin,
	ApplyLighting = true,
	CreateSpawnLocation = true,
	UseHunyuanMeshes = true,
})

-- Deja abiertas las puertas de las cámaras 1–4 para recorrer libremente el puente en el preview
for chamberNum = 1, 4 do
	local zoneId = ZabuzaStage.GetZoneIdForRound(chamberNum)
	ZabuzaStage.SetZoneGatesLocked(stage, zoneId, false, false, true)
end

-- Muñeco de prueba de Zabuza sobre el altar circular de la Cámara 5
local mockBoss: Model? = nil

local function spawnMockZabuza()
	if mockBoss and mockBoss.Parent then
		mockBoss:Destroy()
	end
	local bossPos = ZabuzaStage.GetBossSpawn(stage, origin)

	local model = Instance.new("Model")
	model.Name = "ZabuzaMockBoss"

	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Anchored = true
	hrp.Size = Vector3.new(3.2, 6.2, 2.0)
	hrp.Position = bossPos + Vector3.new(0, 3.1, 0)
	hrp.Color = Color3.fromRGB(48, 66, 82)
	hrp.Material = Enum.Material.SmoothPlastic
	hrp.Parent = model

	local sword = Instance.new("Part")
	sword.Name = "KubikiribochoPlaceholder"
	sword.Anchored = true
	sword.CanCollide = false
	sword.Size = Vector3.new(0.45, 7.2, 1.8)
	sword.CFrame = hrp.CFrame * CFrame.new(2.2, 0.8, 0.5) * CFrame.Angles(0, 0, math.rad(-22))
	sword.Color = Color3.fromRGB(168, 178, 188)
	sword.Material = Enum.Material.Metal
	sword.Parent = model

	local hum = Instance.new("Humanoid")
	hum.MaxHealth = 100
	hum.Health = 100
	hum.DisplayName = "Zabuza (Prueba)"
	hum.Parent = model

	model.PrimaryPart = hrp
	model.Parent = workspace
	mockBoss = model

	-- Conecta la derrota del jefe con la activación del portal 3D detrás de él
	ZabuzaStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "PortalEntered", "Transición lista hacia el Bosque de Kimimaro")
	end)
end

spawnMockZabuza()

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
		local chamber = math.clamp(math.floor(value), 1, ZabuzaLayout.TOTAL_CHAMBERS)
		local zoneId = ZabuzaStage.GetZoneIdForRound(chamber)
		ZabuzaStage.ApplyZoneLighting(zoneId)
		teleport(player, ZabuzaStage.GetZoneEntryPosition(zoneId, origin))
	elseif action == "DefeatZabuza" then
		if mockBoss and mockBoss.Parent then
			local hum = mockBoss:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then
				hum.Health = 0
				mockBoss:Destroy()
			end
		else
			ZabuzaStage.SetExitPortalActive(stage, true, false)
		end
	elseif action == "ResetBoss" then
		spawnMockZabuza()
	end
end)
