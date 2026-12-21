--!strict
-- Lógica autoritativa en servidor para los 3 ataques firma de Vetto (Paso 2):
-- 1. Attack_BeastMagic (Garra de Oso) — carga lenta con llama marrón en brazo derecho,
--    evento "Golpe" en cuadro 32, zona frontal corta, enfriamiento ~3 s e interrupción por golpe fuerte/muerte.
-- 2. Attack_CurseGrip      — agarre/aplastamiento frontal brutal que maldice y reduce curación.
-- 3. Attack_MythicalBeast  — tercer ojo (regenera +12% HP) + 2 círculos de runas + ráfaga doble.

local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Configs = Shared:WaitForChild("Configs")
local MinibossBaseMotionConfig = require(Configs:WaitForChild("MinibossBaseMotionConfig"))
local VettoConfig = require(Configs:WaitForChild("VettoConfig"))

local VettoCombatService = {}

VettoCombatService.Config = {
	BeastMagic = VettoConfig.Attacks.BeastMagic,
	CurseGrip = VettoConfig.Attacks.CurseGrip,
	MythicalBeast = VettoConfig.Attacks.MythicalBeast,
}

type ActiveAttackState = {
	AttackName: string,
	Token: number,
	Cancelled: boolean,
	Connections: { RBXScriptConnection },
	Track: AnimationTrack?,
	Anim: Animation?,
	UsedStudioPreview: boolean,
}

