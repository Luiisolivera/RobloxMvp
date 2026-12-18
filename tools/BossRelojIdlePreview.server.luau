-- Runs only in the local BossReloj_Reposo place. Updates the Output panel with test results.
local AnimationClipProvider = game:GetService("AnimationClipProvider")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local prefix = "[BossRelojReposo]"
local duration = 12
local targets = {
	WingRootL = 1, WingRootR = 1,
	HairLateralL = 0.6, HairLateralR = 0.6, HairBack = 0.6,
	SateliteL = 65, SateliteR = 65,
	RuedaMayorL = 65, RuedaMayorR = 65, RuedaBajaL = 65, RuedaBajaR = 65,
}

local function rotationDegrees(delta)
	local _, radians = delta:ToAxisAngle()
	return math.abs(math.deg(radians))
end

local function collectAssembly(model, rootPart)
	local pieces = {}
	local welds = {}
	local joints = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			assert(descendant.Anchored == (descendant == rootPart), descendant:GetFullName() .. " anclaje inesperado")
			table.insert(pieces, descendant)
		elseif descendant:IsA("Weld") then
			local support, detail = descendant.Part0, descendant.Part1
			assert(support and detail and descendant.Enabled, descendant:GetFullName() .. " soldadura incompleta")
			table.insert(welds, {
				joint = descendant,
				support = support,
				detail = detail,
				offset = descendant.C0 * descendant.C1:Inverse(),
			})
		elseif descendant:IsA("Motor6D") then
			assert(descendant.Part0 and descendant.Part1 and descendant.Enabled,
				descendant:GetFullName() .. " articulación incompleta")
			joints[descendant.Part1.Name] = descendant
		end
	end
	return pieces, welds, joints
end

local function checkAssembly(rootPart, pieces, welds)
	local maxShift, maxRotation = 0, 0
	for _, part in pieces do
		assert(part.AssemblyRootPart == rootPart, part:GetFullName() .. " se separó de la raíz")
	end
	for _, weld in welds do
		assert(weld.joint.Active and weld.joint.Part0 == weld.support and weld.joint.Part1 == weld.detail,
			weld.joint:GetFullName() .. " dejó de unir sus piezas")
		local relative = weld.support.CFrame:ToObjectSpace(weld.detail.CFrame)
		local delta = weld.offset:ToObjectSpace(relative)
		maxShift = math.max(maxShift, delta.Position.Magnitude)
		maxRotation = math.max(maxRotation, rotationDegrees(delta))
	end
	assert(maxShift < 0.012 and maxRotation < 0.3,
		string.format("deriva de soldadura: %.5f studs, %.3f grados", maxShift, maxRotation))
	return maxShift, maxRotation
end

local function tryNativeTrack(clip, animator)
	local success, result = pcall(function()
		local anim = Instance.new("Animation")
		anim.Name = "Reposo temporal de Studio"
		anim.AnimationId = AnimationClipProvider:RegisterAnimationClip(clip)
		local track = animator:LoadAnimation(anim)
		track.Looped = true
		track.Priority = Enum.AnimationPriority.Idle
		track:Play(0)
		return track
	end)
	if not success then
		warn(prefix, "Registro local de AnimationTrack no disponible", result)
		return nil
	end
	local deadline = os.clock() + 7
	while result.Length == 0 and os.clock() < deadline do
		task.wait(0.1)
	end
	if result.Length == 0 then
		result:Stop(0)
		warn(prefix, "Studio no cargó el identificador temporal")
		return nil
	end
	assert(math.abs(result.Length - duration) < 0.025, "duración inesperada")
	return result
end

local function playLocalFrames(clip, joints)
	-- Studio playback from the same editable clip when local clip registration is unavailable.
	local frames = clip:GetKeyframes()
	table.sort(frames, function(a, b)
		return a.Time < b.Time
	end)
	local cached = {}
	for _, frame in frames do
		local transforms = {}
		for _, pose in frame:GetDescendants() do
			if pose:IsA("Pose") and targets[pose.Name] then
				transforms[pose.Name] = pose.CFrame
			end
		end
		table.insert(cached, { time = frame.Time, transforms = transforms })
	end
	local elapsed, index = 0, 1
	RunService.PreSimulation:Connect(function(deltaTime)
		elapsed += deltaTime
		local time = elapsed % duration
		if time < cached[index].time then
			index = 1
		end
		while cached[index + 1].time <= time do
			index += 1
		end
		local a, b = cached[index], cached[index + 1]
		local alpha = (time - a.time) / (b.time - a.time)
		for name, pose in a.transforms do
			joints[name].Transform = pose:Lerp(b.transforms[name], alpha)
		end
	end)
	return function()
		return elapsed
	end
