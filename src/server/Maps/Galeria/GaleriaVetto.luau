--!strict
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local motions = require(ReplicatedStorage.Shared.Configs.MinibossBaseMotionConfig)
local order = {
	"Idle_Combat", "Walk_Stalk", "Run_Predator", "Strafe_Left", "Strafe_Right",
	"Dash_Burst", "Backstep_Evade", "Turn_Left", "Turn_Right", "Hit_PoiseFlinch",
	"Stagger_Knee", "Roar_Enrage", "Death_Collapse",
}
local Playback = {}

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
	local function stop()
		if track then track:Stop(0.15); track:Destroy(); track = nil end
		if animation then animation:Destroy(); animation = nil end
	end
	local function play()
		if not alive then return end
		generation += 1
		local current = generation
		stop()
		local name = order[index]
		local def = motions.BaseLibrary[name]
		local id = motions.Characters.Vetto.AnimationIds[name]
		changed(name)
		if id and id ~= "" then
			animation = Instance.new("Animation")
			animation.AnimationId = id
			local ok, result = pcall(function() return animator:LoadAnimation(animation :: Animation) end)
			if ok then
				track = result
				track.Priority = def.Priority
				track.Looped = def.Looped
				track:Play(0.15)
			else
				warn("[Galería Vetto] No se pudo cargar " .. name .. ": " .. tostring(result))
			end
		else
			warn("[Galería Vetto] Falta AnimationId: " .. name)
		end
		local duration = if def.Looped then math.max(4, def.DurationSeconds * 2) else def.DurationSeconds + 1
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
