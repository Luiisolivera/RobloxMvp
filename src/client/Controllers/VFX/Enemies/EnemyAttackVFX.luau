--!strict
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KabutoVFX = require(script.Parent:WaitForChild("KabutoVFX"))
local EsoVFX = require(script.Parent:WaitForChild("EsoVFX"))
local KechizuVFX = require(script.Parent:WaitForChild("KechizuVFX"))
local ChosoVFX = require(script.Parent:WaitForChild("ChosoVFX"))
local ObitoVFX = require(script.Parent:WaitForChild("ObitoVFX"))
local HornedFighterVFX = require(script.Parent:WaitForChild("HornedFighterVFX"))
local ZabuzaVFX = require(script.Parent:WaitForChild("ZabuzaVFX"))
local ZabuzaConfig = require(ReplicatedStorage.Shared.Configs.ZabuzaConfig)
local KimimaroVFX = require(script.Parent:WaitForChild("KimimaroVFX"))
local KimimaroConfig = require(ReplicatedStorage.Shared.Configs.KimimaroConfig)
local primitives = require(script.Parent.Parent.VFXPrimitives)
local profiles = require(ReplicatedStorage.Shared.Configs.EnemyAttackVFXConfig)
type Profile = profiles.Profile
type Path = (number) -> Vector3

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local UP = Vector3.yAxis

local EnemyAttackVFX = {}

local function anchor(parent: Instance, position: Vector3): Part
	local part = Instance.new("Part")
	part.Name = "VFXAnchor"
	part.Size = Vector3.one * 0.1
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = position
	part.Parent = parent
	return part
end

local function fade(after: number): NumberSequence
	return NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(after, 0.18),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local function particles(
	part: Part, name: string, texture: string, color: ColorSequence, count: number,
	size: NumberSequence, speed: NumberRange, lifetime: NumberRange, glow: number
)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	emitter.Color = color
	emitter.Size = size
	emitter.Speed = speed
	emitter.Lifetime = lifetime
	emitter.Rate = 0
	emitter.SpreadAngle = Vector2.new(165, 165)
	emitter.Rotation = NumberRange.new(-180, 180)
	emitter.RotSpeed = NumberRange.new(-95, 95)
	emitter.Transparency = fade(0.19)
	emitter.Drag = 4
	emitter.LightEmission = glow
	emitter.LightInfluence = if glow > 0 then 0 else 0.85
	emitter:SetAttribute("EmitCount", count)
	emitter.Parent = part
	emitter:Emit(count)
end

local function charge(parent: Instance, at: Vector3, profile: Profile)
	local part = anchor(parent, at)
	particles(part, "Anticipation", SPARK, ColorSequence.new(profile.Accent, profile.Primary), 9,
		NumberSequence.new(0.24 * profile.Size, 0), NumberRange.new(3, 7), NumberRange.new(0.22, 0.33), 0.7)
end

local function impact(parent: Instance, at: Vector3, profile: Profile, size: number)
	local part = anchor(parent, at)
	local hot = ColorSequence.new(profile.Accent, profile.Primary)
	particles(part, "Flash", SPARK, hot, 1, NumberSequence.new(1.8 * size, 0),
		NumberRange.new(0), NumberRange.new(0.17), 0.85)
	particles(part, "Fragments", SPARK, hot, 12, NumberSequence.new(0.36 * size, 0.05),
		NumberRange.new(8 * size, 20 * size), NumberRange.new(0.23, 0.49), 0.42)
	local smoke = profile.Primary:Lerp(Color3.fromRGB(25, 21, 29), 0.66)
	particles(part, "Body", if profile.Fire then FIRE else SMOKE, ColorSequence.new(profile.Primary, smoke),
		if size >= 1 then 8 else 4, NumberSequence.new(0.45 * size, 2.4 * size),
		NumberRange.new(2.5, 7), NumberRange.new(0.34, 0.65), if profile.Fire then 0.32 else 0)
end

