--!strict
-- Siluetas originales por bioma. El origen de cada escultura está en su base.
local Core = require(script.Parent.NonLinearMapCore)
local M = Enum.Material
local V, A, R = Vector3.new, CFrame.Angles, math.rad
local TAU = math.pi * 2
local function tone(hex: string): Color3
	return Color3.fromHex(hex)
end

local function palette(rock: string, trim: string, pale: string, glow: string, storm: string, mat: Enum.Material)
	return {rock=tone(rock), trim=tone(trim), pale=tone(pale), glow=tone(glow), storm=tone(storm), mat=mat}
end

type Theme = typeof(palette("","","","","",M.Rock))
local themes = {
	Kimimaro = palette("465946","8fac68","eee7cd","ffe89c","a4ecdd",M.Grass),
	Gaara = palette("985839","cf8f4c","f2ce89","ffdc75","ff883b",M.Sandstone),
	Deidara = palette("883d32","c66740","ffedd3","ffbc61","ff6848",M.Sandstone),
	HidanKakuzu = palette("38282c","99382b","e98642","ffd28a","ff3946",M.Wood),
	Naruto = palette("53494c","a75a42","dcb88d","ffab64","c691ff",M.Brick),
	Kabuto = palette("313447","50796b","97c8a0","50f6bd","bb84ff",M.Slate),
	Obito = palette("202536","475267","8594ac","86e7ff","ff824e",M.Metal),
	Madara = palette("392f38","805042","c39775","ff7945","ff284e",M.Basalt),
} :: {[string]: Theme}


local function piece(parent: Instance, name: string, cf: CFrame, size: Vector3, color: Color3, mat: Enum.Material, wedge: boolean?): BasePart
	local p: BasePart = if wedge then Core.MakeWedge(size,cf) else Core.MakePart(size,cf)
	p.Name, p.Material, p.Color = name, mat, color
	Core.MarkDecorative(p)
	p.Parent = parent
	return p
end

