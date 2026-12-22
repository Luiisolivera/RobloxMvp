--!strict
-- Efectos visuales (VFX) de los 3 ataques firma de Vetto en cliente:
-- - Attack_BeastMagic (Garra de Oso):
--     * Start: chispas en ambos puños y aura de llama marrón creciendo en el brazo derecho (cuadros 1-3)
--     * Golpe: estallido de llama marrón + tres marcas de garra paralelas marrón/dorado + chispas (cuadros 5-8)
--     * Cancel: corta y limpia de inmediato el aura si Vetto recibe un golpe fuerte o muere
-- - Attack_CurseGrip (aura maldita en manos + sello oscuro de maldición)
-- - Attack_MythicalBeast (tercer ojo + aura demoníaca + 2 círculos de runas + ráfagas)

local Debris = game:GetService("Debris")
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local VettoVFX = {}

type WindupEntry = {
	Model: Model,
	Clone: Model,
	Conn: RBXScriptConnection?,
	StartTime: number,
}

local activeWindups: { [Instance]: WindupEntry } = setmetatable({}, { __mode = "k" }) :: any

-- Efectos locales para lugares que aún no contienen las plantillas de Vetto.
local function makeFallbackEffect(name: string, windup: boolean): Model
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.1, 0.1, 0.1)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Parent = model
	model.PrimaryPart = root
	root:SetAttribute("EffectDuration", 1)
	local curse = string.find(name, "Curse", 1, true) ~= nil
	local mythical = string.find(name, "Mythical", 1, true) ~= nil
	local hot = if curse then Color3.fromRGB(185, 77, 255) elseif mythical then Color3.fromRGB(255, 70, 50) else Color3.fromRGB(255, 174, 66)
	local dark = if curse then Color3.fromRGB(58, 15, 88) else Color3.fromRGB(99, 37, 12)
	local function attach(label: string, position: Vector3): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = label
		attachment.Position = position
		attachment.Parent = root
		return attachment
	end
	local function particles(attachment: Attachment, smoke: boolean)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = if smoke then "ArmFlameSmoke" else "ArmFlameSparks"
		emitter.Texture = if smoke then "rbxasset://textures/particles/smoke_main.dds" else "rbxasset://textures/particles/sparkles_main.dds"
		emitter.Color = ColorSequence.new(if smoke then dark else hot)
		emitter.LightEmission = if smoke then 0.1 else 0.85
		emitter.LightInfluence = if smoke then 1 else 0
		emitter.Lifetime = NumberRange.new(0.25, if smoke then 0.7 else 0.48)
		emitter.Speed = NumberRange.new(if windup then 0.4 else 5, if windup then 2 else 13)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, if smoke then 0.8 else 0.4), NumberSequenceKeypoint.new(1, 0) })
		emitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.12), NumberSequenceKeypoint.new(1, 1) })
		emitter.Rate = if smoke then 18 else 35
		emitter.Enabled = false
		emitter.Parent = attachment
		if not windup then
			task.defer(function()
				if emitter.Parent then emitter:Emit(if smoke then 12 else 28) end
			end)
		end
	end
	if windup then
		for _, label in { "RightArmAnchor", "LeftFistAnchor" } do
			local attachment = attach(label, Vector3.zero)
			particles(attachment, true)
			particles(attachment, false)
		end
	else
		local center = attach("Impact", Vector3.new(0, 0, -2))
		particles(center, true)
		particles(center, false)
		-- Trazos curvos de energía para señalar el golpe.
		for i = 0, 2 do
			local x = (i - 1) * 0.65
			local a = attach("SlashStart", Vector3.new(x - 1, -1, -2))
			local b = attach("SlashEnd", Vector3.new(x + 1, 1.5, -3))
			local beam = Instance.new("Beam")
			beam.Attachment0 = a
			beam.Attachment1 = b
			beam.FaceCamera = true
			beam.CurveSize0 = 1.3
			beam.CurveSize1 = -0.8
			beam.Width0 = 0.22
			beam.Width1 = 0.04
			beam.Color = ColorSequence.new(hot, dark)
			beam.LightEmission = 0.9
			beam.Parent = root
			task.delay(0.22, function()
				if beam.Parent then beam.Enabled = false end
			end)
		end
	end
	return model
