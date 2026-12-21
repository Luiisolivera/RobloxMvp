--!strict
-- Animate conserva los estados de locomoción del avatar. Este controlador añade carrera y ataques.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("MovementConfig"))

local PlayerMovement = {}
local sprinting = false
local updateSpeed: (() -> ())? = nil
local playAttack: ((Vector3) -> ())? = nil

function PlayerMovement.ToggleSprint(): boolean
	sprinting = not sprinting
	if updateSpeed then
		updateSpeed()
	end
	return sprinting
end

function PlayerMovement.Attack(direction: Vector3)
	if playAttack then
		playAttack(direction)
	end
end

function PlayerMovement.Start(player: Player)
	local detach: (() -> ())? = nil
	local function attach(character: Model)
		local humanoid = character:WaitForChild("Humanoid", 10)
		local root = character:WaitForChild("HumanoidRootPart", 10)
		if not humanoid or not humanoid:IsA("Humanoid") or not root or not root:IsA("BasePart")
			or character ~= player.Character or humanoid.Health <= 0 then
			return
		end
		if detach then
			detach()
		end
		local connections: { RBXScriptConnection } = {}
		local tween: Tween? = nil
		local destinationSpeed: number? = nil
		local track: AnimationTrack? = nil
		local revision = 0
		local stopped = false
		local attachment = Instance.new("Attachment")
		attachment.Name = "AttackFacingAttachment"
		attachment.Parent = root
		local orientation = Instance.new("AlignOrientation")
		orientation.Mode = Enum.OrientationAlignmentMode.OneAttachment
		orientation.Attachment0 = attachment
		orientation.Responsiveness = Config.TurnResponsiveness
		orientation.MaxAngularVelocity = 12
		orientation.MaxTorque = 50000
		orientation.Enabled = false
		orientation.Parent = root

		local function refreshSpeed()
			local base = if sprinting then Config.PlayerRunSpeed else Config.PlayerWalkSpeed
			local speedMult = (humanoid:GetAttribute("MoveSpeedMult") :: number?) or 1
			local bonus = (humanoid:GetAttribute("MoveBonus") :: number?) or 0
			local buff = (humanoid:GetAttribute("MoveBuff") :: number?) or 0
			local slow = (humanoid:GetAttribute("MoveSlow") :: number?) or 1
			local cast = (humanoid:GetAttribute("MoveCastScale") :: number?) or 1
			local cap = (humanoid:GetAttribute("CurseSlow") :: number?) or math.huge
			local desired = math.clamp((base * speedMult + bonus + buff) * slow * cast, 2, cap)
			if desired == destinationSpeed then
				return
			end
			destinationSpeed = desired
			if tween then
				tween:Cancel()
				tween:Destroy()
			end
			tween = TweenService:Create(humanoid, TweenInfo.new(Config.SpeedTweenTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				WalkSpeed = desired,
			})
			tween:Play()
		end

		updateSpeed = refreshSpeed
		for _, name in ipairs({ "MoveSpeedMult", "MoveBonus", "MoveBuff", "MoveSlow", "MoveCastScale", "CurseSlow" }) do
			table.insert(connections, humanoid:GetAttributeChangedSignal(name):Connect(refreshSpeed))
		end
		refreshSpeed()

		playAttack = function(direction)
			if track and character:GetAttribute("CustomHeroAnimator") ~= true then
				track:Play(Config.AnimationFade)
			end
			if direction.Magnitude < 0.01 then
				return
			end
			revision += 1
			local thisAttack = revision
			humanoid.AutoRotate = false
			orientation.CFrame = CFrame.lookAt(Vector3.zero, direction)
			orientation.Enabled = true
			task.delay(Config.AttackFacingTime, function()
				if not stopped and revision == thisAttack then
					orientation.Enabled = false
					humanoid.AutoRotate = true
				end
			end)
		end

		detach = function()
			stopped = true
			updateSpeed = nil
			playAttack = nil
			for _, connection in ipairs(connections) do
				connection:Disconnect()
			end
			if tween then
				tween:Cancel()
				tween:Destroy()
			end
			if track then
				track:Stop(Config.AnimationFade)
				track:Destroy()
			end
			humanoid.AutoRotate = true
			orientation:Destroy()
			attachment:Destroy()
			detach = nil
		end
		table.insert(connections, humanoid.Died:Connect(function()
			if detach then
				detach()
			end
		end))

		-- El Animator debe venir del servidor para replicar el ataque a los demás jugadores.
		local animator = humanoid:WaitForChild("Animator", 10)
		if stopped or not animator or not animator:IsA("Animator") then
			return
		end
		local animation = Instance.new("Animation")
		animation.AnimationId = "rbxassetid://522635514"
		track = animator:LoadAnimation(animation)
		animation:Destroy()
		track.Priority = Enum.AnimationPriority.Action
		track.Looped = false
	end

	player.CharacterAdded:Connect(attach)
	player.CharacterRemoving:Connect(function()
		if detach then
			detach()
		end
	end)
	if player.Character then
		task.spawn(attach, player.Character)
	end
end

return PlayerMovement
