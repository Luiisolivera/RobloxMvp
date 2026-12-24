--!strict
-- Animación en cliente para Zabuza R15 (15 piezas + Weapon/Kubikiribōchō).
-- Lee los clips JSON empaquetados en `ReplicatedStorage.GalleryModels.ZabuzaR15`
-- (`Walk_Agile`, `Run_Ninja`, `HeavySpinSlash`) y los aplica vía `Motor6D.Transform`.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local source = ReplicatedStorage:WaitForChild("GalleryModels"):WaitForChild("ZabuzaR15")

type Clip = { { CFrame } }
local clips: { [string]: Clip } = {}

local function loadClip(name: string): Clip
	if clips[name] then
		return clips[name]
	end
	local rows = HttpService:JSONDecode((source:WaitForChild(name) :: StringValue).Value)
	local clip: Clip = {}
	for i, row in ipairs(rows) do
		local frame: { CFrame } = {}
		for j, p in ipairs(row) do
			frame[j] = CFrame.new(p[1], p[2], p[3], p[4], p[5], p[6], p[7])
		end
		clip[i] = frame
	end
	clips[name] = clip
	return clip
end

local active: { [Instance]: boolean } = {}

local function animate(model: Instance)
	if active[model] then
		return
	end
	active[model] = true
	local root = model:WaitForChild("HumanoidRootPart", 8)
	if not root or not root:IsA("BasePart") then
		active[model] = nil
		return
	end

	local walk = loadClip("Walk_Agile")
	local sprint = loadClip("Run_Ninja")
	local attack = loadClip("HeavySpinSlash")
	local silent = loadClip("SilentKill")
	local prison = loadClip("WaterPrison")
	local dragon = loadClip("WaterDragon")

	local joints: { [number]: Motor6D } = {}
	local function bind(child: Instance)
		if child:IsA("Motor6D") then
			local i = child:GetAttribute("PoseIndex")
			if typeof(i) == "number" then
				joints[i] = child
			end
		end
	end
	local added = model.DescendantAdded:Connect(bind)
	for _, child in model:GetDescendants() do
		bind(child)
	end

	-- Destello breve de impacto (hit-flash) en cliente para Zabuza en combate real.
	local hitFlash: Highlight? = nil
	local healthConn: RBXScriptConnection? = nil
	local humAddedConn: RBXScriptConnection? = nil
	local flashSeq = 0

	local function hookHitFlash(hum: Humanoid)
		if healthConn or model:GetAttribute("GalleryMode") then
			return
		end
		local lastHp = hum.Health
		healthConn = hum.HealthChanged:Connect(function(hp)
			if hp < lastHp and not model:GetAttribute("GalleryMode") and model.Parent then
				if not hitFlash then
					local hl = Instance.new("Highlight")
					hl.Name = "ZabuzaHitFlash"
					hl.FillColor = Color3.fromRGB(220, 248, 255)
					hl.FillTransparency = 0.35
					hl.OutlineColor = Color3.fromRGB(129, 206, 233)
					hl.OutlineTransparency = 0.15
					hl.DepthMode = Enum.HighlightDepthMode.Occluded
					hl.Adornee = model
					hl.Parent = model
					hitFlash = hl
				end
				hitFlash.Enabled = true
				flashSeq += 1
				local token = flashSeq
				task.delay(0.11, function()
					if flashSeq == token and hitFlash and hitFlash.Parent then
						hitFlash.Enabled = false
					end
				end)
			end
			lastHp = hp
		end)
	end

	local existingHum = model:FindFirstChildOfClass("Humanoid")
	if existingHum then
		hookHitFlash(existingHum)
	elseif not model:GetAttribute("GalleryMode") then
		humAddedConn = model.ChildAdded:Connect(function(child)
			if child:IsA("Humanoid") then
				hookHitFlash(child)
			end
		end)
	end

	local phase, weight, elapsed = 0, 0, 0
	local update: RBXScriptConnection
	update = RunService.PreSimulation:Connect(function(dt)
		if not root:IsDescendantOf(workspace) or not model:HasTag("ZabuzaR15") then
			added:Disconnect()
			if healthConn then
				healthConn:Disconnect()
			end
			if humAddedConn then
				humAddedConn:Disconnect()
			end
			if hitFlash then
				hitFlash:Destroy()
			end
			update:Disconnect()
			active[model] = nil
			return
		end
		elapsed += dt
		local breath = math.sin(elapsed * 2.15)
		local mode = model:GetAttribute("GalleryMode")
		local speed = (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude
		if mode then
			speed = if mode == 3 then 13 elseif mode == 2 then 6 else 0
		end
		local cycle = if speed > 10 then sprint else walk
		phase = (phase + dt * 30 / #cycle) % 1
		local frame = phase * #cycle
		local index = math.floor(frame)
		weight += (math.clamp(speed / 4, 0, 1) - weight) * (1 - math.exp(-14 * dt))

		local start = model:GetAttribute("ZabuzaCast")
		local variant = model:GetAttribute("ZabuzaAttackVariant")
		local isPrison = variant == "WaterPrison"
		local isDragon = variant == "WaterDragon"
		local isSilent = variant == "SilentKill" or model:GetAttribute("ZabuzaSilent") == true
		local attackClip = if isDragon then dragon elseif isPrison then prison elseif isSilent then silent else attack
		local cast = if typeof(start) == "number" then math.max(0, (os.clock() - start) * 30) else math.huge

		-- En Prisión de Agua sostenemos suavemente la pose F19..F24 mientras la esfera esté activa.
		if isPrison and typeof(start) == "number" then
			local prisonUntil = model:GetAttribute("ZabuzaPrisonUntil")
			local holding = typeof(prisonUntil) == "number" and workspace:GetServerTimeNow() < prisonUntil
			if holding and cast > 19 then
				cast = 19 + ((cast - 19) % 5)
			elseif not holding and typeof(prisonUntil) == "number" and prisonUntil == 0 then
				local releaseStart = model:GetAttribute("ZabuzaPrisonReleaseAt")
				if typeof(releaseStart) == "number" then
					cast = 26 + math.max(0, (os.clock() - releaseStart) * 30)
				end
			end
		end

		for i, joint in joints do
			if not joint.Parent then
				joints[i] = nil
				continue
			end
			local a = cycle[index + 1][i]
			local b = cycle[(index + 1) % #cycle + 1][i]
			local rest = CFrame.identity
			if joint.Name == "Waist" then
				rest = CFrame.Angles(breath * 0.015, 0, 0)
			elseif joint.Name == "Neck" then
				rest = CFrame.Angles(-breath * 0.01, 0, 0)
			elseif joint.Name == "LeftShoulder" then
				rest = CFrame.Angles(0, 0, 1.38)
			elseif joint.Name == "RightShoulder" then
				rest = CFrame.Angles(0, 0, -1.34)
			elseif joint.Name == "WeaponGrip" then
				-- La empuñadura queda fija y la hoja pasa por detrás sin tocar el suelo.
				rest = walk[1][i] * CFrame.Angles(0, math.rad(-19), 0)
			end
			local pose = rest:Lerp(a:Lerp(b, frame - index), weight)
			if cast < #attackClip then
				local k = math.floor(cast)
				local curPose = attackClip[k + 1][i]
				local nextPose = if k + 2 <= #attackClip then attackClip[k + 2][i] else curPose
				local blend = math.clamp(math.min(cast + 1, #attackClip - cast) / 4, 0, 1)
				pose = pose:Lerp(curPose:Lerp(nextPose, cast - k), blend)
			end
			joint.Transform = pose
		end
	end)
end

CollectionService:GetInstanceAddedSignal("ZabuzaR15"):Connect(animate)
for _, model in CollectionService:GetTagged("ZabuzaR15") do
	task.spawn(animate, model)
end
