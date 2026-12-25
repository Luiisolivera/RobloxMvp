--!strict
-- Ensayo aislado del nuevo escenario NO LINEAL de Zabuza en Roblox Studio (sin modificar GameServer).
-- Permite:
--   * Recorrer las 7 antesalas eligiendo entre 1, 2 o 3 puertas aleatorias con carteles de habilidad.
--   * Saltar directamente a cualquiera de los 11 escenarios (6 Combate + 4 Evento vacío + Jefe Zabuza).
--   * Derrotar al muñeco de prueba de Zabuza para comprobar la activación del portal 3D (01_rift_portal_arch).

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

local currentRound = 1
local visited: { [string]: boolean } = {}
local transitioning = false
local mockBoss: Model? = nil

local SAMPLE_SLOTS: { ZabuzaStage.CandidateSlot } = {
	{ Slot = "Skill1", Label = "Habilidad 1: Clones de Sombra", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
	{ Slot = "Skill2", Label = "Habilidad 2: Rasengan", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
	{ Slot = "Passive", Label = "Pasiva: Sustitución", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
	{ Slot = "Ultimate", Label = "Definitiva: Modo Kurama", SubLabel = "Al pasar esta puerta: +1 Nivel", IsMaxed = false },
}

local stage = ZabuzaStage.Build({
	Origin = origin,
	ApplyLighting = true,
	CreateSpawnLocation = true,
	UseHunyuanMeshes = true,
	InitialTemplateId = ZabuzaLayout.DEFAULT_START_TEMPLATE_ID,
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

local function spawnMockZabuza()
	destroyMockBoss()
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

	ZabuzaStage.BindPortalToBoss(stage, model, function(player: Player)
		remote:FireClient(player, "Notice", "Transición lista hacia el Bosque de Kimimaro")
	end)
end

local loadTemplateAndDoors: (templateId: string, roundNum: number, noticeMsg: string?) -> ()

local function wireDoors()
	for _, h in ipairs(ZabuzaStage.GetDoorTriggers(stage)) do
		local offer = h.Offer
		local function onPick(player: Player)
			if transitioning then
				return
			end
			transitioning = true
			local nextRound = math.min(currentRound + 1, ZabuzaLayout.BOSS_ROUND)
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

	ZabuzaStage.LoadChamber(stage, templateId, roundNum, true)
	local def = ZabuzaLayout.Templates[templateId]
	if def.Category == "Boss" then
		spawnMockZabuza()
	else
		local offers = ZabuzaStage.PickBranchOffers(roundNum, visited, SAMPLE_SLOTS, roundNum >= ZabuzaLayout.TOTAL_ANTECHAMBERS)
		-- En el preview dejamos las puertas abiertas para explorar libremente
		ZabuzaStage.SetupBranchDoors(stage, offers, false, true)
		wireDoors()
	end

	teleportAll(ZabuzaStage.GetActiveEntryPosition(stage))
	local msg = noticeMsg or string.format("Antesala %d/%d · %s", math.min(roundNum, 7), ZabuzaLayout.TOTAL_ANTECHAMBERS, def.DisplayName)
	for _, p in ipairs(Players:GetPlayers()) do
		remote:FireClient(p, "Notice", msg)
	end
end

-- Arranca la primera antesala con sus 1..3 puertas abiertas
loadTemplateAndDoors(ZabuzaLayout.DEFAULT_START_TEMPLATE_ID, 1, "Preview iniciado — Cruza una puerta o elige un escenario")

remote.OnServerEvent:Connect(function(_player: Player, action: unknown, value: unknown)
	if action == "LoadTemplate" and typeof(value) == "string" and ZabuzaLayout.Templates[value] then
		local def = ZabuzaLayout.Templates[value]
		local r = if def.Category == "Boss" then ZabuzaLayout.BOSS_ROUND else math.clamp(currentRound, 1, ZabuzaLayout.TOTAL_ANTECHAMBERS)
		loadTemplateAndDoors(value, r)
	elseif action == "RerollDoors" then
		if ZabuzaStage.GetActiveZoneDef(stage).Category ~= "Boss" then
			local offers = ZabuzaStage.PickBranchOffers(currentRound, visited, SAMPLE_SLOTS, currentRound >= ZabuzaLayout.TOTAL_ANTECHAMBERS)
			ZabuzaStage.SetupBranchDoors(stage, offers, false, true)
			wireDoors()
			remote:FireClient(_player, "Notice", string.format("Re-tirada: %d puerta(s) generada(s)", #offers))
		end
	elseif action == "ResetRun" then
		visited = {}
		loadTemplateAndDoors(ZabuzaLayout.PickInitialTemplateId(), 1, "Nueva run aleatoria (Antesala 1/7)")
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
		if ZabuzaStage.GetActiveZoneDef(stage).Category == "Boss" then
			spawnMockZabuza()
		else
			loadTemplateAndDoors(ZabuzaLayout.BOSS_TEMPLATE_ID, ZabuzaLayout.BOSS_ROUND)
		end
	end
end)