local function ribbon(
	parent: Instance, profile: Profile, width: number, widthAxis: Vector3,
	duration: number, lifetime: number, path: Path, finish: (() -> ())?
)
	local part = anchor(parent, path(0))
	local function trail(name: string, half: number, color: ColorSequence, opacity: NumberSequence, glow: number)
		local a = Instance.new("Attachment")
		a.Position = widthAxis * -half
		a.Parent = part
		local b = Instance.new("Attachment")
		b.Position = widthAxis * half
		b.Parent = part
		local layer = Instance.new("Trail")
		layer.Name = name
		layer.Attachment0 = a
		layer.Attachment1 = b
		layer.FaceCamera = true
		layer.MinLength = 0.025
		layer.Lifetime = lifetime
		layer.WidthScale = NumberSequence.new(1, 0)
		layer.Transparency = opacity
		layer.Color = color
		layer.LightEmission = glow
		layer.Parent = part
		return layer
	end
	local shade = profile.Primary:Lerp(Color3.fromRGB(20, 15, 28), 0.53)
	local outer = trail("Edge", width * 0.5, ColorSequence.new(profile.Primary, shade), fade(0.28), 0.1)
	local inner = trail("Core", width * 0.23, ColorSequence.new(profile.Accent, profile.Primary), fade(0.12), 0.7)
	local elapsed = 0
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function(dt)
		if not part.Parent or not parent.Parent then
			if connection then connection:Disconnect() end
			return
		end
		elapsed += dt
		part.Position = path(math.min(elapsed / duration, 1))
		if elapsed >= duration then
			if connection then connection:Disconnect() end
			outer.Enabled = false
			inner.Enabled = false
			if finish then finish() end
			Debris:AddItem(part, lifetime + 0.08)
		end
	end)
end

local function playPattern(parent: Instance, profile: Profile, pose: CFrame, target: Vector3, landed: boolean)
	local origin = pose.Position
	local right = pose.RightVector
	local forward = pose.LookVector
	local size = profile.Size
	if profile.Pattern == "Sweep" then
		local reach = math.clamp((target - origin).Magnitude, 4, 9)
		for i = 1, profile.Count do
			local offset = (i - (profile.Count + 1) * 0.5) * 0.74
			ribbon(parent, profile, size * 0.92, UP, 0.24 + i * 0.016, 0.27, function(t)
				local angle = (t - 0.5) * 2.48
				return origin + forward * (math.cos(angle) * (reach + offset * 0.65))
					+ right * (math.sin(angle) * reach) + UP * (offset + (0.5 - t) * 1.65)
			end, nil)
		end
		if landed then impact(parent, target, profile, size) end
	elseif profile.Pattern == "Pillars" or profile.Pattern == "Cage" then
		local cage = profile.Pattern == "Cage"
		for i = 1, profile.Count do
			local side = (i - (profile.Count + 1) * 0.5)
			local angle = i / profile.Count * math.pi * 2
			local offset = if cage then (right * math.cos(angle) + forward * math.sin(angle)) * (2.4 * size)
				else right * side * size * 1.12 + forward * math.abs(side) * 0.34
			local base = target - UP * 1.7 + offset
			task.delay((i - 1) * (if cage then 0.023 else 0.071), function()
				if not parent.Parent then return end
				impact(parent, base, profile, 0.53)
				ribbon(parent, profile, size * 0.84, right, 0.17, 0.38, function(t)
					return base + UP * (4.1 * size * t) - offset * (t * 0.48)
				end, nil)
			end)
		end
	elseif profile.Pattern == "Vortex" then
		for i = 1, profile.Count do
			local phase = i / profile.Count * math.pi * 2
			ribbon(parent, profile, size * 0.78, UP, 0.52, 0.34, function(t)
				local angle = t * math.pi * 4 + phase
				local radius = size * (if profile.Fire then 0.55 + t * 1.55 else 2.9 * (1 - t) + 0.18)
				local center = if profile.Fire then origin:Lerp(target, t) else target
				return center + right * math.cos(angle) * radius + UP * math.sin(angle) * radius
			end, if i == 1 then function()
				impact(parent, target, profile, size)
			end else nil)
		end
	elseif profile.Pattern == "Burst" then
		impact(parent, target, profile, size * 1.45)
		for i = 1, 5 do
			local angle = i / 5 * math.pi * 2
			local spread = right * math.cos(angle) + forward * math.sin(angle)
			ribbon(parent, profile, size * 0.75, right, 0.43, 0.35, function(t)
				return target + spread * (size * t * 3.6) + UP * (math.sin(t * math.pi * 0.82) * size * 4.6)
			end, nil)
		end
	else
		local threads = profile.Pattern == "Threads"
		local bombs = profile.Pattern == "Bombardment"
		for i = 1, profile.Count do
			local offset = i - (profile.Count + 1) * 0.5
			local from = origin + right * offset * (if threads then 0.22 else 0.61)
			local to = target + right * offset * (if threads then 0.38 else 0.64)
			local duration = if threads then 0.41 else 0.31 + i * 0.035
			task.delay((i - 1) * (if threads then 0.027 else 0.049), function()
				if not parent.Parent then return end
				ribbon(parent, profile, size * (if threads then 0.19 else 0.52), UP, duration, duration,
					function(t)
						local lift = if threads then math.sin(t * 12 + i) * math.sin(t * math.pi) * 0.7
							elseif bombs then math.sin(t * math.pi) * (2.9 + i * 0.38)
							else math.sin(t * math.pi) * (0.55 + math.abs(offset) * 0.28)
						return from:Lerp(to, t) + UP * lift
					end,
					if not threads or i == profile.Count then function()
						impact(parent, to, profile, size * (if profile.Count > 3 then 0.52 else 0.81))
					end else nil
				)
			end)
		end
	end
