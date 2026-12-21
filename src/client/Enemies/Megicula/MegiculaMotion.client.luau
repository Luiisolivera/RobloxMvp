--!strict
-- Animación local. Los tiempos de lanzamiento vienen del reloj del servidor.
local tags = game:GetService("CollectionService")
local run = game:GetService("RunService")
local rigs = {}
local function track(model)
	local joints = {}
	local function register(obj)
		if obj:IsA("Motor6D") then joints[obj.Name] = obj end
	end
	local connection = model.DescendantAdded:Connect(register)
	for _,obj in model:GetDescendants() do register(obj) end
	local aura=Instance.new("Part")
	aura.Name="CurseAura"
	aura.Shape=Enum.PartType.Cylinder
	aura.Size=Vector3.new(0.04,7,7)
	aura.Anchored=true
	aura.CanCollide,aura.CanQuery,aura.CanTouch=false,false,false
	aura.Material=Enum.Material.Neon
	aura.Color=Color3.fromHex("8A2BE2")
	aura.Transparency=1
	aura.Parent=workspace
	local sparks=Instance.new("ParticleEmitter")
	sparks.Color=ColorSequence.new(Color3.fromHex("C837FF"))
	sparks.EmissionDirection=Enum.NormalId.Right
	sparks.Rate=24
	sparks.Lifetime=NumberRange.new(0.4,0.9)
	sparks.Speed=NumberRange.new(0.5,1.7)
	sparks.Size=NumberSequence.new(0.32,0)
	sparks.LightEmission=1
	sparks.Enabled=false
	sparks.Parent=aura
	rigs[model] = {joints=joints, connection=connection, lean=0, aura=aura, sparks=sparks}
end
tags:GetInstanceAddedSignal("CurseQueen"):Connect(track)
tags:GetInstanceRemovedSignal("CurseQueen"):Connect(function(model)
	if rigs[model] then
		rigs[model].connection:Disconnect()
		rigs[model].aura:Destroy()
	end
	rigs[model] = nil
end)
for _,model in tags:GetTagged("CurseQueen") do track(model) end

local function pose(joints,name,x,y,z)
	local motor = joints[name.."Motor"]
	if motor then motor.Transform = CFrame.Angles(math.rad(x),math.rad(y),math.rad(z)) end
end
run.PreSimulation:Connect(function(dt)
	local now = workspace:GetServerTimeNow()
	for model,rig in rigs do
		local root = model.PrimaryPart
		local hum = model:FindFirstChildOfClass("Humanoid")
		if not root or not hum or hum.Health<=0 then
			rig.aura.Transparency=1
			rig.sparks.Enabled=false
			continue
		end
		local floor=model:GetAttribute("FloorY")
		if floor then
			rig.aura.CFrame=CFrame.new(root.Position.X,floor+0.21,root.Position.Z)*CFrame.Angles(0,0,math.pi/2)
			rig.aura.Transparency=0.72
			rig.sparks.Enabled=true
		end
		local windup = model:GetAttribute("Windup")
		local elapsed = if windup then now-windup else -1
		local sweep = model:GetAttribute("Sweep")
		local phase = (now - (model:GetAttribute("IdleStart") or now) - math.clamp(elapsed,0,0.8))*1.8
		local wing = 22.5+7.5*math.sin(phase)
		local flash = math.clamp(math.min(elapsed/0.16,(0.98-elapsed)/0.18),0,1)
		wing += (45-wing)*flash
		if sweep and elapsed>=0.8 and elapsed<1.25 then
			wing = if elapsed<0.9 then 45-72*(elapsed-0.8)/0.1 else -27+(wing+27)*(elapsed-0.9)/0.35
		end
		local eye = model:FindFirstChild("ThirdEye")
		local light = eye and eye:FindFirstChildOfClass("PointLight")
		if light then light.Brightness=2+4*flash end
		local j = rig.joints
		rig.lean += ((if model:GetAttribute("Advancing") then -10 else 0)-rig.lean)*(1-math.exp(-8*dt))
		pose(j,"Bodice",rig.lean,0,0)
		local drift = 3*math.sin(phase-0.4*1.8)
		pose(j,"Hair",drift,0,0)
		for i=1,3 do pose(j,"Layer"..i,drift,0,0) end
		for _,s in {-1,1} do
			local side = if s<0 then "L" else "R"
			pose(j,"Wing"..side,0,s*wing,0)
			for row=1,2 do
				for i=1,4 do
					local t=now*2.2-i*0.58+row*1.7
					pose(j,"Tail"..side..row.."_"..i,6*math.cos(t),0,s*(4+i)*math.sin(t))
				end
			end
		end
	end
end)
