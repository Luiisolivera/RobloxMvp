-- Controles de ensayo en un lugar local de Studio.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
if not RunService:IsStudio() then return end

-- Este script solo se monta en el lugar de ensayo.
local config = require(ReplicatedStorage.Shared.Configs.BossRelojConfig)
config.Health += 4_000_000
config.PhaseHealth = config.Health / 2
config.Moves.TajoVacio.damage *= 2
for index, damage in config.Moves.Meteoros.damage do
	config.Moves.Meteoros.damage[index] = damage * 2
end

local Service = require(script.Parent.Enemies.BossReloj.BossRelojService)
local CombatUtil = require(script.Parent.Services.Combat.CombatUtil)
local remote = ReplicatedStorage.RelojPreviewAction
local floor = Vector3.zero
CombatUtil.SetArenaBounds({ Shape = "Circle", Center = floor, Radius = 62 })
Lighting.Ambient = Color3.fromRGB(134, 137, 165)
Lighting.OutdoorAmbient = Color3.fromRGB(158, 161, 186)
Lighting.ClockTime = 15.3
Lighting.Brightness = 1.5

local platform = Instance.new("Part")
platform.Name, platform.Shape = "ArenaDelReloj", Enum.PartType.Cylinder
platform.Size = Vector3.new(2, 124, 124)
platform.CFrame = CFrame.new(0, -1, 0) * CFrame.Angles(0, 0, math.pi / 2)
platform.Material, platform.Color = Enum.Material.Slate, Color3.fromRGB(45, 48, 68)
platform.Anchored, platform.Parent = true, workspace
local spawn = Instance.new("SpawnLocation")
spawn.CFrame, spawn.Size = CFrame.new(0, .15, 29), Vector3.new(6, .3, 6)
spawn.Duration, spawn.Transparency = 0, 1
spawn.Anchored, spawn.Neutral, spawn.Parent = true, true, workspace
local group = Instance.new("Folder")
group.Name, group.Parent = "ArenaBoss", workspace

local boss
local function reset()
	if boss then boss:Destroy() end
	boss = Service.Spawn(floor, group, function(model)
		workspace:SetAttribute("RelojPreviewVictory", true)
		model:Destroy()
	end, function(p)
		return p:GetAttribute("InDungeon") == true
	end, function(position)
		remote:FireAllClients("Death", position)
	end)
	boss:SetAttribute("RelojStudioAttack", "TajoVacio")
	workspace:SetAttribute("RelojPreviewVictory", false)
end
local function join(player)
	player:SetAttribute("InDungeon", true)
	local function prepare(character)
		local hum = character:WaitForChild("Humanoid")
		hum.MaxHealth, hum.Health, hum.WalkSpeed = 120, 120, 15
	end
	player.CharacterAdded:Connect(prepare)
	if player.Character then task.spawn(prepare, player.Character) end
end
Players.PlayerAdded:Connect(join)
for _, p in Players:GetPlayers() do join(p) end
reset()

local last = {}
Players.PlayerRemoving:Connect(function(p) last[p] = nil end)
remote.OnServerEvent:Connect(function(player, action)
	local t = os.clock()
	if t - (last[player] or -1) < .30 then return end
	last[player] = t
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if action == "Reset" then
		reset()
		if hum and hum.Health > 0 then hum.Health = hum.MaxHealth end
		if root then character:PivotTo(CFrame.new(0, 3.5, 29)) end
		return
	end
	local enemy = boss and boss.Parent and boss:FindFirstChildOfClass("Humanoid")
	if not enemy or not root or not hum or hum.Health <= 0 then return end
	if action == "Phase" then
		enemy.Health = math.min(enemy.Health, config.PhaseHealth)
	elseif action == "Meteors" then
		boss:SetAttribute("RelojStudioAttack", "Meteoros")
	elseif action == "VoidSlash" then
		boss:SetAttribute("RelojStudioAttack", "TajoVacio")
	elseif action == "Hit" and CombatUtil.IsInsideArena(root.Position) and (root.Position - floor).Magnitude <= 50 then
		enemy:TakeDamage(90)
		remote:FireClient(player, "HitFx", root.Position + Vector3.yAxis)
	end
end)
