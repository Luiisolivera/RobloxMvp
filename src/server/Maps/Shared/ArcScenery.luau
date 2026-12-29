--!strict
-- Las coordenadas de sala usan F hacia el fondo. Los marcos miran al interior.
local Core = require(script.Parent.NonLinearMapCore)
local Art = require(script.Parent.ArcLandmarks)
local part = Art.Piece
local M, V, C = Enum.Material, Vector3.new, CFrame.new
local A, R = CFrame.Angles, math.rad
local Scenery = {}

local function accents(biome: string, index: number)
	local t = Art.Themes[biome]
	local mix = ({0.05,0.42,0.18,0.58,0.32,0.74,0.1,0.02,0.5,0.27,0.16})[index]
	return t.glow:Lerp(t.storm,mix)
end

function Scenery.Corridor(parent: Instance, cf: CFrame, bay: any, offer: any, biome: string)
	local t = Art.Themes[biome]
	local boss = offer.TargetCategory=="Boss"
	local w = bay.Width
	local h = if boss then 22 else 17
	local accent = offer.AccentColor or t.glow
	local folder = Instance.new("Folder")
	folder.Name = "Passage_"..bay.Index
	folder.Parent = parent
	-- Se conserva la pasarela sólida y el disparador original bajo el umbral.
	local dark = t.rock:Lerp(Color3.new(),0.54)
	for _,s in {-1,1} do
		local base = cf*C(s*(w/2+2.5),0,0)
		part(folder,"Reveal",base*C(0,h/2,-12),V(4.8,h+2,20),t.rock,t.mat)
		part(folder,"Corbel",base*C(0,h-1,0),V(5.3,1.7,6),t.trim,M.Slate)
		part(folder,"Cap",base*C(0,h+4,0),V(6.5,1.2,6.7),t.pale,t.mat)
		local flag = part(folder,"Pennant",base*C(0,h-5,3),V(2.9,6,0.38),accent,M.Fabric)
		Core.TagSway(flag,"X",6,1.4,s,3)
		part(folder,"Lamp",base*C(0,h-0.5,3.8),V(1.8,2.6,1.7),accent,M.Neon)
		if boss then
			part(folder,"Buttress",base*C(s*4,11,0),V(5.4,23,8),t.rock,M.Slate)
			part(folder,"Seal",base*C(s*4,14,4.2),V(1,16,0.5),t.storm,M.Neon)
			part(folder,"Finial",base*C(s*4,25,0)*A(0,R(s*90),0),V(7,5,5),t.trim,M.Rock,true)
		end
	end
	part(folder,"EndWall",cf*C(0,h/2,-22),V(w+6,h+3,2),dark,M.Slate)
	for k=1,3 do
		local veil=part(folder,"Mist",cf*C(0,h/2,-4-k*4),V(w+0.6,h,0.32),t.trim:Lerp(dark,k/4),M.SmoothPlastic)
		veil.Transparency=0.83-k*0.13
	end
	local fog=Core.CreateAmbientEmitter(cf*C(0,2,-8),V(w,3,5),t.pale,t.trim,3,3,1,2,2,4,0.16)
	fog.Parent=folder
	local mist=fog:FindFirstChildWhichIsA("ParticleEmitter",true)
	if mist then
		mist.Texture="rbxasset://textures/particles/smoke_main.dds"
		mist.Transparency=NumberSequence.new(0.84,1)
	end
end

