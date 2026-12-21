--!strict
-- Script de servidor dentro del Model. La copia en ServerScriptService es la plantilla.
local boss: Instance = script.Parent :: Instance
if not boss:IsA("Model") then return end
local Players = game:GetService("Players")
-- Este script se clona en el jefe, fuera de la carpeta de servicios.
local CombatUtil = require(game:GetService("ServerScriptService").Server.Services.Combat.CombatUtil)
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
type Settings = typeof(require(game:GetService("ServerScriptService").Server.Enemies.Megicula.Settings))
local C: Settings = (require :: any)(boss:WaitForChild("Settings"))
type Target = { root: BasePart, hum: Humanoid }
local root = assert(boss.PrimaryPart, "Falta la raíz de Megicula")
local hum = boss:WaitForChild("Humanoid") :: Humanoid
local hoverPoint = root:WaitForChild("Hover") :: Attachment
local V = Vector3.new
local y = Vector3.yAxis
local purple, red = Color3.fromHex("C837FF"), Color3.fromHex("FF1E56")
local alive = true
local slowed: { [Humanoid]: number } = {}
local function restore(h: Humanoid)
	if h.Parent then
		h:SetAttribute("CurseSlow", nil)
		if typeof(slowed[h]) == "number" then h.WalkSpeed = slowed[h] end
	end
	slowed[h] = nil
end
local function clearSlow()
	for h in slowed do restore(h) end
end
local function params(excludeCharacters: boolean)
	local p = RaycastParams.new()
	local list: { Instance } = {boss}
	if excludeCharacters then
		for _,player in Players:GetPlayers() do
			if player.Character then table.insert(list,player.Character) end
		end
	end
	p.FilterDescendantsInstances = list
	p.RespectCanCollide = excludeCharacters
	return p
end
local function ground(pos: Vector3): Vector3
	local hit = workspace:Raycast(pos+y*8,-y*96,params(true))
	return if hit then hit.Position else pos
end
local center = ground(root.Position)
boss:SetAttribute("FloorY",center.Y)
local arena = (boss:GetAttribute("ArenaCenter") :: Vector3?) or center
local function flat(v: Vector3) return V(v.X,0,v.Z) end
local function targets(): { Target }
	local list: { Target } = {}
	for _,player in Players:GetPlayers() do
		local char=player.Character
		local r=char and char:FindFirstChild("HumanoidRootPart")
		local h=char and char:FindFirstChildOfClass("Humanoid")
		if char and h and r and r:IsA("BasePart") and h.Health>0 and not char:FindFirstChildOfClass("ForceField")
			and (not boss:GetAttribute("RunOnly") or player:GetAttribute("InDungeon"))
			and flat(r.Position-arena).Magnitude<=C.ArenaRadius and math.abs(r.Position.Y-arena.Y)<32 then
			table.insert(list,{root=r,hum=h})
		end
	end
	table.sort(list,function(a: Target,b: Target) return (a.root.Position-root.Position).Magnitude < (b.root.Position-root.Position).Magnitude end)
	return list
end
local height=6.23 -- borde inferior de las botas respecto al centro
local hover=Instance.new("AlignPosition")
hover.Name="Levitation"
hover.Mode=Enum.PositionAlignmentMode.OneAttachment
hover.Attachment0=hoverPoint
hover.MaxForce=1e7
hover.Responsiveness=45
hover.ApplyAtCenterOfMass=true
hover.Position=center+y*(height+3)
hover.Parent=root
local turn=Instance.new("AlignOrientation")
turn.Name="Facing"
turn.Mode=Enum.OrientationAlignmentMode.OneAttachment
turn.Attachment0=hoverPoint
turn.MaxTorque=1e7
turn.MaxAngularVelocity=3
turn.Responsiveness=10
turn.Parent=root
boss:PivotTo(CFrame.new(hover.Position)*root.CFrame.Rotation)
root.Anchored=false
root:SetNetworkOwner(nil)
local idleStart=workspace:GetServerTimeNow()
boss:SetAttribute("IdleStart",idleStart)
local freezeUntil=0
local locked=false
local function windup(sweep: boolean)
	local now=workspace:GetServerTimeNow()
	if freezeUntil>0 then idleStart+=0.8 end
	freezeUntil=now+0.8
	boss:SetAttribute("IdleStart",idleStart)
	boss:SetAttribute("Sweep",sweep)
	boss:SetAttribute("Windup",now)
	boss:SetAttribute("Advancing",false)
end
local effects=Instance.new("Folder")
effects.Name="AttackEffects"
effects.Parent=boss
local function part(name: string, pos: Vector3, color: Color3)
	local p=Instance.new("Part")
	p.Name=name
	p.Anchored=true
	p.CanCollide,p.CanQuery,p.CanTouch=false,false,false
	p.CastShadow=false
	p.Color=color
	p.Material=Enum.Material.Neon
	p.Size=V(0.15,0.15,0.15)
	p.Position=pos
	p.Parent=effects
	return p