end

local function getTemplateByExactName(exactName: string): Model?
	local vfxFolder = ReplicatedStorage:FindFirstChild("VFX")
	local vettoFolder = vfxFolder and vfxFolder:FindFirstChild("Vetto")
	if not vettoFolder then return nil end
	local tpl = vettoFolder:FindFirstChild(exactName)
	return if tpl and tpl:IsA("Model") then tpl else nil
end

local function getTemplate(attackName: string): Model?
	local mapName = if string.sub(attackName, 1, 7) == "Attack_"
		then "Vetto_" .. string.sub(attackName, 8)
		else attackName
	return getTemplateByExactName(mapName)
end

local function shakeCamera(magnitude: number, roughness: number, fadeIn: number, fadeOut: number)
	local thirdParty = ReplicatedStorage:FindFirstChild("ThirdParty")
	local shakerMod = thirdParty and thirdParty:FindFirstChild("CameraShaker")
	if not shakerMod then return end
	local camera = workspace.CurrentCamera
	if not camera then return end
	local ok, CameraShaker = pcall(require, shakerMod)
	if not ok or type(CameraShaker) ~= "table" then return end
	local shaker = CameraShaker.new(Enum.RenderPriority.Camera.Value, function(shakeCf)
		camera.CFrame = camera.CFrame * shakeCf
	end)
	shaker:Start()
	shaker:ShakeOnce(magnitude, roughness, fadeIn, fadeOut)
	task.delay(fadeIn + fadeOut + 0.15, function()
		shaker:Stop()
	end)
end

local function findBone(model: Model, boneName: string): Bone?
	for _, desc in model:GetDescendants() do
		if desc:IsA("Bone") and desc.Name == boneName then
			return desc
		end
	end
	return nil
end

local function getModelBaseCFrame(model: Model): CFrame
	local body = model:FindFirstChild("VettoBody") or model.PrimaryPart or model:FindFirstChild("HumanoidRootPart")
	if body and body:IsA("BasePart") then
		return body.CFrame
	end
	local bbCf = model:GetBoundingBox()
	return CFrame.new(bbCf.Position)
end

local function getModelScale(model: Model): number
	local _, bbSize = model:GetBoundingBox()
	return math.clamp(bbSize.Y / 10, 0.35, 2.0)
end

local function stopWindup(key: Instance?, immediate: boolean?)
	if not key then return end
	local entry = activeWindups[key]
	if not entry then return end
	activeWindups[key] = nil
	if entry.Conn then
		entry.Conn:Disconnect()
		entry.Conn = nil
	end
	local clone = entry.Clone
	if clone and clone.Parent then
		for _, desc in clone:GetDescendants() do
			if desc:IsA("ParticleEmitter") then
				desc.Enabled = false
				if immediate then
					desc:Clear()
				end
			elseif desc:IsA("PointLight") then
				desc.Enabled = false
			end
		end
		if immediate then
			clone:Destroy()
		else
			Debris:AddItem(clone, 0.65)
		end
	end
end