end

-- El remoto no garantiza orden ni entrega. Un cierre anterior al aviso
-- impide resucitar el proyectil y cada lanzamiento tiene su propia carpeta.
type DragonPayload = ZabuzaConfig.DragonPayload
local flights: {[number]: Folder} = {}
local closed: {[number]: boolean} = {}

local function closeFlight(key: number)
	if closed[key] then return end
	closed[key] = true
	local folder = flights[key]
	flights[key] = nil
	if folder then folder:Destroy() end
	task.delay(5.2, function() closed[key] = nil end)
end

local function trackFlight(path: DragonPayload, effect: Folder, caster: Model?)
	local key = path.AttackId
	flights[key] = effect
	local scope = primitives.CreateEffectScope(effect)
	scope:Add(function() flights[key] = nil end)
	local function cancel()
		closeFlight(key)
	end
	if caster then
		scope:Add(caster.Destroying:Connect(cancel))
		scope:Add(caster:GetAttributeChangedSignal("ZabuzaPhase2"):Connect(cancel))
		local hum = caster:FindFirstChildOfClass("Humanoid")
		if hum then scope:Add(hum.Died:Connect(cancel)) end
	end
	-- Si falta el paquete final, retirar el vuelo sin simular un impacto.
	local arrival = path.LaunchTime + (path.EndPosition - path.Origin).Magnitude / path.Speed
	scope:Delay(arrival - workspace:GetServerTimeNow(), function()
		flights[key] = nil
		effect:Destroy()
	end)
end

local activeKimimaroEffects: { [Model]: Folder } = setmetatable({}, { __mode = "k" })

local function clearKimimaroEffect(caster: Model?)
	if not caster then return end
	local existing = activeKimimaroEffects[caster]
	if existing then
		activeKimimaroEffects[caster] = nil
		existing:Destroy()
	end
end

-- Un ataque puede conservar zonas o balas después de liberar el movimiento.
-- Identificar también los subeventos evita repetirlos o cerrar el ataque siguiente.
type CastState = { Closed: boolean, Effects: {[string]: Folder} }
local casts: {[Model]: {[number]: CastState}} = setmetatable({}, { __mode = "k" })

