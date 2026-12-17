--!strict
-- Creación y lógica de IA básica para NPCs enemigos y Jefes de sala

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local AssetRegistry = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("AssetRegistry"))

local EnemyService = {}

local enemiesFolder: Folder
local activeEnemies: { Model } = {}

local function getEnemiesFolder(): Folder
	if not enemiesFolder or not enemiesFolder.Parent then
		enemiesFolder = Instance.new("Folder")
		enemiesFolder.Name = "ActiveEnemies"
		enemiesFolder.Parent = workspace
	end
	return enemiesFolder
end

local function weldParts(part0: BasePart, part1: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

local function createHealthBar(head: BasePart, displayName: string, isBoss: boolean): (TextLabel, Frame)
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthGui"
	gui.Size = isBoss and UDim2.new(0, 170, 0, 44) or UDim2.new(0, 120, 0, 34)
	gui.StudsOffset = Vector3.new(0, isBoss and 3.4 or 2.4, 0)
	gui.AlwaysOnTop = true
	gui.Parent = head

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, 0, 0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = displayName
	nameLabel.TextColor3 = isBoss and Color3.fromRGB(255, 110, 110) or Color3.fromRGB(235, 235, 255)
	nameLabel.TextStrokeTransparency = 0.25
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextScaled = true
	nameLabel.Parent = gui

	local barBg = Instance.new("Frame")
	barBg.Size = UDim2.new(1, 0, 0.36, 0)
	barBg.Position = UDim2.new(0, 0, 0.56, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(25, 25, 35)
	barBg.BorderSizePixel = 0
	barBg.Parent = gui

	local bgCorner = Instance.new("UICorner")
	bgCorner.CornerRadius = UDim.new(0, 4)
	bgCorner.Parent = barBg

	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = isBoss and Color3.fromRGB(255, 55, 75) or Color3.fromRGB(190, 80, 255)
	fill.BorderSizePixel = 0
	fill.Parent = barBg

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 4)
	fillCorner.Parent = fill

	return nameLabel, fill
end

local function getCommonEnemyTemplate(): Model?
	return AssetRegistry.GetEnemyTemplate("CommonEnemy")
end

local function prepareTemplateEnemy(
	template: Model,
	modelName: string,
	spawnPos: Vector3,
	maxHealth: number,
	walkSpeed: number
): (Model, BasePart, BasePart, Humanoid)?
	local model = template:Clone()
	model.Name = modelName

	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart) :: BasePart?
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end

	local headPart = model:FindFirstChild("Head")
	local head: BasePart = if headPart and headPart:IsA("BasePart") then headPart else root

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = false
			if desc ~= root then
				desc.CanCollide = false
			end
		elseif desc:IsA("BaseScript") then
			desc:Destroy()
		end
	end

	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth
	humanoid.WalkSpeed = walkSpeed
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None

	model.PrimaryPart = root
	local yOffset = math.max(3, humanoid.HipHeight + root.Size.Y * 0.5)
	model:PivotTo(CFrame.new(spawnPos + Vector3.new(0, yOffset, 0)))

	return model, root, head, humanoid
end

