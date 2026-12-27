--!strict
-- Ensayo aislado no lineal del Cañón de Arcilla (Deidara), 100% nativo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local DeidaraLayout = require(script.Parent.Maps.Deidara.DeidaraLayout)
local DeidaraStage = require(script.Parent.Maps.Deidara.DeidaraStage)
local remote = ReplicatedStorage:WaitForChild("DeidaraPreviewAction") :: RemoteEvent
local origin = Vector3.zero

local stage = DeidaraStage.Build({ Origin = origin, ApplyLighting = true, CreateSpawnLocation = true })
local mockBoss: Model? = nil

local function spawnMockBoss()
	if mockBoss and mockBoss.Parent then mockBoss:Destroy() end
	local model = Instance.new("Model"); model.Name = "DeidaraMockBoss"
	local hrp = Instance.new("Part"); hrp.Name = "HumanoidRootPart"; hrp.Anchored = true; hrp.Size = Vector3.new(3, 6, 2)
	hrp.Position = DeidaraStage.GetBossSpawn(stage, origin) + Vector3.new(0, 3, 0)
	hrp.Color = Color3.fromRGB(238, 224, 184); hrp.Parent = model
	local hum = Instance.new("Humanoid"); hum.MaxHealth = 100; hum.Health = 100; hum.DisplayName = "Deidara (Prueba)"; hum.Parent = model
	model.PrimaryPart = hrp; model.Parent = workspace; mockBoss = model
	DeidaraStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "PortalEntered", "Transición lista hacia el Bosque de Jashin (Hidan y Kakuzu)")
	end)
end

local function teleport(player: Player, pos: Vector3)
	local char = player.Character
	local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then root.AssemblyLinearVelocity = Vector3.zero; root.CFrame = CFrame.new(pos) end
end

remote.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
	if action == "JumpChamber" and typeof(value) == "number" then
		local raw = math.floor(value)
		local isBoss = (raw == 5 or raw >= DeidaraLayout.BOSS_ROUND)
		local idx = if isBoss then DeidaraLayout.BOSS_ROUND else math.clamp(raw, 1, DeidaraLayout.TOTAL_CHAMBERS)
		local tplId = if isBoss then DeidaraLayout.BOSS_TEMPLATE_ID else DeidaraLayout.AllTemplateIds[math.min(idx, #DeidaraLayout.AllTemplateIds)]
		DeidaraStage.LoadChamber(stage, tplId, idx, false)
		if isBoss then spawnMockBoss() end
		teleport(player, DeidaraStage.GetActiveEntryPosition(stage))
	elseif action == "DefeatBoss" then
		if mockBoss and mockBoss.Parent then
			local hum = mockBoss:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = 0; mockBoss:Destroy() end
		else
			DeidaraStage.SetExitPortalActive(stage, true, false)
		end
	elseif action == "ResetBoss" then
		spawnMockBoss()
	end
end)
