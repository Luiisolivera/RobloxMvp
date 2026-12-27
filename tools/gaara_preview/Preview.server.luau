--!strict
-- Ensayo aislado no lineal del Estadio Chunin (Gaara / Shukaku), 100% nativo.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

local GaaraLayout = require(script.Parent.Maps.Gaara.GaaraLayout)
local GaaraStage = require(script.Parent.Maps.Gaara.GaaraStage)

local remote = ReplicatedStorage:WaitForChild("GaaraPreviewAction") :: RemoteEvent
local origin = Vector3.zero
local stage = GaaraStage.Build({ Origin = origin, ApplyLighting = true, CreateSpawnLocation = true })
local mockBoss: Model? = nil

local function spawnMockGaara(isShukaku: boolean)
	if mockBoss and mockBoss.Parent then mockBoss:Destroy() end
	local model = Instance.new("Model")
	model.Name = if isShukaku then "ShukakuMockBoss" else "GaaraMockBoss"
	local spawnPos = if isShukaku then GaaraStage.GetShukakuAnchor(stage, origin) else GaaraStage.GetBossSpawn(stage, origin)
	local bodySize = if isShukaku then Vector3.new(28, 38, 26) else Vector3.new(3.0, 5.8, 1.9)
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"; hrp.Anchored = true; hrp.Size = bodySize
	hrp.Position = spawnPos + Vector3.new(0, bodySize.Y * 0.5, 0)
	hrp.Color = if isShukaku then Color3.fromRGB(220, 184, 128) else Color3.fromRGB(168, 52, 48)
	hrp.Material = if isShukaku then Enum.Material.Sand else Enum.Material.SmoothPlastic
	hrp.Parent = model
	local hum = Instance.new("Humanoid"); hum.MaxHealth = 100; hum.Health = 100
	hum.DisplayName = if isShukaku then "Shukaku Fase 2 (Escala)" else "Gaara (Prueba)"; hum.Parent = model
	model.PrimaryPart = hrp; model.Parent = workspace; mockBoss = model
	GaaraStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "PortalEntered", "Transición lista hacia el Cañón de Arcilla (Deidara)")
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
		local isBoss = (raw == 5 or raw >= GaaraLayout.BOSS_ROUND)
		local idx = if isBoss then GaaraLayout.BOSS_ROUND else math.clamp(raw, 1, GaaraLayout.TOTAL_CHAMBERS)
		local tplId = if isBoss then GaaraLayout.BOSS_TEMPLATE_ID else GaaraLayout.AllTemplateIds[math.min(idx, #GaaraLayout.AllTemplateIds)]
		GaaraStage.LoadChamber(stage, tplId, idx, false)
		if isBoss then spawnMockGaara(false) end
		teleport(player, GaaraStage.GetActiveEntryPosition(stage))
	elseif action == "SpawnShukaku" then
		GaaraStage.LoadChamber(stage, GaaraLayout.BOSS_TEMPLATE_ID, GaaraLayout.BOSS_ROUND, false)
		spawnMockGaara(true)
		teleport(player, GaaraStage.GetActiveEntryPosition(stage))
	elseif action == "DefeatBoss" then
		if mockBoss and mockBoss.Parent then
			local hum = mockBoss:FindFirstChildOfClass("Humanoid")
			if hum and hum.Health > 0 then hum.Health = 0; mockBoss:Destroy() end
		else
			GaaraStage.SetExitPortalActive(stage, true, false)
		end
	elseif action == "ResetBoss" then
		spawnMockGaara(false)
	end
end)