local lastAttackAt: { [Model]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local activeAttacks: { [Model]: ActiveAttackState } = setmetatable({}, { __mode = "k" }) :: any
local registeredServerIds: { [string]: string } = {}
local globalToken = 0

local function normalizeAttackName(attackName: string): string
	if attackName == "GarraDeOso" or attackName == "Attack_GarraDeOso" or attackName == "BearClaw" then
		return "Attack_BeastMagic"
	end
	return attackName
end

local function getAbilityRemote(): RemoteEvent?
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local r = remotes and remotes:FindFirstChild("AbilityEffect")
	return if r and r:IsA("RemoteEvent") then r else nil
end

local function getRootPart(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	local hrp = model:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	local body = model:FindFirstChild("VettoBody")
	if body and body:IsA("BasePart") then
		return body
	end
	return nil
end

local function getTargets(isInRun: (Player) -> boolean): { { Player: Player?, Char: Model, Root: BasePart, Hum: Humanoid } }
	local out = {}
	for _, player in Players:GetPlayers() do
		if isInRun(player) then
			local ch = player.Character
			local r = ch and ch:FindFirstChild("HumanoidRootPart")
			local h = ch and ch:FindFirstChildOfClass("Humanoid")
			if ch and r and r:IsA("BasePart") and h and h.Health > 0 then
				table.insert(out, { Player = player, Char = ch, Root = r, Hum = h })
			end
		end
	end
	-- Incluir aliados invocados (ej. Clones de Sombra)
	local alliesFolder = workspace:FindFirstChild("ActiveAllies")
	if alliesFolder then
		for _, ally in alliesFolder:GetChildren() do
			if ally:IsA("Model") then
				local r = ally:FindFirstChild("HumanoidRootPart")
				local h = ally:FindFirstChildOfClass("Humanoid")
				if r and r:IsA("BasePart") and h and h.Health > 0 then
					table.insert(out, { Player = nil, Char = ally, Root = r, Hum = h })
				end
			end
		end
	end
	return out
end

local function getForwardUnit(cf: CFrame): Vector3
	local fwd = Vector3.new(cf.LookVector.X, 0, cf.LookVector.Z)
	if fwd.Magnitude > 1e-4 then
		return fwd.Unit
	end
	return Vector3.new(0, 0, -1)
end

local function applyDamageToTarget(target: { Player: Player?, Char: Model, Root: BasePart, Hum: Humanoid }, amount: number): boolean
	-- Respetar esquiva de Sustitución del jugador si está activa
	local dodgeChance = (target.Char:GetAttribute("DodgeChance") :: number?) or 0
	if dodgeChance > 0 and math.random() < dodgeChance then
		local abilityRemote = getAbilityRemote()
		if abilityRemote then
			abilityRemote:FireAllClients("Dodge", { Position = target.Root.Position })
		end
		return false
	end
	target.Hum:TakeDamage(amount)
	return true
end

local function cleanupState(model: Model, state: ActiveAttackState)
	for _, conn in state.Connections do
		pcall(function() conn:Disconnect() end)
	end
	table.clear(state.Connections)
	if state.Track then
		pcall(function() state.Track:Stop(0.1) end)
		pcall(function() state.Track:Destroy() end)
		state.Track = nil
	end
	if state.Anim then
		pcall(function() state.Anim:Destroy() end)
		state.Anim = nil
	end
	if state.UsedStudioPreview and model.Parent then
		model:SetAttribute("VettoStudioAnim", "")
	end
	if activeAttacks[model] == state then
		activeAttacks[model] = nil
	end
end

function VettoCombatService.IsAttacking(model: Model): boolean
	local state = activeAttacks[model]
	return state ~= nil and not state.Cancelled
end

-- Corta cualquier ataque activo de Vetto (por golpe fuerte, aturdimiento, stagger o muerte)
function VettoCombatService.InterruptAttack(model: Model, reason: string?): boolean
	local state = activeAttacks[model]
	if not state or state.Cancelled then
		return false
	end
	state.Cancelled = true
	cleanupState(model, state)
	if model.Parent then
		model:SetAttribute("BeastAuraActive", false)
		model:SetAttribute("ActiveAttack", "")
		model:SetAttribute("VettoMotion", "")
	end
	local abilityRemote = getAbilityRemote()
	if abilityRemote then
		abilityRemote:FireAllClients("VettoAttackCancel", {
			Model = model,
			AttackName = state.AttackName,
			Reason = reason or "Interrupted",
		})
	end
	return true
end

function VettoCombatService.GetRemainingCooldown(model: Model, attackName: string): number
	local key = normalizeAttackName(attackName)
	local cfg = if key == "Attack_BeastMagic" then VettoCombatService.Config.BeastMagic
		elseif key == "Attack_CurseGrip" then VettoCombatService.Config.CurseGrip
		elseif key == "Attack_MythicalBeast" then VettoCombatService.Config.MythicalBeast
		else nil
	if not cfg then
		return 0
	end
	local map = lastAttackAt[model]
	local last = if map then map[key] else nil
	if not last then
		return 0
	end
	return math.max(0, cfg.Cooldown - (os.clock() - last))
end

-- Managed rigs use the local pose player. Combat timing remains on the server.
local function loadAttackTrack(_model: Model, _animName: string): (AnimationTrack?, Animation?, boolean)
	return nil, nil, false
end

local function wireInterrupts(model: Model, hum: Humanoid?, state: ActiveAttackState, heavyHitThreshold: number?)
	if hum then
		local prevHp = hum.Health
		table.insert(state.Connections, hum.Died:Connect(function()
			VettoCombatService.InterruptAttack(model, "Death")
		end))
		table.insert(state.Connections, hum.HealthChanged:Connect(function(newHp: number)
			if state.Cancelled then return end
			if newHp <= 0 then
				VettoCombatService.InterruptAttack(model, "Death")
			elseif heavyHitThreshold and (prevHp - newHp) >= heavyHitThreshold then
				VettoCombatService.InterruptAttack(model, "HeavyHit")
			end
			prevHp = newHp
		end))
	end

	for _, attrName in { "StunnedUntil", "DisplacedUntil", "Staggered", "HeavyHitInterrupt" } do
		table.insert(state.Connections, model:GetAttributeChangedSignal(attrName):Connect(function()
			if state.Cancelled then return end
			local v = model:GetAttribute(attrName)
			if attrName == "StunnedUntil" or attrName == "DisplacedUntil" then
				if typeof(v) == "number" and v > os.clock() then
					VettoCombatService.InterruptAttack(model, attrName)
				end
			elseif v == true then
				VettoCombatService.InterruptAttack(model, attrName)
			end
		end))
	end

	table.insert(state.Connections, model.AncestryChanged:Connect(function()
		if not model:IsDescendantOf(game) then
			VettoCombatService.InterruptAttack(model, "Removed")
		end
	end))
end

local function finishAttack(model: Model, state: ActiveAttackState)
	if activeAttacks[model] == state and not state.Cancelled then
		if model.Parent then
			model:SetAttribute("BeastAuraActive", false)
			model:SetAttribute("ActiveAttack", "")
		model:SetAttribute("VettoMotion", "")
		end
		cleanupState(model, state)
	end
end

function VettoCombatService.ExecuteAttack(
	model: Model,
	attackName: string,
	isInRun: (Player) -> boolean
): boolean
	local key = normalizeAttackName(attackName)
	local root = getRootPart(model)
	local hum = model:FindFirstChildOfClass("Humanoid")
	if not root or (hum and hum.Health <= 0) then
		return false
	end

	if activeAttacks[model] and not activeAttacks[model].Cancelled then
		return false
	end

	local remaining = VettoCombatService.GetRemainingCooldown(model, key)
	if remaining > 0 then
		return false
	end

	local abilityRemote = getAbilityRemote()
	local originCF = root.CFrame

	local map = lastAttackAt[model]
	if not map then
		map = {}
		lastAttackAt[model] = map
	end

	if key == "Attack_BeastMagic" then
		local cfg = VettoCombatService.Config.BeastMagic
		map[key] = os.clock()
		globalToken += 1
		local state: ActiveAttackState = {
			AttackName = key,
			Token = globalToken,
			Cancelled = false,
			Connections = {},
			Track = nil,
			Anim = nil,
			UsedStudioPreview = false,
		}
		activeAttacks[model] = state
		model:SetAttribute("BeastAuraActive", true)
		model:SetAttribute("VettoMotionStart", workspace:GetServerTimeNow())
		model:SetAttribute("VettoMotion", key)
		model:SetAttribute("ActiveAttack", key)
		wireInterrupts(model, hum, state, cfg.HeavyHitThreshold)

		local golpeFired = false

		if abilityRemote then
			abilityRemote:FireAllClients("VettoBeastMagicStart", {
				Model = model,
				CFrame = originCF,
			})
		end

		local function triggerGolpe()
			if state.Cancelled or golpeFired or activeAttacks[model] ~= state then
				return
			end
			if not model.Parent or (hum and hum.Health <= 0) then
				VettoCombatService.InterruptAttack(model, "Death")
				return
			end
			golpeFired = true
			local cf = root.CFrame
			local fwd = getForwardUnit(cf)

			if abilityRemote then
				abilityRemote:FireAllClients("VettoBeastMagicGolpe", {
					Model = model,
					CFrame = cf,
				})
			end

			for _, t in getTargets(isInRun) do
				local delta = t.Root.Position - cf.Position
				local horiz = Vector3.new(delta.X, 0, delta.Z)
				if delta.Magnitude <= cfg.Range
					and math.abs(delta.Y) <= cfg.MaxVerticalDiff
					and (horiz.Magnitude < 1.0 or fwd:Dot(horiz.Unit) >= cfg.MinDot) then
					if applyDamageToTarget(t, cfg.Damage) and cfg.GuardBreak then
						t.Char:SetAttribute("GuardBrokenUntil", os.clock() + 1.5)
					end
				end
			end
		end

		local track, anim, needsClientPreview = loadAttackTrack(model, key)
		if track and anim then
			state.Track = track
			state.Anim = anim
			state.UsedStudioPreview = needsClientPreview
			if needsClientPreview and RunService:IsStudio() then
				model:SetAttribute("VettoStudioAnim", key)
				model:SetAttribute("VettoStudioAnimSeq", state.Token)
			end
			table.insert(state.Connections, track:GetMarkerReachedSignal("Golpe"):Connect(triggerGolpe))
			table.insert(state.Connections, track.Stopped:Connect(function()
				finishAttack(model, state)
			end))
			track:Play(0.1)
			task.delay(cfg.TotalDuration + 0.35, function()
				finishAttack(model, state)
			end)
		else
			task.delay(cfg.Windup, triggerGolpe)
			task.delay(cfg.TotalDuration, function()
				finishAttack(model, state)
			end)
		end
		return true

	elseif key == "Attack_CurseGrip" then
		local cfg = VettoCombatService.Config.CurseGrip
		map[key] = os.clock()
		globalToken += 1
		local state: ActiveAttackState = {
			AttackName = key,
			Token = globalToken,
			Cancelled = false,
			Connections = {},
			Track = nil,
			Anim = nil,
			UsedStudioPreview = false,
		}
		activeAttacks[model] = state
		model:SetAttribute("VettoMotionStart", workspace:GetServerTimeNow())
		model:SetAttribute("VettoMotion", key)
		model:SetAttribute("ActiveAttack", key)
		wireInterrupts(model, hum, state, nil)

		if abilityRemote then
			abilityRemote:FireAllClients("VettoCurseGrip", { Model = model, CFrame = originCF })
		end

		local impactFired = false
		local function triggerCrush()
			if state.Cancelled or impactFired or activeAttacks[model] ~= state then
				return
			end
			if not model.Parent or (hum and hum.Health <= 0) then
				VettoCombatService.InterruptAttack(model, "Death")
				return
			end
			impactFired = true
			local cf = root.CFrame
			local fwd = getForwardUnit(cf)
			for _, t in getTargets(isInRun) do
				local delta = t.Root.Position - cf.Position
				local horiz = Vector3.new(delta.X, 0, delta.Z)
				if delta.Magnitude <= cfg.Range
					and math.abs(delta.Y) <= cfg.MaxVerticalDiff
					and (horiz.Magnitude < 1.0 or fwd:Dot(horiz.Unit) >= cfg.MinDot) then
					if applyDamageToTarget(t, cfg.Damage) then
						local ch = t.Char
						if cfg.GuardBreak then
							ch:SetAttribute("GuardBrokenUntil", os.clock() + 1.5)
						end
						ch:SetAttribute("VettoCursedUntil", os.clock() + cfg.CurseDuration)
						ch:SetAttribute("HealMultiplier", cfg.HealMultiplier)
						task.delay(cfg.CurseDuration, function()
							if ch.Parent and os.clock() >= ((ch:GetAttribute("VettoCursedUntil") :: number?) or 0) then
								ch:SetAttribute("HealMultiplier", 1.0)
							end
						end)
					end
				end
			end
		end

		local track, anim, needsClientPreview = loadAttackTrack(model, key)
		if track and anim then
			state.Track = track
			state.Anim = anim
			state.UsedStudioPreview = needsClientPreview
			if needsClientPreview and RunService:IsStudio() then
				model:SetAttribute("VettoStudioAnim", key)
				model:SetAttribute("VettoStudioAnimSeq", state.Token)
			end
			table.insert(state.Connections, track:GetMarkerReachedSignal("CrushImpact"):Connect(triggerCrush))
			table.insert(state.Connections, track.Stopped:Connect(function()
				finishAttack(model, state)
			end))
			track:Play(0.1)
			task.delay(cfg.Windup + 0.15, triggerCrush)
			task.delay(cfg.TotalDuration + 0.35, function()
				finishAttack(model, state)
			end)
		else
			task.delay(cfg.Windup, triggerCrush)
			task.delay(cfg.TotalDuration, function()
				finishAttack(model, state)
			end)
		end
		return true

	elseif key == "Attack_MythicalBeast" then
		local cfg = VettoCombatService.Config.MythicalBeast
		map[key] = os.clock()
		globalToken += 1
		local state: ActiveAttackState = {
			AttackName = key,
			Token = globalToken,
			Cancelled = false,
			Connections = {},
			Track = nil,
			Anim = nil,
			UsedStudioPreview = false,
		}
		activeAttacks[model] = state
		model:SetAttribute("ThirdEyeOpen", true)
		model:SetAttribute("VettoMotionStart", workspace:GetServerTimeNow())
		model:SetAttribute("VettoMotion", key)
		model:SetAttribute("ActiveAttack", key)
		wireInterrupts(model, hum, state, nil)

		if abilityRemote then
			abilityRemote:FireAllClients("VettoMythicalBeast", { Model = model, CFrame = originCF })
		end

		local regenDone = false
		local pulse1Done = false
		local pulse2Done = false

		local function triggerRegen()
			if state.Cancelled or regenDone or activeAttacks[model] ~= state then return end
			if not model.Parent or not hum or hum.Health <= 0 then return end
			regenDone = true
			hum.Health = math.min(hum.MaxHealth, hum.Health + hum.MaxHealth * cfg.RegenRatio)
		end

		local function triggerPulse(which: number)
			if state.Cancelled or activeAttacks[model] ~= state then return end
			if which == 1 then
				if pulse1Done then return end
				pulse1Done = true
			else
				if pulse2Done then return end
				pulse2Done = true
			end
			if not model.Parent or (hum and hum.Health <= 0) then return end
			local cf = root.CFrame
			for _, t in getTargets(isInRun) do
				local localPos = cf:PointToObjectSpace(t.Root.Position)
				if localPos.Z <= 0 and localPos.Z >= -cfg.BeamLength
					and math.abs(localPos.X) <= cfg.BeamHalfWidth
					and math.abs(localPos.Y) <= 8.5 then
					applyDamageToTarget(t, cfg.DamagePerPulse)
				end
			end
		end

		local track, anim, needsClientPreview = loadAttackTrack(model, key)
		if track and anim then
			state.Track = track
			state.Anim = anim
			state.UsedStudioPreview = needsClientPreview
			if needsClientPreview and RunService:IsStudio() then
				model:SetAttribute("VettoStudioAnim", key)
				model:SetAttribute("VettoStudioAnimSeq", state.Token)
			end
			table.insert(state.Connections, track:GetMarkerReachedSignal("ThirdEyeOpen"):Connect(triggerRegen))
			table.insert(state.Connections, track:GetMarkerReachedSignal("BeamUnleash"):Connect(function() triggerPulse(1) end))
			table.insert(state.Connections, track:GetMarkerReachedSignal("BlastPulse"):Connect(function() triggerPulse(2) end))
			table.insert(state.Connections, track.Stopped:Connect(function()
				finishAttack(model, state)
			end))
			track:Play(0.1)
			-- Respaldo por si algún marker no disparara en un entorno específico
			task.delay(cfg.ThirdEyeTime + 0.15, triggerRegen)
			task.delay(cfg.BeamTime + 0.15, function() triggerPulse(1) end)
			task.delay(cfg.PulseTime + 0.15, function() triggerPulse(2) end)
			task.delay(cfg.TotalDuration + 0.35, function()
				finishAttack(model, state)
			end)
		else
			task.delay(cfg.ThirdEyeTime, triggerRegen)
			task.delay(cfg.BeamTime, function() triggerPulse(1) end)
			task.delay(cfg.PulseTime, function() triggerPulse(2) end)
			task.delay(cfg.TotalDuration, function()
				finishAttack(model, state)
			end)
		end
		return true
	end

	return false
end

return VettoCombatService