function Scenery.Build(stage: Model, chamber: Model, layout: any, biome: string, roundNum: number)
	local z = layout.Templates[chamber:GetAttribute("TemplateId")]
	local index = assert(table.find(layout.AllTemplateIds,z.Id))
	local boss = z.Category=="Boss"
	local t = Art.Themes[biome]
	local glow = accents(biome,index)
	local bossRound = layout.BOSS_ROUND
	stage:SetAttribute("BossRound",bossRound)
	stage:SetAttribute("IsBossRoom",boss)
	stage:SetAttribute("IsBeforeBoss",(not boss) and (roundNum >= bossRound - 1))
	local profile=layout.LightingPresets[z.LightingPreset]
	stage:SetAttribute("RoomDensity",if profile then profile.AtmosphereDensity else 0.3)
	local root=Instance.new("Folder")
	root.Name="Scenery"
	root.Parent=chamber
	local center=chamber:GetPivot()
	local half=(z.MaxX-z.MinX)/2
	local depth=(z.MaxF-z.MinF)/2
	local circle=z.Shape=="Circle"
	local function frame(x: number,f: number,yaw: number): CFrame
		return center*C(x,0,-f)*A(0,R(yaw),0)
	end
	-- Las paredes lejanas se interrumpen alrededor de la escultura y de cada salida.
	local function wall(cf: CFrame, width: number, high: boolean, j: number)
		if width<1 then return end
		local height=if high then 28+(j*5+index)%8 else 8.5+(j+index)%4
		local col=t.rock:Lerp(t.trim,((j*7+index)%5)*0.085)
		local thick=if biome=="Obito" then 6 else 12
		part(root,"Rampart",cf*C(0,height/2-2,0),V(width,height+2,thick),col,if t.mat==M.Grass then M.Rock else t.mat)
		part(root,"Coping",cf*C(0,height-0.35,0.5),V(width-0.12,1.62,thick+1.5),t.trim:Lerp(col,0.36),t.mat)
		if high then
			if biome=="Gaara" or biome=="Deidara" then
				for k=1,2 do
					part(root,"Strata",cf*C(0,5+k*6,5+k*0.7),V(width-0.4,2+k,3),col:Lerp(t.pale,k*0.14),t.mat)
				end
			elseif biome=="Obito" then
				local cap=part(root,"FreeBlock",cf*C(0,height+4,0),V(width*0.6,5,5),t.trim,M.Metal)
				Core.TagFloat(cap,1.1,0.65,0,j)
			elseif biome=="Naruto" or biome=="HidanKakuzu" then
				part(root,"Timber",cf*C(-width*0.33,height*0.48,6),V(2.3,height+1,2.5),t.rock,M.Wood)
				part(root,"Lintel",cf*C(0,height-5,6.3),V(width,1.5,2),t.trim,M.Wood)
			else
				local tooth = cf*C(width*0.18,height*0.53,5)*A(0,R(90),R((j%3-1)*8))
				part(root,"Ridge",tooth,V(7,height+3,math.min(width,8)),col:Lerp(t.pale,0.18),M.Rock,true)
			end
		end
		-- Remates propios del bioma, con ritmo distinto en cada variante del plano.
		local variant=(j+index)%4
		local function trimPiece(name: string,x: number,y: number,z: number,w: number,h: number,d: number,color: Color3,material: Enum.Material,tilt: number?,wedge: boolean?)
			return part(root,name,cf*C(x,y,z)*A(0,0,R(tilt or 0)),V(w,h,d),color,material,wedge)
		end
		if width>=9 and (high or variant==0) then
			local x=width*0.18
			if biome=="Kimimaro" then
				if not boss then
					for k=1,2 do
						local vine=trimPiece("Ivy",x-k*2.3,height-3-k,7.1,1.7,6+k*2,1.2,t.trim:Lerp(t.rock,k*0.24),M.Grass,k*5)
						Core.TagSway(vine,"Z",4,0.8,j+k,3)
					end
				end
			elseif biome=="Gaara" then
				trimPiece("Seat",0,2,6.9,width-0.6,4,5,t.trim,M.Sandstone)
				if high then
					trimPiece("Seat",0,5.3,6.7,width-0.8,3.1,3,t.pale,M.Sandstone)
					trimPiece("Shield",x,height-6,7.3,5,11,0.62,if variant%2==0 then t.rock else t.trim,M.Fabric)
					trimPiece("SunSeal",x,height-6,7.8,3,3,0.66,t.pale,M.Metal,45)
				end
			elseif biome=="Deidara" then
				trimPiece("Outcrop",-x,height*0.41,6.7,8,height*0.86,8,t.trim,M.Sandstone,4)
				trimPiece("Chalk",-x,height*0.82,6.7,9,2,9,t.pale,M.Limestone,4)
				trimPiece("Needle",x,height*0.36,6,6,height*0.82,6,t.rock,M.Rock,-8,true)
			elseif biome=="Naruto" then
				local roof=if variant%2==0 then t.trim else Color3.fromRGB(55,89,89)
				trimPiece("Eaves",0,height-3,6,width-0.9,2.4,6,roof,M.Slate,0,true)
				for k=-1,1 do
					trimPiece("Lattice",k*width/4,height*0.51,6.2,3.2,4,0.65,if k==variant-1 then glow else t.pale,if k==variant-1 then M.Neon else M.Wood)
				end
			elseif biome=="HidanKakuzu" then
				local h=if high then height+3 else height-4
				trimPiece("Trunk",x,h/2,6.8,2.2,h,2.3,t.rock,M.Wood,6)
				for k=1,3 do
					local canopy=trimPiece("RedMaple",x+k*2-5,h+k-3,6+k,17-k*3,3,10-k,t.trim:Lerp(t.pale,k*0.22),M.Grass,k*4)
					Core.TagSway(canopy,"Z",2,0.7,j+k,-3)
				end
				if high then trimPiece("Lantern",x,h-7,8,1.7,3,1.7,t.glow,M.Neon) end
			elseif biome=="Kabuto" then
				for k=1,3 do
					local len=height*(0.25+((k+variant)%3)*0.14)
					trimPiece("Stalactite",x-k*3,height-len/2,7,4,len,5,t.trim:Lerp(t.rock,0.46),M.Slate,180,true)
					local shard=trimPiece("Geode",x-k*3,2,7,1.8,5+k,2,if k==2 then t.storm else glow,M.Neon,15*k,true)
					Core.TagPulse(shard,0.38,0.72,0.84,j+k)
				end
			elseif biome=="Obito" then
				local mark=trimPiece("VoidLine",0,height-2,3.2,width*0.76,0.42,0.46,glow,M.Neon)
				Core.TagPulse(mark,0.39,0.88,0.8,j)
			else
				trimPiece("Crack",x,height/2,6.4,0.54,height*0.7,0.56,glow,M.Neon,9)
				trimPiece("Basalt",x+3,height*0.48,7,5,height+3,6,t.trim,M.Basalt,12,true)
				trimPiece("Basalt",x-4,height*0.35,6,4,height*0.84,5,t.rock,M.Basalt,-10,true)
			end
		end
	end
	if circle then
		local count=if boss then 24 else 16
		local radius=z.Radius+12
		local span=radius*2*math.tan(math.pi/count)
		for j=0,count-1 do
			local a=j*360/count
			local backLeft = a>=45 and a<90
			local gap=if boss then j==1 else (j==0 or j==count/4 or j==3*count/4 or a==45)
			if not gap then
				wall(center*A(0,R(a),0)*C(0,0,-radius),span+0.4,backLeft or a<45 or a>315 or a==90,j)
			end
		end
	else
		local function edge(side: string, base: CFrame, length: number, cutLeft: number, cutRight: number)
			local function section(lo: number,hi: number)
				if hi-lo<1 then return end
				local count=math.ceil((hi-lo)/29)
				local w=(hi-lo)/count
				for k=1,count do
					wall(base*C(lo+(k-0.5)*w,0,-12),w-0.15,side=="Front" or side=="Left",k+math.floor(lo))
				end
			end
			local lo,hi=-length+cutLeft,length-cutRight
			for _,bay in z.DoorBays do
				if Core.GetBaySide(bay)==side then
					local x=base:PointToObjectSpace(frame(bay.X-z.CenterX,bay.F-z.CenterF,0).Position).X
					section(lo,math.min(hi,x-bay.Width/2-5))
					lo=math.max(lo,x+bay.Width/2+5)
				end
			end
			section(lo,hi)
		end
		edge("Front",frame(0,depth,0),half+8,if boss then 0 else 26,0)
		edge("Left",frame(-half,0,90),depth+8,0,if boss then 0 else 26)
		edge("Right",frame(half,0,-90),depth+8,0,0)
		edge("Entry",frame(0,-depth,180),half+8,0,0)
	end
	local focus=if boss then frame(-math.max(29,half*0.26),depth-2,26) elseif circle then center*A(0,R(45),0)*C(0,0,-z.Radius-9) else frame(-half-2,depth+2,45)
	Art.Build(root,focus,biome,index,glow)
	-- Variaciones de silueta según la plantilla, también visibles a distancia de juego.
	local function detail(at: CFrame, name: string, x: number,y: number,z: number,w: number,h: number,d: number,col: Color3,material: Enum.Material,roll: number?)
		return part(root,name,at*C(x,y,z)*A(0,0,R(roll or 0)),V(w,h,d),col,material)
	end
	local feature = focus*C(-15,0,4)
	if index==1 then
		for k=1,3 do
			detail(feature,"Steps",k*2,k*1.4,1,6,2.8,6,t.trim:Lerp(t.pale,k/6),t.mat)
		end
	elseif index==2 then
		for k=-2,2 do
			local h=18+4*k
			detail(feature,"BrokenSpine",k*3,h/2,-1,2,h,3,t.pale,M.Slate,k*6)
		end
	elseif index==3 then
		for _,s in {-1,1} do
			local pennant=detail(focus,"Ribbon",s*17,21,6,3,16,0.45,t.trim,M.Fabric,s*6)
			Core.TagSway(pennant,"X",8,1.1,s,8)
			detail(focus,"Gilding",s*17,29,6,5,2,1.5,t.pale,M.Metal)
		end
	elseif index==4 then
		for k=1,7 do
			local stone=detail(focus,"OrbitShard",(k-4)*5,34+math.sin(k*0.8)*5,6,2,4,2,t.pale,M.Slate,k*11)
			Core.TagFloat(stone,0.9,0.75,0.22,k)
		end
	elseif index==5 then
		for k=1,4 do
			local cliff=focus*C(18-k*2,3*k,2)
			detail(cliff,"Fracture",0,2,0,9,5,10,t.rock:Lerp(t.trim,k/5),M.Rock,-k*4)
			detail(cliff,"Ore",0,2,5.2,4,0.5,0.5,glow,M.Neon,-k*4)
		end
	elseif index==6 then
		for k=1,5 do
			detail(focus,"RisingPillars",k*3-10,5+k,6,2,7+k*2,2,t.pale,M.Marble)
			detail(focus,"Inlay",k*3-10,10+k*2,6,2,1.5,2,glow,M.Neon)
		end
	elseif index==7 then
		-- Toldo del puesto de intercambio.
		for _,s in {-1,1} do detail(focus,"Post",s*8,7,10,1.2,14,1.2,t.rock,M.Wood) end
		for k=-3,3 do
			local cloth=if k%2==0 then t.pale else t.trim
			detail(focus,"Awning",k*3,14,10,2.98,0.7,10,cloth,M.Fabric)
			detail(focus,"Valance",k*3,13,15,2.98,2.2,0.5,cloth,M.Fabric)
		end
		detail(focus,"Counter",0,2,11,15,4,3,t.rock,M.Wood)
	elseif index==8 then
		for _,s in {-1,1} do
			detail(focus,"Shelter",s*4,6,9,1,14,9,t.trim,M.Fabric,s*37)
			detail(focus,"Blanket",s*3,1,11,4,1,6,t.pale,M.Fabric)
		end
	elseif index==9 then
		for k=-2,2 do
			local y=6-math.abs(k)
			detail(focus,"Votive",k*3,y/2,10,1.5,y,1.5,t.pale,M.Limestone)
			Core.TagPulse(detail(focus,"Flame",k*3,y+1,10,0.8,1.5,0.8,glow,M.Neon,12),0.15,0.5,2,k)
		end
	elseif index==10 then
		for j=-1,1 do
			local box=focus*C(j*6,0,10)*A(0,R(15*j),0)
			detail(box,"Chest",0,2,0,5,4,4,t.rock,M.Wood)
			detail(box,"Lid",0,4,0,5.3,1.2,4.4,t.trim,M.Wood)
			for _,s in {-1,1} do detail(box,"Binding",s*1.5,2.4,0,0.5,4.8,4.6,t.pale,M.Metal) end
		end
	end
	-- Islas de detalle en las orillas. La ruta central y los radios de aviso quedan limpios.
	local function vignette(at: CFrame, j: number)
		local function chip(name: string,x: number,y: number,z: number,w: number,h: number,d: number,col: Color3,mat: Enum.Material,roll: number?,wedge: boolean?)
			return part(root,name,at*C(x,y,z)*A(0,0,R(roll or 0)),V(w,h,d),col,mat,wedge)
		end
		local dark=t.rock:Lerp(t.trim,0.35)
		local warm=t.trim:Lerp(t.pale,0.36)
		chip("Shelf",0,0,0,10+j%3,0.62,5,dark,t.mat)
		chip("Flake",4,0,2,4,0.92,3,t.trim,t.mat)
		if biome=="Kimimaro" or biome=="HidanKakuzu" then
			for k=-2,2 do
				local leaf=chip("Frond",k*1.5,1.2+0.46*(2-math.abs(k)),0,0.92,3.6,1.3,if k%2==0 then warm else t.trim,M.Grass,-k*29)
				Core.TagSway(leaf,"Z",6,1.35,k+j,-1.4)
			end
			if biome=="HidanKakuzu" then
				chip("PaperSeal",4,2.2,2,1.6,3.6,0.5,t.pale,M.Fabric,8)
				chip("Wax",4,2.2,2.4,0.9,0.9,0.4,t.trim,M.Wood,45)
			else
				chip("Shoot",-4,1.8,1,1.2,3.5,1.4,t.pale,M.Limestone,17,true)
			end
		elseif biome=="Gaara" or biome=="Deidara" then
			chip("Dune",0,1.2,-0.3,9,2.5,6,warm,M.Sand,0,true)
			chip("Drift",3,0.84,2,6,1.85,4,t.trim,M.Sand,0,true)
			for k=1,3 do
				chip("Shale",k*2-6,0.56,k+1,1.6,1.2-k*0.16,1.8,if biome=="Gaara" then dark else t.pale,M.Sandstone,k*12)
			end
		elseif biome=="Kabuto" then
			for k=-1,1 do
				local h=5-math.abs(k)*1.8
				chip("Quartz",k*1.7,h/2,0,1.7,h,1.6,if k==0 then t.storm else t.pale,M.Glass,-k*25,true)
				local moss=chip("GlowCap",k*3,0.9,2,1,0.7,1.3,glow,M.Neon,k*16)
				Core.TagPulse(moss,0.14,0.55,1,j+k)
			end
		elseif biome=="Obito" then
			for k=1,3 do
				local stone=chip("DriftingTile",k*3-6,k,0,2.2,2.2,2.2,if k==3 then t.pale else t.trim,M.Metal,16*k)
				Core.TagFloat(stone,0.6,0.8,0.24,k+j)
			end
			chip("Seam",0,0.55,1.5,7,0.32,0.34,glow,M.Neon)
		else
			for k=1,3 do
				chip("Debris",3*k-7,1,0,3,2,2.5,if k==2 then t.trim else dark,M.Brick,7*k)
			end
			chip("Splinter",0,2.4,-1,10,1.2,1.8,t.rock,M.Wood,13)
			local coal=chip("Cinder",1,0.7,1.6,3,0.6,0.7,glow,M.Neon)
			Core.TagPulse(coal,0.22,0.6,1.4,j)
		end
	end
	local groups=if boss then (if biome=="Kimimaro" then 5 else 12) else 6
	for j=1,groups do
		local base: CFrame
		if circle or boss then
			local angle=R((j-0.5)*360/groups)
			base=center*A(0,angle,0)*C(0,0,-math.min(half,depth)+6)
		else
			local s=if j%2==0 then 1 else -1
			base=if j<=2 then frame(s*(half-6),-depth*0.54,s*-85)
				elseif j<=4 then frame(s*(half-6),depth*0.56,s*-98)
				else frame(s*half*0.61,-depth+5,175+s*12)
		end
		local rel=center:PointToObjectSpace(base.Position)
		if not Core.IsNearDoorBay(z.DoorBays,rel.X+z.CenterX,z.CenterF-rel.Z) then
			vignette(base*A(0,R((index*j)%17-8),0),j)
		end
	end
	-- Apoyos lejanos fuera del recinto y del paso de las puertas.
	if biome~="Obito" and not boss then
		for _,s in {-1,1} do
			local foot=frame(s*(half+32),depth+33,-s*36)
			for k=1,3 do
				local height=12+(index*5+k*11)%23
				local mass=foot*C((k-2)*19,height/2-5,-k*5)
				part(root,"Horizon",mass,V(23,height+4,28),t.rock:Lerp(t.trim,k/6),M.Rock)
				part(root,"Ledge",mass*C(0,height/2+3,0),V(19,3,23),t.trim,t.mat)
				part(root,"Talus",mass*C(0,-height/4,14),V(19,height*0.63,14),t.rock,M.Rock,true)
			end
		end
	end
	-- Una corriente visible desde la entrada sigue la dirección de avance.
	-- Solo añade un emisor, incluso con los tres pasillos abiertos.
	local dust = biome=="Gaara" or biome=="Deidara"
	local ember = biome=="HidanKakuzu" or biome=="Madara" or biome=="Naruto"
	local entry = frame(0,z.EntryF-z.CenterF+7,0)
	local breeze = Core.CreateAmbientEmitter(entry*C(0,if dust then 1.5 else 5,0),
		V(38,3,17),if ember then t.pale else glow,t.trim,5,if dust then 3.5 else 0.48,0.8,1.8,2.4,4,0.32)
	breeze.Name="EntryBreeze"
	local breezeFx=breeze:FindFirstChildWhichIsA("ParticleEmitter",true)
	if breezeFx then
		if dust then breezeFx.Texture="rbxasset://textures/particles/smoke_main.dds" end
		breezeFx.ZOffset=-2
		breezeFx.Transparency=NumberSequence.new(if dust then 0.89 else 0.71,1)
		breezeFx.Acceleration=if dust then V(4,0,-1) elseif ember then V(1.2,-1,-1.5) else V(-0.3,0.28,-0.6)
		breezeFx.RotSpeed=NumberRange.new(-90,90)
	end
	breeze.Parent=root
	-- Marcas bajas de la ruta, con el ancho del paso original intacto.
	if not (boss and biome=="Kimimaro") then
		for _,s in {-1,1} do
			for k=1,4 do
				local at=entry*C(s*(12+0.55*k),0,10-k*4)*A(0,R(s*(index+k)*3),0)
				local stone=part(root,"Waystone",at,V(2.4,0.46,2.6),t.rock:Lerp(t.pale,0.29+0.08*(k%3)),M.Slate)
				if k%2==1 then
					local inlay=part(root,"TrailInlay",stone.CFrame*C(0,0.35,0),V(0.6,0.28,1.35),glow,M.Neon)
					Core.TagPulse(inlay,0.36,0.8,1.2,k*0.6)
				end
			end
		end
	end
	-- Solo los adornos de Props pierden colisión. Piso, marcadores y barreras están en otras carpetas.
	local props=chamber:FindFirstChild("Props")
	if props then
		for _,v in props:GetDescendants() do
			if v:IsA("BasePart") then Core.MarkDecorative(v) end
		end
	end
	local lights=0
	for _,v in chamber:GetDescendants() do
		if v:IsA("BasePart") and v.Transparency < 0.8 and v.Position.Y > center.Position.Y+2.5
			and not v:IsDescendantOf(root) and not v:FindFirstAncestor("MossyEarthMound") then
			v:AddTag("ArcOccluder")
		end
		if v:IsA("PointLight") and v.Enabled then
			lights+=1
			v.Brightness=math.min(0.9,v.Brightness)
		end
	end
	local positions={focus*C(0,3.5,7),frame(-half*0.65,-depth+6,0),frame(half*0.69,depth-5,0),frame(-half+4,depth*0.51,0)}
	if boss then
		positions={}
		for k=1,math.min(5,7-lights) do
			local angle=R(22+360*(k-1)/math.min(5,7-lights))
			table.insert(positions,frame((half-6)*math.sin(angle),(depth-6)*math.cos(angle),0))
		end
	end
	for k,base in positions do
		if not boss and lights>=5 then break end
		if circle and not boss and k>1 then base=center*A(0,R(45+k*90),0)*C(0,0,-z.Radius+3) end
		local height=if boss then 7 else 3.5
		part(root,"Foot",base*C(0,height/2,0),V(2.7,height,2.7),t.rock,M.Slate)
		local lamp=part(root,"Beacon",base*C(0,height+1,0),V(2.1,2,2.1),glow,M.Neon)
		part(root,"Shade",base*C(0,height+2.4,0),V(3.3,0.84,3.3),t.trim,t.mat)
		local light=Instance.new("PointLight")
		light.Range,light.Brightness,light.Color=22,0.84,glow
		light.Parent=lamp
		lights+=1
	end
end

return Scenery
