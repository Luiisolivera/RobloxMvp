--!strict
local Debris = game:GetService("Debris")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")

local motions = require(ReplicatedStorage.Shared.Configs.MinibossBaseMotionConfig)

-- Los 3 ataques firma van primero para que se vean inmediatamente en la Galería.
local order = {
	"Attack_BeastMagic", "Attack_CurseGrip", "Attack_MythicalBeast",
	"Idle_Combat", "Walk_Stalk", "Run_Predator", "Strafe_Left", "Strafe_Right",
	"Dash_Burst", "Backstep_Evade", "Turn_Left", "Turn_Right", "Hit_PoiseFlinch",
	"Stagger_Knee", "Roar_Enrage", "Death_Collapse",
}

local registeredPreviewIds: { [string]: string } = {}
local Playback = {}

local function getClipDef(name: string)
	if motions.AttackLibrary and motions.AttackLibrary[name] then
		return motions.AttackLibrary[name], true
	end
	return motions.BaseLibrary[name], false
end

local function getAnimationId(name: string, isAttack: boolean): string
	if isAttack then
		local published = motions.Characters.Vetto.SignatureAttacks[name]
		if published and published ~= "" then
			return published
		end
		-- En Studio usamos RegisterKeyframeSequence mientras se publican los IDs permanentes.
		if RunService:IsStudio() then
			if registeredPreviewIds[name] then
				return registeredPreviewIds[name]
			end
			local kfsFolder = ServerStorage:FindFirstChild("VettoAttackKeyframes")
			local kfs = kfsFolder and kfsFolder:FindFirstChild(name)
			if kfs and kfs:IsA("KeyframeSequence") then
				local ok, tempId = pcall(function()
					return KeyframeSequenceProvider:RegisterKeyframeSequence(kfs)
				end)
				if ok and typeof(tempId) == "string" and tempId ~= "" then
					registeredPreviewIds[name] = tempId
					return tempId
				end
			end
		end
		return ""
	end
	return motions.Characters.Vetto.AnimationIds[name] or ""
end

local function playGalleryVfx(model: Model, attackName: string)
	local vfxRoot = ReplicatedStorage:FindFirstChild("VFX")
	local vettoFolder = vfxRoot and vfxRoot:FindFirstChild("Vetto")
	if not vettoFolder then return nil end
	local tplName = "Vetto_" .. string.sub(attackName, 8)
	local tpl = vettoFolder:FindFirstChild(tplName)
	if not tpl or not tpl:IsA("Model") then return nil end

	local clone = tpl:Clone()
	local body = model:FindFirstChild("VettoBody") or model.PrimaryPart
	local cf: CFrame
	if body and body:IsA("BasePart") then
		cf = body.CFrame
	else
		local bbCf = model:GetBoundingBox()
		cf = CFrame.new(bbCf.Position)
	end
	local _, bbSize = model:GetBoundingBox()
	local scaleRatio = math.clamp(bbSize.Y / 10, 0.35, 2.0)
	if math.abs(scaleRatio - 1) > 0.05 then
		clone:ScaleTo(scaleRatio)
	end
	clone:PivotTo(cf)
	clone.Parent = model.Parent or workspace

	local root = clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
	local effectDur = if root then ((root:GetAttribute("EffectDuration") :: number?) or 2.5) else 2.5

	for _, desc in clone:GetDescendants() do
		local delayS = (desc:GetAttribute("EmitDelay") :: number?) or 0
		local durS = (desc:GetAttribute("EmitDuration") :: number?) or 0
		if desc:IsA("ParticleEmitter") then
			local count = (desc:GetAttribute("EmitCount") :: number?) or 0
			task.delay(delayS, function()
				if not desc.Parent then return end
				if count > 0 then desc:Emit(math.min(500, count)) end
				if durS > 0 then
					desc.Enabled = true
					task.delay(durS, function()
						if desc.Parent then desc.Enabled = false end
					end)
				end
			end)
		elseif desc:IsA("Beam") then
			task.delay(delayS, function()
				if not desc.Parent then return end
				desc.Enabled = true
				if durS > 0 then
					task.delay(durS, function()
						if desc.Parent then desc.Enabled = false end
					end)
				end
			end)
		elseif desc:IsA("PointLight") then
			local baseBrightness = (desc:GetAttribute("BaseBrightness") :: number?) or desc.Brightness
			task.delay(delayS, function()
				if not desc.Parent then return end
				desc.Brightness = baseBrightness
				desc.Enabled = true
				if durS > 0 then
					local tw = TweenService:Create(desc, TweenInfo.new(durS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 })
					tw:Play()
					tw.Completed:Connect(function()
						if desc.Parent then desc.Enabled = false end
					end)
				end
			end)
		end
	end

	Debris:AddItem(clone, effectDur + 1.0)
	return clone
end