function EnemyService.SpawnEnemy(
	isBoss: boolean,
	roundNum: number,
	spawnPos: Vector3,
	onDied: (enemy: Model, isBoss: boolean) -> ()
): Model
	local stats = isBoss and Config.Rounds.BossEnemy or Config.Rounds.CommonEnemy
	local scale = isBoss and 1.75 or 1.0
	local healthMult = math.pow(stats.HealthScalePerRound, math.max(0, roundNum - 1))
	local damageMult = math.pow(stats.DamageScalePerRound, math.max(0, roundNum - 1))

	local maxHealth = math.floor(stats.BaseHealth * healthMult)
	local attackDamage = math.floor(stats.BaseDamage * damageMult)
	local modelName = isBoss and ("Boss_R" .. roundNum) or ("Enemy_R" .. roundNum)

	local model: Model
	local root: BasePart
	local head: BasePart
	local humanoid: Humanoid
	local core: BasePart? = nil

	local commonTemplate = if not isBoss then getCommonEnemyTemplate() else nil
	if commonTemplate then
		local preparedModel, preparedRoot, preparedHead, preparedHum =
			prepareTemplateEnemy(commonTemplate, modelName, spawnPos, maxHealth, stats.WalkSpeed)
		if preparedModel and preparedRoot and preparedHead and preparedHum then
			model = preparedModel
			root = preparedRoot
			head = preparedHead
			humanoid = preparedHum
		end
	end

	if not model then
		model = Instance.new("Model")
		model.Name = modelName

		local rootPart = Instance.new("Part")
		rootPart.Name = "HumanoidRootPart"
		rootPart.Size = Vector3.new(2, 2, 1) * scale
		rootPart.Position = spawnPos + Vector3.new(0, 3.2 * scale, 0)
		rootPart.Transparency = 1
		rootPart.CanCollide = false
		rootPart.Parent = model
		root = rootPart

		local torso = Instance.new("Part")
		torso.Name = "Torso"
		torso.Size = Vector3.new(2.2, 2.2, 1.2) * scale
		torso.CFrame = root.CFrame
		torso.Color = Color3.fromRGB(28, 24, 38)
		torso.Material = Enum.Material.SmoothPlastic
		torso.Parent = model
		weldParts(root, torso)

		-- Núcleo neón en el pecho
		local corePart = Instance.new("Part")
		corePart.Name = "EnergyCore"
		corePart.Size = Vector3.new(1.0, 1.0, 1.3) * scale
		corePart.CFrame = torso.CFrame
		corePart.Color = stats.Color
		corePart.Material = Enum.Material.Neon
		corePart.CanCollide = false
		corePart.Parent = model
		weldParts(torso, corePart)
		core = corePart

		local headPart = Instance.new("Part")
		headPart.Name = "Head"
		headPart.Size = Vector3.new(1.5, 1.5, 1.5) * scale
		headPart.CFrame = torso.CFrame * CFrame.new(0, 1.9 * scale, 0)
		headPart.Color = Color3.fromRGB(36, 30, 48)
		headPart.Material = Enum.Material.SmoothPlastic
		headPart.Parent = model
		weldParts(torso, headPart)
		head = headPart

		-- Visor / ojos neón
		local eyes = Instance.new("Part")
		eyes.Name = "Eyes"
		eyes.Size = Vector3.new(1.1, 0.35, 0.25) * scale
		eyes.CFrame = head.CFrame * CFrame.new(0, 0.1 * scale, -0.72 * scale)
		eyes.Color = stats.Color
		eyes.Material = Enum.Material.Neon
		eyes.CanCollide = false
		eyes.Parent = model
		weldParts(head, eyes)

		-- Brazos y piernas simples para silueta de personaje
		local limbs = {
			{ name = "LeftArm", offset = Vector3.new(-1.6, 0, 0), size = Vector3.new(0.85, 2.0, 0.85) },
			{ name = "RightArm", offset = Vector3.new(1.6, 0, 0), size = Vector3.new(0.85, 2.0, 0.85) },
			{ name = "LeftLeg", offset = Vector3.new(-0.6, -2.0, 0), size = Vector3.new(0.9, 2.0, 0.9) },
			{ name = "RightLeg", offset = Vector3.new(0.6, -2.0, 0), size = Vector3.new(0.9, 2.0, 0.9) },
		}
		for _, info in ipairs(limbs) do
			local limb = Instance.new("Part")
			limb.Name = info.name
			limb.Size = info.size * scale
			limb.CFrame = torso.CFrame * CFrame.new(info.offset * scale)
			limb.Color = Color3.fromRGB(32, 28, 42)
			limb.Material = Enum.Material.SmoothPlastic
			limb.CanCollide = false
			limb.Parent = model
			weldParts(torso, limb)
		end

		if isBoss then
			local aura = Instance.new("PointLight")
			aura.Color = stats.Color
			aura.Brightness = 2.5
			aura.Range = 20
			aura.Parent = torso
		end

		local hum = Instance.new("Humanoid")
		hum.MaxHealth = maxHealth
		hum.Health = maxHealth
		hum.WalkSpeed = stats.WalkSpeed
		hum.HipHeight = 2.0 * scale
		hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		hum.Parent = model
		humanoid = hum
	end

	model:SetAttribute("IsEnemy", true)
	model:SetAttribute("IsBoss", isBoss)
	model:SetAttribute("GoldReward", math.floor(stats.GoldReward * (1 + (roundNum - 1) * 0.25)))

	local _, healthFill = createHealthBar(head, stats.Name .. (isBoss and (" [R" .. roundNum .. "]") or ""), isBoss)
	humanoid.HealthChanged:Connect(function(newHp)
		local ratio = math.clamp(newHp / humanoid.MaxHealth, 0, 1)
		healthFill.Size = UDim2.fromScale(ratio, 1)
	end)

	model.PrimaryPart = root
	model.Parent = getEnemiesFolder()
	table.insert(activeEnemies, model)

	local dead = false
	humanoid.Died:Connect(function()
		if dead then
			return
		end
		dead = true
		local idx = table.find(activeEnemies, model)
		if idx then
			table.remove(activeEnemies, idx)
		end
		onDied(model, isBoss)
		task.delay(0.35, function()
			if model.Parent then
				model:Destroy()
			end
		end)
	end)

	-- Bucle de IA (perseguir al jugador más cercano y atacar cuerpo a cuerpo)
	task.spawn(function()
		local lastAttack = 0
		while model.Parent and humanoid.Health > 0 do
			local nearestChar: Model? = nil
			local nearestDist = math.huge

			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = char and char:FindFirstChildOfClass("Humanoid")
				if char and hrp and hum and hum.Health > 0 then
					-- Solo perseguir jugadores que estén en la arena
					if (hrp.Position - Config.Game.ArenaCenter).Magnitude <= Config.Game.ArenaRadius + 15 then
						local d = (hrp.Position - root.Position).Magnitude
						if d < nearestDist then
							nearestDist = d
							nearestChar = char
						end
					end
				end
			end

			if nearestChar then
				local targetRoot = nearestChar:FindFirstChild("HumanoidRootPart") :: BasePart?
				local targetHum = nearestChar:FindFirstChildOfClass("Humanoid")
				if targetRoot and targetHum then
					if nearestDist > stats.AttackRange * 0.85 then
						humanoid:MoveTo(targetRoot.Position)
					else
						humanoid:MoveTo(root.Position)
						local now = os.clock()
						if now - lastAttack >= stats.AttackCooldown then
							lastAttack = now
							targetHum:TakeDamage(attackDamage)
							-- Flash visual de ataque
							if core then
								core.Color = Color3.fromRGB(255, 255, 255)
								task.delay(0.12, function()
									if core.Parent then
										core.Color = stats.Color
									end
								end)
							else
								local flash = Instance.new("Highlight")
								flash.FillColor = Color3.fromRGB(255, 255, 255)
								flash.FillTransparency = 0.35
								flash.OutlineColor = stats.Color
								flash.Parent = model
								task.delay(0.12, function()
									if flash.Parent then
										flash:Destroy()
									end
								end)
							end
						end
					end
				end
			end

			task.wait(0.25)
		end
	end)

	return model
end

function EnemyService.GetActiveEnemies(): { Model }
	return activeEnemies
end

function EnemyService.ClearAll()
	for i = #activeEnemies, 1, -1 do
		local enemy = activeEnemies[i]
		if enemy and enemy.Parent then
			enemy:Destroy()
		end
		table.remove(activeEnemies, i)
	end
end

return EnemyService