local function closeCast(caster: Model, key: number, state: CastState)
	if state.Closed then return end
	state.Closed = true
	for _, effect in state.Effects do effect:Destroy() end
	table.clear(state.Effects)
	if caster:GetAttribute("KimimaroVisualId") == key then
		caster:SetAttribute("KimimaroCancelAt", os.clock())
	end
end

local function routeCast(caster: Model, event: string, data: KimimaroConfig.CastPayload): CastState?
	local key = data.AttackId
	local list = casts[caster]
	if not list then
		list = {}
		casts[caster] = list
	end
	local state = list[key]
	if not state then
		local entry: CastState = { Closed = false, Effects = {} }
		list[key] = entry
		state = entry
		-- Si se pierde el paquete de cancelación queda el atributo replicado.
		local function refresh()
			if caster:GetAttribute("KimimaroCancelledId") == key
				or (not data.Phase2 and caster:GetAttribute("KimimaroPhase2") == true)
				or not caster.Parent then
				closeCast(caster, key, entry)
			end
		end
		local cancel = caster:GetAttributeChangedSignal("KimimaroCancelledId"):Connect(refresh)
		local phase = caster:GetAttributeChangedSignal("KimimaroPhase2"):Connect(refresh)
		local removed = caster.AncestryChanged:Connect(refresh)
		local hum = caster:FindFirstChildOfClass("Humanoid")
		local died = if hum then hum.Died:Connect(function() closeCast(caster, key, entry) end) else nil
		if hum and hum.Health <= 0 then closeCast(caster, key, entry) end
		refresh()
		task.delay(10, function()
			cancel:Disconnect()
			phase:Disconnect()
			removed:Disconnect()
			if died then died:Disconnect() end
			list[key] = nil
		end)
	end
	if string.sub(event, -6) == "Cancel" then closeCast(caster, key, state) end
	if state.Closed or state.Effects[event .. tostring(data.Index or 0)] then return nil end
	local now = workspace:GetServerTimeNow()
	if data.At then
		local grace = if event == "TenFingerLock" then KimimaroConfig.TenFingerRange / KimimaroConfig.TenFingerBulletSpeed else 0
		if now >= data.At + grace then return nil end
	else
		local duration = if event == "BrackenDance" then KimimaroConfig.BrackenDanceDuration
			elseif event == "TenFingerBullets" then KimimaroConfig.TenFingerDuration
			elseif event == "CamelliaDance" then KimimaroConfig.CamelliaDuration
			else KimimaroConfig.AnimationDuration
		if key <= (caster:GetAttribute("KimimaroVisualId") or 0)
			or now - data.StartTime >= duration / data.Speed then return nil end
	end
	return state
end