end

local function verify()
	assert(RunService:IsStudio(), "Este lugar de animación se prueba en Studio")
	print(prefix, "Inicio de la prueba de reposo")
	local boss = workspace:WaitForChild("BossReloj_Estudio")
	local weapon = workspace:WaitForChild("ArmaReloj")
	local clip = ServerStorage:WaitForChild("ReposoBossReloj")
	local animator = boss:WaitForChild("AnimationController"):WaitForChild("Animator")
	RunService.Heartbeat:Wait()
	RunService.Heartbeat:Wait()
	local rootPart, grip = boss.PrimaryPart, weapon.PrimaryPart
	local pieces, welds, joints = collectAssembly(boss, rootPart)
	local weaponPieces, weaponWelds = collectAssembly(weapon, grip)
	local jointsCount = 0
	for _ in joints do
		jointsCount += 1
	end
	assert(jointsCount == 26, "Se esperaban las 26 articulaciones originales")
	assert(#pieces == 12060 and #weaponPieces == 1154, "Faltan piezas en los modelos de estudio")
	assert(#welds == 12033 and #weaponWelds == 1153, "Faltan soldaduras en los modelos de estudio")
	local neutral = {}
	for name in targets do
		local motor = assert(joints[name], "Falta el canal " .. name)
		neutral[name] = motor.Part0.CFrame:ToObjectSpace(motor.Part1.CFrame)
	end
	checkAssembly(rootPart, pieces, welds)
	checkAssembly(grip, weaponPieces, weaponWelds)

	local track = tryNativeTrack(clip, animator)
	local localTime = nil
	local loops = 0
	if track then
		track.DidLoop:Connect(function()
			loops += 1
		end)
		print(prefix, "AnimationTrack de Studio, 12 segundos, en bucle")
	else
		localTime = playLocalFrames(clip, joints)
		print(prefix, "Reproducción local de los fotogramas del clip, 12 segundos, en bucle")
	end
	local maxAngles = {}
	local maxShift, maxRotation = 0, 0
	local samples = 0
	repeat
		task.wait(0.48)
		for name in targets do
			local motor = joints[name]
			local physicalPose = motor.Part0.CFrame:ToObjectSpace(motor.Part1.CFrame)
			local angle = rotationDegrees(neutral[name]:ToObjectSpace(physicalPose))
			maxAngles[name] = math.max(maxAngles[name] or 0, angle)
		end
		local d, a = checkAssembly(rootPart, pieces, welds)
		local wd, wa = checkAssembly(grip, weaponPieces, weaponWelds)
		maxShift, maxRotation = math.max(maxShift, d, wd), math.max(maxRotation, a, wa)
		samples += 1
		if localTime then
			loops = math.floor(localTime() / duration)
		else
			assert(track.IsPlaying, "La pista se detuvo durante la prueba")
		end
		assert(samples <= 100, "No se completaron los dos ciclos esperados")
	until loops >= 2

	for name, minimum in targets do
		assert(maxAngles[name] >= minimum,
			string.format("%s recibió solo %.2f grados de movimiento", name, maxAngles[name]))
	end
	local minWing = math.min(maxAngles.WingRootL, maxAngles.WingRootR)
	local minHair = math.min(maxAngles.HairBack, maxAngles.HairLateralL, maxAngles.HairLateralR)
	print(prefix, string.format(
		"OK | %d ciclos | %d muestras | %d piezas y %d soldaduras | %d articulaciones | 11 canales de movimiento | alas %.2f°, melena %.2f° | deriva máxima %.5f studs / %.4f°",
		loops, samples, #pieces + #weaponPieces, #welds + #weaponWelds, jointsCount,
		minWing, minHair, maxShift, maxRotation
	))
end

local success, problem = xpcall(verify, debug.traceback)
if not success then
	warn(prefix, "ERROR", problem)
end