end
-- Todos los Attachments del aviso residen en una única pieza anclada sobre el suelo.
local function outline(name: string, pos: Vector3, points: {Vector3}, color: Color3, closed: boolean)
	local anchor=part(name,pos+y*0.13,color)
	anchor.Transparency=1
	local first,previous
	for i,point in points do
		local a=Instance.new("Attachment")
		a.Name="Point"..i
		a.Position=point
		a.Parent=anchor
		first=first or a
		local function edge(from: Attachment, to: Attachment)
			local beam=Instance.new("Beam")
			beam.Attachment0,beam.Attachment1=from,to
			beam.FaceCamera=true
			beam.Width0,beam.Width1=0.45,0.45
			beam.LightEmission=1
			beam.Transparency=NumberSequence.new(0.08)
			beam.Color=ColorSequence.new(color)
			beam.Parent=anchor
		end
		if previous then edge(previous,a) end
		if closed and first and i==#points then edge(a,first) end
		previous=a
	end
	return anchor
end
local function pause(seconds: number)
	task.wait(seconds)
	return alive and boss.Parent and hum.Health>0
end
local function zone(target: Target)
	local pos=ground(target.root.Position)
	local disk=part("DecadentWorld",pos+y*0.21,Color3.fromHex("8A2BE2"))
	disk.Material=Enum.Material.SmoothPlastic
	disk.Shape=Enum.PartType.Cylinder
	disk.Size=V(0.15,0.01,0.01)
	disk.CFrame=CFrame.new(disk.Position)*CFrame.Angles(0,0,math.pi/2)
	disk.Transparency=0.8
	TweenService:Create(disk,TweenInfo.new(C.ZoneWarning,Enum.EasingStyle.Linear),{
		Size=V(0.15,C.ZoneRadius*2,C.ZoneRadius*2),Transparency=0.3
	}):Play()
	local points={}
	for i=1,32 do
		local a=2*math.pi*i/32
		points[i]=V(math.cos(a),0,math.sin(a))*C.ZoneRadius
	end
	local marker=outline("ZoneLimit",pos+y*0.2,points,purple,true)
	if not pause(C.ZoneWarning) then return end
	disk.Name="ActiveZone"
	disk.Color=Color3.fromHex("9D40C8")
	local started=os.clock()
	local nextTick=0
	while alive do
		local elapsed=os.clock()-started
		if elapsed>=C.ZoneDuration then break end
		local inside={}
		for _,t in targets() do
			if flat(t.root.Position-pos).Magnitude<=C.ZoneRadius and math.abs(t.root.Position.Y-pos.Y)<10 then
				inside[t.hum]=true
				if not slowed[t.hum] then
					slowed[t.hum]=t.hum.WalkSpeed
					t.hum.WalkSpeed=math.min(t.hum.WalkSpeed,C.SlowSpeed)
					t.hum:SetAttribute("CurseSlow",C.SlowSpeed)
				end
				if elapsed>=nextTick then CombatUtil.ApplyEnemyDamage(t.hum, C.ZoneDamage, "Special") end
			end
		end
		for h in slowed do if not inside[h] then restore(h) end end
		if elapsed>=nextTick then nextTick+=C.TickInterval end
		task.wait(0.05)
	end
	clearSlow()
	marker:Destroy()
	disk:Destroy()
end

local debris=game:GetService("Debris")
local function bolt(start: Vector3, dir: Vector3)
	local shot=part("CurseBolt",start,purple)
	shot.Shape=Enum.PartType.Ball
	shot.Size=V(1.2,1.2,2.5)
	shot.Transparency=0.42
	shot.CFrame=CFrame.lookAt(start,start+dir)
	local core=part("BloodCore",start,red)
	core.Shape=Enum.PartType.Ball
	core.Size=V(0.66,0.66,2.1)
	core.CFrame=shot.CFrame
	core.Anchored=false
	local weld=Instance.new("WeldConstraint")
	weld.Part0,weld.Part1,weld.Parent=shot,core,core
	local a,b=Instance.new("Attachment"),Instance.new("Attachment")
	a.Position,b.Position=V(-0.44,0,0),V(0.44,0,0)
	a.Parent,b.Parent=shot,shot
	local trail=Instance.new("Trail")
	trail.Attachment0,trail.Attachment1=a,b
	trail.Lifetime=0.4
	trail.LightEmission=1
	trail.Color=ColorSequence.new(red,Color3.fromHex("8A2BE2"))
	trail.Transparency=NumberSequence.new(0.15,1)
	trail.Parent=shot
	local traveled=0
	local p=params(false)
	while alive and shot.Parent and traveled<100 do
		local dt=RunService.Heartbeat:Wait()
		if not alive or not shot.Parent then return end
		local step=math.min(dt*C.ShotSpeed,100-traveled)
		local hit=workspace:Spherecast(shot.Position,0.6,dir*step,p)
		if hit then
			for _,t in targets() do
				if t.root.Parent and hit.Instance:IsDescendantOf(t.root.Parent) then
					CombatUtil.ApplyEnemyDamage(t.hum, C.ShotDamage, "Special")
					break
				end
			end
			break
		end
		shot.Position+=dir*step
		traveled+=step
	end
	core:Destroy()
	shot.Transparency=1
	trail.Enabled=false
	debris:AddItem(shot,0.4)
