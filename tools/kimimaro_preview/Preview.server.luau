--!strict
-- Ensayo aislado del escenario NO LINEAL de Kimimaro en Roblox Studio (sin modificar GameServer).
-- Permite:
--   * Recorrer las 7 antesalas eligiendo entre 1, 2 o 3 puertas aleatorias con carteles de habilidad.
--   * Saltar directamente a cualquiera de los 11 escenarios (6 Combate + 4 Evento vacío + Jefe Kimimaro).
--   * Derrotar al muñeco de prueba de Kimimaro para verificar que el portal 3D dorado a Gaara se activa.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

if not RunService:IsStudio() then
	return
end

local KimimaroLayout = require(script.Parent.Maps.Kimimaro.KimimaroLayout)
local KimimaroStage = require(script.Parent.Maps.Kimimaro.KimimaroStage)

local remote = ReplicatedStorage:WaitForChild("KimimaroPreviewAction") :: RemoteEvent
local origin = Vector3.zero

local currentRound = 1
local visited: { [string]: boolean } = {}
local transitioning = false
local mockBoss: Model? = nil

local SAMPLE_SLOTS: { KimimaroStage.CandidateSlot } = {
	{ Slot = "Skill1", Label = "Habilidad 1: Clones de Sombra", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
	{ Slot = "Skill2", Label = "Habilidad 2: Rasengan", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
	{ Slot = "Passive", Label = "Pasiva: Sustitución", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
	{ Slot = "Ultimate", Label = "Definitiva: Modo Kurama", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
}

local initialId = KimimaroLayout.PickInitialTemplateId()
local stage = KimimaroStage.Build({
	Origin = origin,
	ApplyLighting = true,
	CreateSpawnLocation = true,
	UseHunyuanMeshes = true,
	InitialTemplateId = initialId,
})

local function teleportAll(pos: Vector3)
	for _, p in ipairs(Players:GetPlayers()) do
		local char = p.Character
		local root = if char then char:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = CFrame.new(pos)
		end
	end
end

local function destroyMockBoss()
	if mockBoss and mockBoss.Parent then
		mockBoss:Destroy()
	end
	mockBoss = nil
end

local function spawnMockKimimaro()
	destroyMockBoss()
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
		remote:FireClient(player, "Notice", "Transición lista hacia la Arena de Gaara")
	end)
end

local loadTemplateAndDoors: (templateId: string, roundNum: number, noticeMsg: string?) -> ()

local function wireDoors()
	for _, h in ipairs(KimimaroStage.GetDoorTriggers(stage)) do
		local offer = h.Offer
		local function onPick(_player: Player)
			if transitioning then
				return
			end
			transitioning = true
			local nextRound = math.min(currentRound + 1, KimimaroLayout.BOSS_ROUND)
			loadTemplateAndDoors(
				offer.TargetTemplateId,
				nextRound,
				string.format("⬆ +1 %s → %s", offer.Title, offer.TargetDisplayName)
			)
			task.delay(0.55, function()
				transitioning = false
			end)
		end

		h.Trigger.Touched:Connect(function(hit: BasePart)
			local p = hit.Parent and Players:GetPlayerFromCharacter(hit.Parent)
			if p then
				onPick(p)
			end
		end)
		if h.Prompt then
			h.Prompt.Triggered:Connect(onPick)
		end
	end
end

loadTemplateAndDoors = function(templateId: string, roundNum: number, noticeMsg: string?)
	currentRound = roundNum
	visited[templateId] = true
	destroyMockBoss()

	KimimaroStage.LoadChamber(stage, templateId, roundNum, true)
	local def = KimimaroLayout.Templates[templateId]
	if def.Category == "Boss" then
		spawnMockKimimaro()
	else
		local offers = KimimaroStage.PickBranchOffers(roundNum, visited, SAMPLE_SLOTS, roundNum >= KimimaroLayout.TOTAL_ANTECHAMBERS)
		KimimaroStage.SetupBranchDoors(stage, offers, false, true)
		wireDoors()
	end

	teleportAll(KimimaroStage.GetActiveEntryPosition(stage))
	local msg = noticeMsg or string.format("Antesala %d/%d · %s", math.min(roundNum, 7), KimimaroLayout.TOTAL_ANTECHAMBERS, def.DisplayName)
	for _, p in ipairs(Players:GetPlayers()) do
		remote:FireClient(p, "Notice", msg)
	end
end

loadTemplateAndDoors(initialId, 1, "Preview iniciado (sala aleatoria) — Cruza una puerta o elige un escenario")

remote.OnServerEvent:Connect(function(player: Player, action: unknown, value: unknown)
	if action == "LoadTemplate" and typeof(value) == "string" and KimimaroLayout.Templates[value] then
		local def = KimimaroLayout.Templates[value]
		local r = if def.Category == "Boss" then KimimaroLayout.BOSS_ROUND else math.clamp(currentRound, 1, KimimaroLayout.TOTAL_ANTECHAMBERS)
		loadTemplateAndDoors(value, r)
	elseif action == "RerollDoors" then
		if KimimaroStage.GetActiveZoneDef(stage).Category ~= "Boss" then
			local offers = KimimaroStage.PickBranchOffers(currentRound, visited, SAMPLE_SLOTS, currentRound >= KimimaroLayout.TOTAL_ANTECHAMBERS)
			KimimaroStage.SetupBranchDoors(stage, offers, false, true)
			wireDoors()
			remote:FireClient(player, "Notice", string.format("Re-tirada: %d puerta(s) generada(s)", #offers))
		end
	elseif action == "ResetRun" then
		visited = {}
		loadTemplateAndDoors(KimimaroLayout.PickInitialTemplateId(), 1, "Nueva run aleatoria (Antesala 1/7)")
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
		if KimimaroStage.GetActiveZoneDef(stage).Category == "Boss" then
			spawnMockKimimaro()
		else
			loadTemplateAndDoors(KimimaroLayout.BOSS_TEMPLATE_ID, KimimaroLayout.BOSS_ROUND)
		end
	end
end)