-- Inicia las chispas y el aura de llama marrón creciendo en el brazo derecho (cuadros 1-3)
local function startBeastWindup(sourceModel: Model?, originCF: CFrame, scale: number?)
	local key: Instance = if sourceModel then sourceModel else ReplicatedStorage
	stopWindup(key, true)

	local template = getTemplateByExactName("Vetto_BeastMagic_Windup")
	local clone = if template then template:Clone() else makeFallbackEffect("VettoBeastWindup", true)
	local root = clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
	if not root then
		clone:Destroy()
		return
	end
	local s = scale or (if sourceModel then getModelScale(sourceModel) else 1)
	if math.abs(s - 1) > 0.05 then
		clone:ScaleTo(s)
	end
	clone:PivotTo(originCF)
	clone.Parent = workspace:FindFirstChild("ClientVFX") or workspace

	local rightAttach = root:FindFirstChild("RightArmAnchor") :: Attachment?
	local leftAttach = root:FindFirstChild("LeftFistAnchor") :: Attachment?
	local rightBone = if sourceModel then findBone(sourceModel, "Hand.R") else nil
	local leftBone = if sourceModel then findBone(sourceModel, "Hand.L") else nil

	local entry: WindupEntry = {
		Model = sourceModel or clone,
		Clone = clone,
		Conn = nil,
		StartTime = os.clock(),
	}
	activeWindups[key] = entry

	-- Escalado progresivo: cuadro 1 chispas -> cuadro 2 llama nace -> cuadro 3 llama cubre todo el brazo
	local flameRates: { { E: ParticleEmitter, BaseRate: number } } = {}
	for _, desc in clone:GetDescendants() do
		if desc:IsA("ParticleEmitter") then
			local baseRate = desc.Rate
			table.insert(flameRates, { E = desc, BaseRate = baseRate })
			local delayS = (desc:GetAttribute("EmitDelay") :: number?) or 0
			task.delay(delayS, function()
				if activeWindups[key] == entry and desc.Parent then
					desc.Enabled = true
				end
			end)
		elseif desc:IsA("PointLight") then
			desc.Enabled = true
		end
	end

	entry.Conn = RunService.RenderStepped:Connect(function()
		if activeWindups[key] ~= entry or not clone.Parent then
			stopWindup(key, true)
			return
		end
		if sourceModel and not sourceModel.Parent then
			stopWindup(key, true)
			return
		end
		local baseCF = if sourceModel then getModelBaseCFrame(sourceModel) else originCF
		root.CFrame = baseCF
		if rightAttach then
			if rightBone then
				rightAttach.WorldPosition = rightBone.TransformedWorldCFrame.Position
			end
		end
		if leftAttach then
			if leftBone then
				leftAttach.WorldPosition = leftBone.TransformedWorldCFrame.Position
			end
		end
		local elapsed = os.clock() - entry.StartTime
		-- Intensidad de llama marrón creciente de 0.35 (cuadro 1) a 1.35 (cuadro 3)
		local grow = math.clamp(0.35 + elapsed * 1.15, 0.35, 1.35)
		for _, item in flameRates do
			if item.E.Parent then
				if string.find(item.E.Name, "ArmFlame", 1, true) then
					item.E.Rate = item.BaseRate * grow
				end
			end
		end
	end)

	-- Seguro de limpieza automática por si no llega el evento Golpe ni Cancel
	task.delay(1.8, function()
		if activeWindups[key] == entry then
			stopWindup(key, false)
		end
	end)
end