end

local function swarm(target: Target)
	local start=(root:FindFirstChild("Cast") :: Attachment).WorldPosition
	local delta=target.root.Position-start
	if delta.Magnitude<0.1 then return end
	local markers={}
	local floor=ground(start)+y*0.15
	for _,angle in C.ShotAngles do
		local offset=CFrame.Angles(0,math.rad(angle),0)*delta
		table.insert(markers,outline("SwarmAim",floor,{Vector3.zero,flat(offset)},red,false))
	end
	if not pause(0.85) then return end
	for _,marker in markers do marker:Destroy() end
	for i,angle in C.ShotAngles do
		task.spawn(bolt,start,CFrame.Angles(0,math.rad(angle),0)*delta.Unit)
		if i<#C.ShotAngles and not pause(C.ShotInterval) then return end
	end
end

local facing=CFrame.identity
local function wings(target: Target)
	local delta=flat(target.root.Position-center)
	local dir=if delta.Magnitude>0.01 then delta.Unit else flat(root.CFrame.LookVector).Unit
	facing=CFrame.lookAt(Vector3.zero,dir)
	turn.CFrame=facing
	local right=dir:Cross(y)
	local edge=dir*C.WingRange
	local half=right*C.WingWidth/2
	local marker=outline("WingCone",center+y*0.15,{Vector3.zero,edge-half,edge+half},purple,true)
	if not pause(C.WingWarning) then return end
	for _,t in targets() do
		local d=flat(t.root.Position-center)
		local depth=d:Dot(dir)
		if depth>=0 and depth<=C.WingRange and math.abs(d:Dot(right))<=depth*C.WingWidth/(2*C.WingRange) then
			local anchor=Instance.new("Attachment")
			anchor.Parent=t.root
			local push=Instance.new("LinearVelocity")
			push.Attachment0=anchor
			push.RelativeTo=Enum.ActuatorRelativeTo.World
			push.VectorVelocity=(if d.Magnitude>0.01 then d.Unit else dir)*C.Knockback
			push.ForceLimitsEnabled=false
			push.Parent=anchor
			debris:AddItem(anchor,C.PushDuration)
			CombatUtil.ApplyEnemyDamage(t.hum, C.WingDamage, "Physical")
		end
	end
	marker:Destroy()
end

local currentTarget: Target? = nil
local acc=1
local heartbeat=RunService.Heartbeat:Connect(function(dt)
	local now=workspace:GetServerTimeNow()
	acc+=dt
	if acc>=0.15 then
		acc=0
		currentTarget=targets()[1]
	end
	local paused=if freezeUntil>0 then math.clamp(now-freezeUntil+0.8,0,0.8) else 0
	local phase=now-idleStart-paused
	local advancing=false
	if currentTarget and currentTarget.root.Parent and not locked then
		local d=flat(currentTarget.root.Position-center)
		if d.Magnitude>0.01 then
			facing=facing:Lerp(CFrame.lookAt(Vector3.zero,d),1-0.92^(dt*60))
			turn.CFrame=facing
			if d.Magnitude>11 and now>=freezeUntil then
				local candidate=center+d.Unit*math.min(8*dt,d.Magnitude-11)
				if flat(candidate-arena).Magnitude<C.ArenaRadius-7 then
					center=candidate
					advancing=true
				end
			end
		end
	end
	if boss:GetAttribute("Advancing")~=advancing then boss:SetAttribute("Advancing",advancing) end
	hover.Position=center+y*(height+3+math.sin(phase*1.8)*0.65)
end)
local function stop()
	alive=false
	heartbeat:Disconnect()
	hover.Enabled=false
	clearSlow()
	effects:ClearAllChildren()
end
boss.Destroying:Connect(stop)
hum.Died:Connect(function()
	stop()
	root.Anchored=true
	local death = root:FindFirstChild("Death")
	local burst = death and death:FindFirstChild("Burst")
	if burst and burst:IsA("ParticleEmitter") then burst:Emit(75) end
	for _,p in boss:GetChildren() do
		if p:IsA("BasePart") then
			p.CanQuery=false
			TweenService:Create(p,TweenInfo.new(1),{Transparency=1}):Play()
		end
	end
	task.delay(1.2,function() boss:Destroy() end)
end)
local attacks={zone,swarm,wings}
local index=1
while pause(C.Recovery) do
	local target=targets()[1]
	if target then
		locked=true
		windup(index==3)
		attacks[index](target)
		locked=false
		index=index%#attacks+1
	end
end