function EnemyAttackVFX.Play(id: string, pose: CFrame, target: Vector3, landed: boolean, preview: boolean,
	fire: (boolean | string)?, caster: Model?, payload: DragonPayload?, cast: KimimaroConfig.CastPayload?)
	local state: CastState? = nil
	if id == "Kimimaro" then
		if cast then
			if not caster or type(fire) ~= "string" then return end
			state = routeCast(caster, fire, cast)
			if not state then return end
		elseif fire == "KimimaroDeath" then
			clearKimimaroEffect(caster)
			if caster and casts[caster] then
				for key, entry in casts[caster] do closeCast(caster, key, entry) end
			end
		elseif type(fire) == "string" and string.sub(fire, -6) == "Cancel" then
			clearKimimaroEffect(caster)
			return
		end
	end
	if id == "Zabuza" and payload then
		local key = payload.AttackId
		if closed[key] then return end
		if fire == "WaterDragonCancel" or fire == "WaterDragonImpact" then
			closeFlight(key)
			if fire == "WaterDragonCancel" then return end
			target = payload.EndPosition
		elseif fire == "WaterDragon" then
			local arrival = payload.LaunchTime + (payload.EndPosition - payload.Origin).Magnitude / payload.Speed
			if flights[key] or workspace:GetServerTimeNow() >= arrival then return end
		end
	end
	local profile = profiles[id]
	local camera = workspace.CurrentCamera
	if not profile or not camera then return end
	if (camera.CFrame.Position - pose.Position).Magnitude > 140
		and (not payload or (camera.CFrame.Position - payload.EndPosition).Magnitude > 140) then return end

	local effect = Instance.new("Folder")
	effect.Name = id .. "AttackVFX"
	effect.Parent = workspace
	local ttl = if id == "Zabuza" and fire == "KirigakureMist" then 7.5
		elseif id == "Zabuza" and fire == "WaterDragon" then 5.2
		elseif id == "Zabuza" and fire == "WaterPrison" then 4.6
		elseif id == "Zabuza" and (fire == "HeavySpinSlash" or fire == nil) then 4.2
		elseif id == "Zabuza" and fire == "WaterPrisonBreak" then 3.2
		elseif id == "Kimimaro" and (fire == "WillowDance" or fire == nil)
			then math.max(6.0, KimimaroConfig.AnimationDuration / math.max(0.25, KimimaroConfig.WillowDanceSpeed) + 1.5)
		elseif id == "Kimimaro" and fire == "CamelliaDance"
			then math.max(6.5, KimimaroConfig.CamelliaDuration / math.max(0.25, KimimaroConfig.CamelliaDanceSpeed) + 1.5)
		elseif id == "Kimimaro" and fire == "TenFingerBullets"
			then math.max(7.2, KimimaroConfig.TenFingerDuration / math.max(0.25, KimimaroConfig.TenFingerSpeed) + 1.8)
		elseif id == "Kimimaro" and fire == "BrackenDance"
			then math.max(8.5, KimimaroConfig.BrackenDanceDuration / math.max(0.25, KimimaroConfig.BrackenDanceSpeed) + 2.2)
		elseif id == "Kimimaro" and fire == "BrackenTargetZone"
			then 5.2
		else 2.65
	Debris:AddItem(effect, ttl)
	if id == "HornedFighter" then
		HornedFighterVFX.Play(effect, pose, target, landed, preview, fire, caster)
		return
	elseif id == "Choso" then
		ChosoVFX.Play(effect, pose, target, landed, preview, fire == true, caster)
		return
	elseif id == "Kechizu" then
		KechizuVFX.Play(effect, pose, target, landed, preview, fire == true, caster)
		return
	elseif id == "Eso" then
		EsoVFX.Play(effect, pose, target, landed, preview, caster)
		return
	elseif id == "Obito" then
		ObitoVFX.Play(effect, pose, target, landed, preview, fire == true, caster)
		return
	elseif id == "Kimimaro" then
		if state and cast and caster and type(fire) == "string" then
			state.Effects[fire .. tostring(cast.Index or 0)] = effect
			if not cast.Index then caster:SetAttribute("KimimaroVisualId", cast.AttackId) end
		elseif caster and fire ~= "BrackenTargetZone" and fire ~= "KimimaroDeath" then
			clearKimimaroEffect(caster)
			activeKimimaroEffects[caster] = effect
		end
		KimimaroVFX.Play(effect, pose, target, landed, preview, fire, caster, cast)
		return
	elseif id == "Zabuza" then
		if payload and fire == "WaterDragon" then trackFlight(payload, effect, caster) end
		-- El octavo argumento es opcional para la galería y los demás ataques.
		local play: (Instance, CFrame, Vector3, boolean, boolean, (boolean | string)?, Model?, DragonPayload?) -> () = ZabuzaVFX.Play
		play(effect, pose, target, landed, preview, fire, caster, payload)
		return
	elseif profile.Pattern == "Fangs" then
		KabutoVFX.Play(effect, pose, target, landed, preview)
		return
	end
	if preview then
		charge(effect, pose.Position, profile)
		task.delay(0.23, function()
			if effect.Parent then playPattern(effect, profile, pose, target, landed) end
		end)
	else
		playPattern(effect, profile, pose, target, landed)
	end
end

return EnemyAttackVFX