-- Reproduce una plantilla de ReplicatedStorage.VFX.Vetto con atributos EmitDelay/EmitDuration/EmitCount.
function VettoVFX.PlayTemplate(templateName: string, originCF: CFrame, parent: Instance?, scale: number?): Model?
	local template = getTemplate(templateName)
	if not template then
		local clone = makeFallbackEffect(templateName, false)
		if scale and math.abs(scale - 1) > 0.05 then clone:ScaleTo(scale) end
		clone:PivotTo(originCF)
		clone.Parent = parent or workspace:FindFirstChild("ClientVFX") or workspace
		Debris:AddItem(clone, 1.5)
		return clone
	end
	local clone = template:Clone()
	local root = clone.PrimaryPart or clone:FindFirstChildWhichIsA("BasePart")
	if not root then
		clone:Destroy()
		return nil
	end
	if scale and math.abs(scale - 1) > 0.05 then
		clone:ScaleTo(scale)
	end
	clone:PivotTo(originCF)
	clone.Parent = parent or workspace:FindFirstChild("ClientVFX") or workspace

	local effectDuration = (root:GetAttribute("EffectDuration") :: number?) or 2.4

	for _, desc in clone:GetDescendants() do
		local delayS = (desc:GetAttribute("EmitDelay") :: number?) or 0
		local durS = (desc:GetAttribute("EmitDuration") :: number?) or 0
		if desc:IsA("ParticleEmitter") then
			local count = (desc:GetAttribute("EmitCount") :: number?) or 0
			task.delay(delayS, function()
				if not desc.Parent then return end
				if count > 0 then
					desc:Emit(math.min(500, count))
				end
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

	Debris:AddItem(clone, effectDuration + 1.5)
	return clone
end

function VettoVFX.PlayEffect(effectName: string, payload: { [string]: any })
	local sourceModel = if typeof(payload.Model) == "Instance" and payload.Model:IsA("Model")
		then payload.Model
		else nil
	local cf: CFrame = if typeof(payload.CFrame) == "CFrame"
		then payload.CFrame
		elseif typeof(payload.Position) == "Vector3" then CFrame.new(payload.Position)
		elseif sourceModel then getModelBaseCFrame(sourceModel)
		else CFrame.identity
	local scale = if typeof(payload.Scale) == "number"
		then payload.Scale
		elseif sourceModel then getModelScale(sourceModel)
		else nil

	if effectName == "VettoBeastMagicStart" then
		startBeastWindup(sourceModel, cf, scale)
	elseif effectName == "VettoBeastMagicGolpe" then
		stopWindup(sourceModel or ReplicatedStorage, false)
		VettoVFX.PlayTemplate("Attack_BeastMagic", cf, nil, scale)
		shakeCamera(2.6, 8.5, 0.04, 0.34)
	elseif effectName == "VettoAttackCancel" then
		stopWindup(sourceModel or ReplicatedStorage, true)
	elseif effectName == "VettoEnrage" then
		-- Pulso de aura bestial/rugido al entrar o pasar a Fase 2
		VettoVFX.PlayTemplate("Attack_BeastMagic", cf, nil, scale)
		shakeCamera(4.0, 11, 0.08, 0.55)
	elseif effectName == "VettoBeastMagic" then
		-- Compatibilidad: inicia carga y dispara zarpazo en el cuadro exacto del evento Golpe
		startBeastWindup(sourceModel, cf, scale)
		task.delay(31 / 30, function()
			stopWindup(sourceModel or ReplicatedStorage, false)
			VettoVFX.PlayTemplate("Attack_BeastMagic", cf, nil, scale)
			shakeCamera(2.6, 8.5, 0.04, 0.34)
		end)
	elseif effectName == "VettoCurseGrip" then
		VettoVFX.PlayTemplate("Attack_CurseGrip", cf, nil, scale)
		task.delay(0.73, function()
			shakeCamera(3.1, 10, 0.04, 0.42)
		end)
	elseif effectName == "VettoMythicalBeast" then
		VettoVFX.PlayTemplate("Attack_MythicalBeast", cf, nil, scale)
		task.delay(1.23, function()
			shakeCamera(4.2, 12, 0.08, 0.72)
		end)
	elseif effectName == "VettoGalleryVFX" then
		local attackName = if typeof(payload.AttackName) == "string" then payload.AttackName else ""
		if attackName == "Attack_BeastMagic" then
			startBeastWindup(sourceModel, cf, scale)
		elseif attackName ~= "" then
			VettoVFX.PlayTemplate(attackName, cf, nil, scale)
		end
	end
end

-- Vista previa local en Studio: RegisterKeyframeSequence genera un ID local al DataModel,
-- por lo que el Cliente debe registrar y reproducir la secuencia en ReplicatedStorage.VettoAttackKeyframes.
if RunService:IsStudio() and RunService:IsClient() then
	local registeredClientIds: { [string]: string } = {}
	local activeTracks: { [Model]: { Track: AnimationTrack, Anim: Animation, Conns: { RBXScriptConnection } } } = {}
	local watchedModels: { [Model]: boolean } = {}

	local function stopPreview(model: Model)
		stopWindup(model, true)
		local prev = activeTracks[model]
		if prev then
			for _, c in prev.Conns do
				pcall(function() c:Disconnect() end)
			end
			pcall(function() prev.Track:Stop(0.12) end)
			pcall(function() prev.Track:Destroy() end)
			pcall(function() prev.Anim:Destroy() end)
			activeTracks[model] = nil
		end
	end

	local function applyStudioAnim(model: Model)
		local animName = model:GetAttribute("VettoStudioAnim")
		if typeof(animName) ~= "string" or animName == "" then
			stopPreview(model)
			return
		end
		local kfsFolder = ReplicatedStorage:FindFirstChild("VettoAttackKeyframes")
		local kfs = kfsFolder and kfsFolder:FindFirstChild(animName)
		if not kfs or not kfs:IsA("KeyframeSequence") then
			warn("[VettoVFX] Falta KeyframeSequence en ReplicatedStorage.VettoAttackKeyframes: " .. animName)
			return
		end
		local tempId = registeredClientIds[animName]
		if not tempId then
			local ok, id = pcall(function()
				return KeyframeSequenceProvider:RegisterKeyframeSequence(kfs)
			end)
			if not ok or typeof(id) ~= "string" or id == "" then
				warn("[VettoVFX] Error registrando KeyframeSequence en cliente: " .. tostring(id))
				return
			end
			tempId = id
			registeredClientIds[animName] = id
		end
		local controller = model:FindFirstChildOfClass("Humanoid") or model:FindFirstChildOfClass("AnimationController")
		if not controller then
			controller = Instance.new("AnimationController")
			controller.Parent = model
		end
		local animator = controller:FindFirstChildOfClass("Animator")
		if not animator then
			animator = Instance.new("Animator")
			animator.Parent = controller
		end
		stopPreview(model)
		local anim = Instance.new("Animation")
		anim.AnimationId = tempId
		local okLoad, track = pcall(function()
			return (animator :: Animator):LoadAnimation(anim)
		end)
		if not okLoad or not track then
			anim:Destroy()
			warn("[VettoVFX] Error cargando anim en cliente: " .. tostring(track))
			return
		end
		local conns: { RBXScriptConnection } = {}
		local managedByCombat = model:GetAttribute("VettoCombatManaged") == true
		if animName == "Attack_BeastMagic" and not managedByCombat then
			local baseCF = getModelBaseCFrame(model)
			local s = getModelScale(model)
			startBeastWindup(model, baseCF, s)
			-- Sincroniza la llama marrón y las tres marcas de garra EXACTAMENTE con el evento Golpe
			table.insert(conns, track:GetMarkerReachedSignal("Golpe"):Connect(function()
				if not model.Parent then return end
				stopWindup(model, false)
				VettoVFX.PlayTemplate("Attack_BeastMagic", getModelBaseCFrame(model), nil, getModelScale(model))
			end))
			table.insert(conns, track.Stopped:Connect(function()
				stopWindup(model, false)
			end))
		end
		track.Priority = kfs.Priority
		track.Looped = kfs.Loop
		track:Play(0.12)
		activeTracks[model] = { Track = track, Anim = anim, Conns = conns }
	end

	local function watchModel(inst: Instance)
		if not inst:IsA("Model") or watchedModels[inst] then return end
		if inst:GetAttribute("VettoStudioAnimSeq") == nil
			and inst:GetAttribute("VettoStudioAnim") == nil
			and inst:GetAttribute("VettoCombatManaged") ~= true then
			return
		end
		watchedModels[inst] = true
		inst:GetAttributeChangedSignal("VettoStudioAnimSeq"):Connect(function()
			applyStudioAnim(inst)
		end)
		inst:GetAttributeChangedSignal("VettoStudioAnim"):Connect(function()
			local v = inst:GetAttribute("VettoStudioAnim")
			if typeof(v) ~= "string" or v == "" then
				stopPreview(inst)
			end
		end)
		inst.AncestryChanged:Connect(function()
			if not inst:IsDescendantOf(game) then
				stopPreview(inst)
				watchedModels[inst] = nil
			end
		end)
		applyStudioAnim(inst)
	end

	for _, d in workspace:GetDescendants() do
		watchModel(d)
	end
	workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			task.defer(function()
				if d.Parent then watchModel(d) end
			end)
		end
	end)
end

return VettoVFX
