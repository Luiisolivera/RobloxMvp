--!strict
-- La figura mira hacia -Z. Todas las coordenadas se definen en reposo.
local settings = require(script.Parent.Settings)
local Model = {}
local V, F, A = Vector3.new, CFrame.new, CFrame.Angles
local skin, cloth, trim = Color3.fromHex("EAE4F0"),Color3.fromHex("E6E2DA"),Color3.fromHex("181320")
local hair, coal, membrane = Color3.fromHex("D3C8E6"),Color3.fromHex("0E0B14"),Color3.fromHex("2D144B")
local glow, magic = Color3.fromHex("C837FF"),Color3.fromHex("8A2BE2")

function Model.build(position)
	local model = Instance.new("Model")
	model.Name = "Megicula"
	local function piece(name,size,frame,color,parent,pivot,shape)
		local p = Instance.new(if shape=="Wedge" then "WedgePart" else "Part")
		p.Name, p.Size, p.CFrame = name,size,frame
		if shape=="Ball" then p.Shape=Enum.PartType.Ball end
		p.CanCollide,p.CanTouch,p.Massless=false,false,parent~=nil
		p.Color=color or trim
		p.Transparency=if not color then 1 elseif color==membrane then 0.15 else 0
		p.Reflectance=if color==coal then 0.05 else 0
		p.Material=if color==cloth then Enum.Material.Fabric elseif color==glow or color==magic then Enum.Material.Neon else Enum.Material.SmoothPlastic
		p.Parent=model
		if parent then
			local joint=Instance.new(if pivot then "Motor6D" else "WeldConstraint")
			if pivot then
				joint.Name=name.."Motor"
				joint.C0=parent.CFrame:ToObjectSpace(pivot)
				joint.C1=frame:ToObjectSpace(pivot)
			end
			joint.Part0,joint.Part1=parent,p
			joint.Parent=p
		end
		return p
	end
	local function oval(name,size,frame,color,parent)
		return piece(name,size,frame,color,parent,nil,"Ball")
	end
	local function line(name,a,b,width,color,parent)
		return piece(name,V(width,width,(a-b).Magnitude+width*0.35),CFrame.lookAt((a+b)/2,b),color,parent)
	end
	-- Dos cuñas triangulares por panel, con la hipotenusa sobre el borde exterior.
	local function panel(a,b,c,parent)
		if (a-c).Magnitude>(b-c).Magnitude then a,b=b,a end
		if (a-b).Magnitude>(b-c).Magnitude then a,c=c,a end
		local back=(c-b).Unit
		local right=(c-a):Cross(b-a).Unit
		local up=back:Cross(right)
		local height=math.abs((b-a):Dot(up))
		for _,point in {b,c} do
			local sign=if point==b then 1 else -1
			local cf=CFrame.fromMatrix((a+point)/2,right*sign,up,back*sign)
			piece("Membrane",V(0.32,height,math.abs((point-a):Dot(back))),cf,membrane,parent,nil,"Wedge")
		end
	end
	local root=piece("HumanoidRootPart",V(4,6,3),F())
	root.Anchored=true
	model.PrimaryPart=root
	local torso=piece("Bodice",V(2.6,3.2,1.8),F(0,0.4,0),cloth,root,F(0,-1,0),"Ball")
	oval("Corset",V(2.4,1.8,1.83),F(0,-0.48,0),trim,torso)
	oval("Neck",V(1,1.1,1),F(0,1.95,0),skin,torso)
	oval("Brooch",V(0.32,0.42,0.18),F(0,1.68,-0.61),magic,torso)
	oval("Head",V(2,2,2),F(0,3,0),skin,torso)
	local locks=piece("Hair",V(3.8,7,2.2),F(0,0.8,1.13),hair,torso,F(0,3.9,0),"Ball")
	local eye=oval("ThirdEye",V(0.45,0.25,0.15),F(0,3.35,-1.02),glow,torso)
	local light=Instance.new("PointLight")
	light.Color,light.Range,light.Brightness=glow,12,2
	light.Parent=eye
	oval("Pupil",V(0.07,0.14,0.05),F(0,3.35,-1.1),trim,eye)
	for _,s in {-1,1} do
		local side=if s<0 then "L" else "R"
		local function P(x,h,z) return V(x*s,h,z) end
		line("Lash",P(0.19,3.36,-1.04),P(0.34,3.47,-0.98),0.05,glow,eye)
		oval("Eye",V(0.39,0.21,0.15),F(P(0.42,2.96,-0.89)),trim,torso)
		oval("Iris",V(0.15,0.16,0.09),F(P(0.42,2.96,-0.96)),magic,torso)
		line("Brow",P(0.22,3.07,-0.98),P(0.66,3.16,-0.78),0.055,trim,torso)
		piece("Ear",V(0.25,0.42,0.82),F(P(1.13,2.98,0))*A(0,-s*math.pi/2,0),skin,torso,nil,"Wedge")
		oval("Bang",V(0.63,1.95,0.8),F(P(0.83,3.4,-0.46))*A(0,0,s*0.46),hair,locks)
		oval("Lock",V(0.68,4.5,0.9),F(P(1.29,1.5,0.1))*A(0,0,s*0.13),hair,locks)
		local horn={P(0.7,3.42,0.1),P(1.33,4.17,0.1),P(1.45,4.62,0.1),P(1.2,5.17,0.12),P(1.34,5.68,0.15)}
		for i=1,4 do
			line("Horn",horn[i],horn[i+1],0.76-i*0.15,coal,torso)
			oval("HornJoint",V(1,1,1)*(0.76-i*0.15),F(horn[i]),coal,torso)
		end
		line("CorsetV",P(0,0.63,-0.91),P(1.07,1.27,-0.53),0.13,trim,torso)
		for i=1,3 do line("Lace",P(0.2,0.28-i*0.32,-0.92),P(-0.2,0.06-i*0.32,-0.91),0.045,magic,torso) end
		local arm=F(P(1.9,0.6,0))*A(0,0,s*0.45)
		oval("Arm",V(1.1,3.6,1.1),arm,skin,torso)
		oval("UpperSleeve",V(1.2,1.75,1.23),arm*F(0,0.52,0),cloth,torso)
		for i=1,8 do
			local cf=arm*F(0,-1,0)*A(0,i*math.pi/4,0)*F(0,0,0.61)*A(-0.26,0,0)
			piece("Bell",V(0.73,2.2,0.16),cf,cloth,torso)
			piece("Cuff",V(0.75,0.15,0.2),cf*F(0,-1.06,0),trim,torso)
		end
		oval("Hand",V(0.74,1,0.76),arm*F(0,-2.24,0),skin,torso)
		oval("Boot",V(0.84,4,0.9),F(P(0.62,-3.95,0)),trim,torso)
		piece("Toe",V(0.65,0.6,0.86),F(P(0.62,-5.93,-0.14))*A(math.pi,0,0),coal,torso,nil,"Wedge")
		local shoulder=P(1,1.5,1.6)
		local wing=piece("Wing"..side,V(0.2,0.2,0.2),F(shoulder),nil,torso,F(shoulder))
		local peak=P(3.8,5.45,1.7)
		local rim={shoulder,P(2.4,0,1.6),P(2.9,0.53,1.6),P(3.8,-0.8,1.6),P(4.45,0,1.6),P(5.5,-1.3,1.6),P(6.1,-0.6,1.6),P(7.45,-2.25,1.6),P(6.85,2.9,1.6)}
		for i=1,#rim-1 do panel(peak,rim[i],rim[i+1],wing) end
		for _,i in {1,2,4,6,8,9} do line("WingRib",peak,rim[i],0.21,coal,wing) end
		line("Claw",peak,P(3.35,6.15,1.7),0.21,coal,wing)
		for _,i in {3,5,7,9} do
			local mid=peak:Lerp(rim[i],0.46)-V(0,0,0.21)
			line("Vein",peak-V(0,0,0.21),mid,0.075,glow,wing)
			line("Vein",mid,rim[i]:Lerp(peak,0.12)-V(0,0,0.21),0.06,glow,wing)
			line("Vein",mid,mid+P(0.4,-0.85,0),0.05,glow,wing)
		end
		for row=1,2 do
			local parent=torso
			local tip=P(0.85,-1.8,1)
			for i,angle in (if row==1 then {94,109,53,113} else {120,112,151,68}) do
				local cf=F(tip)*A(0,0,s*math.rad(angle))
				parent=piece("Tail"..side..row.."_"..i,V(0.6,1.8,0.6),cf*F(0,-0.9,0),coal,parent,F(tip),"Ball")
				tip=(cf*F(0,-1.8,0)).Position
			end
		end
	end
	for i,d in {{4.2,2.2,3.8,-1.5},{5.8,2.6,5.2,-2.8},{7.4,3,6.6,-4.2}} do
		local layer=piece("Layer"..i,V(0.1,0.1,0.1),F(0,d[4],0),nil,torso,F(0,-0.65,0))
		for k=-7,8 do
			if i==1 or math.abs(k)>=i-1 then
				local a=k*math.pi/8
				local cf=F((d[1]/2-0.54)*math.sin(a),d[4],-(d[3]/2-0.54)*math.cos(a))*A(0,-a,0)*A(0.42,0,0)
				local width=d[1]*0.209
				piece("Pleat",V(width,d[2],0.22),cf,cloth,layer)
				piece("Hem",V(width,0.17,0.25),cf*F(0,-d[2]/2,0)*A(0,0,0.14*(-1)^k),trim,layer)
				if i==3 then piece("Torn",V(0.2,0.35+0.16*(k%2),width),cf*F(0,-1.62,0)*A(math.pi,math.pi/2,0),cloth,layer,nil,"Wedge") end
			end
		end
	end
	for _,name in {"Hover","Cast","Death"} do
		local a=Instance.new("Attachment")
		a.Name=name
		a.Position=if name=="Cast" then V(0,1,-1.8) else Vector3.zero
		a.Parent=root
		if name=="Death" then
			local e=Instance.new("ParticleEmitter")
			e.Name="Burst"
			e.Enabled=false
			e.Color=ColorSequence.new(glow,cloth)
			e.Speed=NumberRange.new(4,13)
			e.Lifetime=NumberRange.new(0.4,1.1)
			e.SpreadAngle=Vector2.new(180,180)
			e.Parent=a
		end
	end
	local hum=Instance.new("Humanoid")
	hum.RequiresNeck=false
	hum.BreakJointsOnDeath=false
	hum.AutoRotate=false
	hum.PlatformStand=true
	hum.MaxHealth=settings.Health
	hum.Health=settings.Health
	hum.DisplayName="Megicula"
	hum.Parent=model
	model:PivotTo(F(position))
	model:SetAttribute("IsBoss",true)
	model:SetAttribute("IsEnemy",true)
	model:SetAttribute("HeroDamageScale",settings.HeroDamageScale)
	script.Parent.Settings:Clone().Parent=model
	script.Parent.Brain:Clone().Parent=model
	model:AddTag("CurseQueen")
	return model
end
return Model