local function build(parent: Instance, cf: CFrame, biome: string, index: number, tint: Color3)
	local t = themes[biome]
	local rock, trim, pale, glow = t.rock, t.trim, t.pale, tint
	local boss = index == 11
	local model = Instance.new("Model")
	model.Name = "Landmark_"..biome
	model.WorldPivot = cf
	model.Parent = parent
	local function block(name: string, x: number,y: number,z: number, w: number,h: number,d: number, color: Color3, mat: Enum.Material?, roll: number?, yaw: number?, wedge: boolean?)
		return piece(model,name,cf*CFrame.new(x,y,z)*A(0,R(yaw or 0),R(roll or 0)),V(w,h,d),color,mat or M.Slate,wedge)
	end
	local function rod(name: string, a: Vector3,b: Vector3, width: number, depth: number, color: Color3, mat: Enum.Material?)
		local at = CFrame.lookAt((a+b)*0.5,b,Vector3.zAxis)
		return piece(model,name,cf*at,V(width,depth,(a-b).Magnitude+0.18),color,mat or M.Slate)
	end
	local function ring(y: number, z: number, radius: number, width: number, color: Color3, mat: Enum.Material, count: number, gap: number?)
		for j=1,count do
			local a = j*TAU/count
			if not gap or j%gap ~= 0 then
				block("Arc",math.sin(a)*radius,y+math.cos(a)*radius,z,2*radius*math.tan(math.pi/count)-0.16,width,width*1.2,color,mat,-math.deg(a))
			end
		end
	end
	local function spire(x: number, z: number, h: number, w: number, lean: number, col: Color3)
		local f=cf*CFrame.new(x,-1,z)*A(0,0,R(lean))
		piece(model,"Column",f*CFrame.new(0,h*0.35,0),V(w,h*0.70,w*0.82),col,M.Rock)
		piece(model,"Facet",f*CFrame.new(0,h*0.84,0)*A(0,R(90),0),V(w*0.78,h*0.32,w*0.94),col:Lerp(pale,0.14),M.Slate,true)
		piece(model,"Vein",f*CFrame.new(-w*0.18,h*0.48,w*0.42),V(w*0.13,h*0.36,0.32),glow,M.Neon)
	end
	-- Estratos desplazados para que las figuras tengan apoyo aun en salas circulares.
	for k=0,2 do
		block("Plinth",k-1,k*1.55-1,-1,36-k*4,2.9-k*0.28,18-k*2,rock:Lerp(trim,k*0.21),M.Rock,0,k*4)
	end
	if biome=="Kimimaro" then
		local ivory=pale:Lerp(trim,0.18)
		local function rib(x: number,s: number,h: number,z: number)
			local a,b,c,d=V(x,2,z),V(x+s*3,h*0.36,z),V(x+s*1.5,h*0.74,z),V(x-s*5,h*0.94,z)
			rod("BoneRoot",a,b,5,5,ivory,M.Limestone)
			rod("Rib",b,c,4,4.2,pale,M.Limestone)
			rod("Crown",c,d,3,3.4,pale,M.Limestone)
			block("Fang",d.X-s*2,d.Y+1,z,3,3.1,6,pale,M.Limestone,s*18,-90*s,true)
			block("Joint",b.X,b.Y,z,5.6,2.4,5.7,ivory,M.Limestone,8*s)
		end
		for _,s in {-1,1} do
			rib(12*s,s,if index==5 and s==1 then 18 else 31+(index*3+s*3)%9,-2)
			if boss or index==2 or index==4 then rib(8*s,s,23+s*2,4) end
			for k=1,4 do
				local leaf=block("Fern",s*(7+k*1.8),4+k,6-k,2,7+k,3,trim:Lerp(rock,k*0.12),M.Grass,-s*(80-k*14))
				Core.TagSway(leaf,"Z",4,1.2,k+s,-4)
			end
		end
		if index==1 or index==8 or boss then
			rod("Stem",V(0,2,0),V(0,20,0),2,2,trim,M.Wood)
			for k=1,8 do
				local a=k*TAU/8
				block("Petal",6*math.sin(a),21+6*math.cos(a),k%2*1.8,4.6,10,2.6,if k%2==0 then pale else ivory,M.SmoothPlastic,-k*45)
			end
			Core.TagPulse(block("Pollen",0,21,3,5,5,3,glow,M.Neon,45),0.04,0.34,1.5,0)
		elseif index==6 or index==7 then
			for j=-1,1 do
				local h=24+j*6
				block("Bamboo",j*5,h/2,1,3,h,3,trim,M.Wood)
				for k=1,3 do block("Node",j*5,h*k/4,1,3.6,1,3.6,ivory,M.Limestone) end
			end
		else
			for j=-1,1 do spire(j*5,0,if j==0 then 30 else 13+index,4,j*8,ivory) end
			if index==3 or index==9 then ring(20,4,9,1.2,glow,M.Neon,14) end
		end
	elseif biome=="Gaara" then
		-- Anillos del graderío y reloj solar. El viento entierra la parte inferior.
		for _,s in {-1,1} do
			local h=if index==2 and s==1 then 13 else 22+index%4*3
			for tier=0,3 do
				block("Stand",s*(13+tier*1.8),4+tier*3,-tier*2,12,5,8,trim:Lerp(pale,tier*0.16),M.Sandstone,0,-s*22)
			end
			block("Tower",s*12,h/2,-3,6,h,7,trim,M.Sandstone)
			for k=0,2 do block("Cornice",s*12,h-2+k*1.4,-3,7+k,1.55,8+k,pale:Lerp(rock,k*0.2),M.Sandstone) end
			local cloth=block("Standard",s*12,h-8,1,3.5,11,0.55,rock,M.Fabric)
			Core.TagSway(cloth,"X",7,1.3,s,5)
			block("Drift",s*8,5,6,7,7,17,trim:Lerp(pale,0.6),M.Sand,0,s*90,true)
		end
		if index==3 or index==5 or index==8 then
			for j=-2,2 do
				local h=32-math.abs(j)*6
				block("SandWave",j*5,h/2,-2,5.3,h,7,pale:Lerp(trim,0.12*(j+2)),M.Sand,-12)
				Core.TagFloat(block("BlownSand",j*5+4,h+2,1,4,1.3,3,glow,M.Sand,24),1.1,1,0.14,j)
			end
		else
			block("Architrave",0,23,-2,30,4,6,trim,M.Sandstone)
			ring(28,2,if boss then 15 else 10,2.6,pale,M.Sandstone,16,if index==2 then 4 else nil)
			block("Sun",0,28,2,2.6,14,14,glow,M.Neon,0,90).Shape=Enum.PartType.Cylinder
			if boss or index==4 or index==9 then
				for j=1,12 do block("Ray",18*math.sin(j*TAU/12),28+18*math.cos(j*TAU/12),2,1.4,6,2,glow,M.Metal,-j*30) end
			end
		end
	elseif biome=="Deidara" then
		-- Contraste entre cortes de la cantera y el esmalte de aves de arcilla.
		for j=-1,1 do
			local h=if j==0 then 16 else 10+(j+index)%4*3
			for k=0,2 do
				block("Mesa",j*11,k*h/3+h/6,-1,12-k*1.4,h/3+0.5,12-k,rock:Lerp(trim,0.25+k*0.35),M.Sandstone,0,j*12+k*4)
			end
		end
		if index==2 or index==3 or index==6 or index==10 then
			for j=-2,2 do spire(j*6,j%2*4,34-math.abs(j)*5,5,-j*12,pale) end
			ring(28,7,9,1.6,glow,M.Neon,12,3)
		else
			local y=if boss then 35 else 27
			block("Breast",0,y,2,8,7,13,pale,M.SmoothPlastic,-6)
			block("Head",0,y+4,9,5,5,6,pale,M.SmoothPlastic)
			block("Beak",0,y+3,14,3,3,5,trim,M.Sandstone,0,180,true)
			for _,s in {-1,1} do
				block("Eye",s*2.5,y+4.4,10,0.5,1,1,rock,M.Glass)
				rod("Wing",V(s*2,y,1),V(s*20,y+9,-3),4,8,pale,M.SmoothPlastic)
				for k=1,5 do
					block("Quill",s*(5+k*3.5),y+1+k*1.9,-5,4.2,3.2,10+k,pale:Lerp(trim,k*0.038),M.Limestone,s*25,-s*14,true)
				end
				block("Tail",s*3,y-1,-10,4,3,13,pale,M.SmoothPlastic,0,-s*18)
			end
			for k=1,4 do Core.TagFloat(block("ClayChip",k*5-13,y-10,k,2,2,2,pale,M.Limestone,35),2,1,0.26,k) end
		end
	elseif biome=="HidanKakuzu" then
		for _,s in {-1,1} do
			local h=if index==3 and s==-1 then 15 else 29+s*2
			block("Maple",s*12,h/2,-2,4,h,5,rock,M.Wood,-s*6)
			for j=0,2 do
				local crown=block("Autumn",s*(14+j*3),h+j*3,-2-j*2,17-j*3,5,14-j,trim:Lerp(pale,j*0.28),M.Grass,0,s*j*16)
				Core.TagSway(crown,"Z",2,0.8,j+s,-3)
			end
			for j=1,4 do
				rod("Thread",V(s*14,h-j*3,2),V(-s*14,7+j*3,1),0.33,0.3,tone("161321"),M.Fabric)
			end
		end
		if index==4 or index==7 or index==8 then
			for j=0,1 do
				block("Crossbar",0,22+j*5,3,34+j*7,2.6,5,trim,M.Wood)
				block("Beam",j*17-8.5,12,3,3,24,3,trim,M.Wood)
			end
			for j=-2,2 do block("Votive",j*3,18,4,1.6,4,0.5,pale,M.Fabric,j*6) end
		else
			local r=if boss then 16 else 11
			ring(20,4,r,2,trim,M.Wood,18)
			ring(20,5.2,r,0.68,glow,M.Neon,18,if index==3 then 3 else nil)
			local a=V(-0.86*r,20+r/2,6)
			local b=V(0.86*r,20+r/2,6)
			local c=V(0,20-r,6)
			for _,pair in {{a,b},{b,c},{c,a}} do rod("Ritual",pair[1],pair[2],0.85,0.85,glow,M.Neon) end
		end
	elseif biome=="Naruto" then
		-- La onda de choque deja hastiales abiertos y vigas inclinadas hacia afuera.
		for _,s in {-1,1} do
			local h=if index==4 or index==6 or boss then 13+s*5 else 26+s*(index%6)
			for j=0,1 do
				block("Facade",s*12,h*(j+0.5)/2,-3,11,h/2-0.2,11,pale:Lerp(rock,j*0.23),M.Concrete)
				block("Balcony",s*12,h*(j+1)/2,-2,13,1.5,14,rock,M.Wood)
				for k=-1,1 do
					block("Window",s*12+k*3,h*(j+0.54)/2,2.7,2,h*0.24,0.46,if (index+k+j)%3==0 then glow else rock,if (index+k+j)%3==0 then M.Neon else M.Wood)
				end
			end
			for _,side in {-1,1} do
				block("Roof",s*12,h+2,-3+side*4,16,5,8,trim,M.Slate,0,if side==1 then 180 else 0,true)
			end
			block("Ridge",s*12,h+4.6,-3,17,1.4,1.3,rock,M.Slate)
			block("Beam",s*6,h/2,5,1.2,h+6,1.4,rock,M.Wood,-s*19)
		end
		if index==6 or index==4 or boss then
			for j=1,3 do ring(26,0,5*j,1.45,if j==2 then pale else t.storm,M.Neon,16,if boss then nil else 4) end
			for j=-2,2 do
				Core.TagFloat(block("Rubble",j*7,38-math.abs(j)*6,5,4,3,4,rock,M.Brick,j*22),1.2,0.75,j*0.12,j)
			end
		else
			block("Bridge",0,16,0,18,3,9,trim,M.Wood)
			block("Bell",0,11,1,6,7,6,rock,M.Metal)
			block("Clapper",0,7,1,3,3,3,glow,M.Metal)
		end
	elseif biome=="Kabuto" then
		-- Fósil de serpiente entre cristales facetados y estalactitas.
		for _,s in {-1,1} do
			for j=1,3 do spire(s*(5+j*3),j-3,13+j*6+s,4,-s*10,if j==2 then t.storm else trim) end
		end
		if index==2 or index==5 or index==10 then
			for j=-1,1 do spire(j*5,2,41-math.abs(j)*11,6,-j*13,if j==0 then pale else trim) end
			ring(23,7,10,1.4,glow,M.Neon,12,3)
		else
			local prev=V(0,3,3)
			for j=1,10 do
				local nextPoint=V(6*math.sin(j*math.pi/5),3+j*3,3)
				rod("Coil",prev,nextPoint,6.8,6,if j%2==0 then trim else trim:Lerp(pale,0.36),M.Marble)
				prev=nextPoint
			end
			block("Cobra",0,34,5,14,7,11,pale,M.Marble)
			block("Mouth",0,30,8,11,2.6,7,rock,M.Slate)
			for _,s in {-1,1} do
				block("Eye",s*4,34,10.6,3,1,0.6,glow,M.Neon,s*16)
				block("Fang",s*4,27,10,2,7,2,pale,M.Marble,s*5,0,true)
				block("Hood",s*7,29,0,6,18,4,trim,M.Marble,-s*24)
			end
		end
	elseif biome=="Obito" then
		local n=if boss then 32 else 19
		for j=1,n do
			local r=3+15*j/n
			local a=j*TAU*(if index==6 or boss then 2 else 1.25)/n
			local size=2.4+3*j/n
			local x,y=math.cos(a)*r,math.sin(a)*r
			if index==2 or index==5 or index==7 then
				x=math.floor((j-1)/5)*8-12
				y=(j-1)%5*7-14+x/4
			end
			local prism=block("Orbit",x,23+y,j%3*3,size,size,7,if j%5==0 then glow else trim:Lerp(pale,j%4*0.16),if j%5==0 then M.Neon else M.Metal,math.deg(a),j*9)
			Core.TagFloat(prism,1,0.65,0.1,j*0.31)
		end
		ring(23,-5,19,1.9,trim,M.Metal,16,4)
		local eye=block("Rift",0,23,-1,1,9,9,t.storm,M.Neon,0,90)
		eye.Shape=Enum.PartType.Cylinder
		Core.TagPulse(eye,0.18,0.68,1,0)
	elseif biome=="Madara" then
		for _,s in {-1,1} do
			spire(s*11,-3,24+s*4,9,-s*14,rock)
			for k=1,3 do
				rod("Root",V(s*17,3,k*2),V(s*(14-k*4),8+k*4,-4),3.8,3,trim:Lerp(rock,k/4),M.Wood)
			end
		end
		if index==2 or index==7 or index==10 then
			for j=-1,1 do
				local x=j*8
				block("Blade",x,15,2,4,28,2,pale,M.Metal,-j*12)
				block("Guard",x+j*3,27,2,12,3,3,rock,M.Metal,-j*12)
				block("Grip",x+j*4,33,2,2,11,2,trim,M.Wood,-j*12)
			end
		elseif boss or index==4 or index==9 then
			local radius=if boss then 18 else 12
			local moon=block("Eclipse",0,31,0,3,radius*2,radius*2,t.storm,M.Neon,0,90)
			moon.Shape=Enum.PartType.Cylinder
			for j=1,2 do
				local halo=block("Corona",0,31,-2-j,0.5,2*radius+j*7,2*radius+j*7,glow,M.Neon,0,90)
				halo.Shape=Enum.PartType.Cylinder
				halo.Transparency=0.85+j*0.05
			end
			ring(31,2,radius*0.72,1.2,rock,M.Slate,18,6)
			for j=-1,1 do block("Cloud",j*10,22+j*4,5+j,19,1.9,3,rock,M.Slate,2) end
		else
			for j=-1,1 do
				local x=j*11
				local meteor=block("Meteor",x,34-math.abs(j)*12,3,12,12,11,rock,M.Basalt,35,j*12)
				Core.TagFloat(meteor,1.4,0.52,0.17,j)
				block("Lava",x,16,3,1,12,1,glow,M.Neon,-j*18)
			end
		end
	end
end

return {Build=build, Themes=themes, Piece=piece}