function Playback.Start(model: Model, changed: (string) -> ())
	local controller = model:FindFirstChildOfClass("AnimationController")
	if not controller then
		controller = Instance.new("AnimationController")
		controller.Parent = model
	end
	local animator = controller:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = controller
	end
	local index = 1
	local generation = 0
	local alive = true
	local track: AnimationTrack? = nil
	local animation: Animation? = nil
	local activeVfx: Model? = nil

	local function stop()
		if track then track:Stop(0.15); track:Destroy(); track = nil end
		if animation then animation:Destroy(); animation = nil end
		if activeVfx then activeVfx:Destroy(); activeVfx = nil end
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local abilityRemote = remotes and remotes:FindFirstChild("AbilityEffect") :: RemoteEvent?
		if abilityRemote then
			abilityRemote:FireAllClients("VettoAttackCancel", { Model = model })
		end
		model:SetAttribute("VettoStudioAnim", "")
	end

	local function play()
		if not alive then return end
		generation += 1
		local current = generation
		stop()
		local name = order[index]
		local def, isAttack = getClipDef(name)
		if not def then return end
		local published = if isAttack then (motions.Characters.Vetto.SignatureAttacks[name] or "") else (motions.Characters.Vetto.AnimationIds[name] or "")
		changed(name)

		local body = model:FindFirstChild("VettoBody") or model.PrimaryPart
		local cf: CFrame
		if body and body:IsA("BasePart") then
			cf = body.CFrame
		else
			local bbCf = model:GetBoundingBox()
			cf = CFrame.new(bbCf.Position)
		end
		local _, bbSize = model:GetBoundingBox()
		local scaleRatio = math.clamp(bbSize.Y / 10, 0.35, 2.0)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local abilityRemote = remotes and remotes:FindFirstChild("AbilityEffect") :: RemoteEvent?

		-- Para Attack_BeastMagic (Garra de Oso), los VFX de impacto se disparan SOLO en el marcador Golpe
		if isAttack and name ~= "Attack_BeastMagic" then
			if abilityRemote then
				abilityRemote:FireAllClients("VettoGalleryVFX", {
					AttackName = name,
					CFrame = cf,
					Scale = scaleRatio,
				})
			else
				activeVfx = playGalleryVfx(model, name)
			end
		end

		if published ~= "" then
			model:SetAttribute("VettoStudioAnim", "")
			animation = Instance.new("Animation")
			animation.AnimationId = published
			local ok, result = pcall(function() return animator:LoadAnimation(animation :: Animation) end)
			if ok then
				track = result
				track.Priority = def.Priority
				track.Looped = def.Looped
				if name == "Attack_BeastMagic" then
					if abilityRemote then
						abilityRemote:FireAllClients("VettoBeastMagicStart", { Model = model, CFrame = cf, Scale = scaleRatio })
					end
					track:GetMarkerReachedSignal("Golpe"):Connect(function()
						if alive and generation == current and abilityRemote then
							abilityRemote:FireAllClients("VettoBeastMagicGolpe", { Model = model, CFrame = cf, Scale = scaleRatio })
						end
					end)
				end
				track:Play(0.15)
			else
				warn("[Galería Vetto] No se pudo cargar " .. name .. ": " .. tostring(result))
			end
		elseif isAttack and RunService:IsStudio() then
			-- En Studio Play Solo, el Cliente registra el KeyframeSequence y dispara los VFX exactos en Golpe.
			model:SetAttribute("VettoStudioAnim", name)
			model:SetAttribute("VettoStudioAnimSeq", current)
		else
			local id = getAnimationId(name, isAttack)
			if id ~= "" then
				animation = Instance.new("Animation")
				animation.AnimationId = id
				local ok, result = pcall(function() return animator:LoadAnimation(animation :: Animation) end)
				if ok then
					track = result
					track.Priority = def.Priority
					track.Looped = def.Looped
					if name == "Attack_BeastMagic" then
						if abilityRemote then
							abilityRemote:FireAllClients("VettoBeastMagicStart", { Model = model, CFrame = cf, Scale = scaleRatio })
						end
						track:GetMarkerReachedSignal("Golpe"):Connect(function()
							if alive and generation == current and abilityRemote then
								abilityRemote:FireAllClients("VettoBeastMagicGolpe", { Model = model, CFrame = cf, Scale = scaleRatio })
							end
						end)
					end
					track:Play(0.15)
				else
					warn("[Galería Vetto] No se pudo cargar " .. name .. ": " .. tostring(result))
				end
			else
				warn("[Galería Vetto] Falta AnimationId: " .. name)
			end
		end

		local duration = if def.Looped then math.max(4, def.DurationSeconds * 2) else def.DurationSeconds + 1.2
		task.delay(duration, function()
			if alive and generation == current and model.Parent then
				index = index % #order + 1
				play()
			end
		end)
	end

	play()
	return {
		Next = function() index = index % #order + 1; play() end,
		Previous = function() index = (index - 2) % #order + 1; play() end,
		Destroy = function() alive = false; generation += 1; stop() end,
	}
end

return Playback
