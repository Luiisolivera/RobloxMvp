--!strict
local run = game:GetService("RunService")
if not run:IsStudio() then return end
local player = game:GetService("Players").LocalPlayer
local input = game:GetService("UserInputService")
local gui = Instance.new("ScreenGui")
gui.Name="Atlas"
gui.ResetOnSpawn=false
gui.Parent=player:WaitForChild("PlayerGui")

local rgb=Color3.fromRGB
local dark,slate,white,muted,mint,gold=rgb(15,23,34),rgb(36,49,66),rgb(236,242,248),rgb(162,184,206),rgb(100,231,197),rgb(255,191,102)
local function corner(obj: Instance,r: number)
	local u=Instance.new("UICorner")
	u.CornerRadius=UDim.new(0,r)
	u.Parent=obj
end
local panel=Instance.new("Frame")
panel.Size=UDim2.fromOffset(338,644)
panel.Position=UDim2.fromOffset(14,8)
panel.BackgroundColor3=dark
panel.Parent=gui
corner(panel,16)
local scale=Instance.new("UIScale")
scale.Parent=panel
local function label(y: number,text: string,size: number,color: Color3)
	local l=Instance.new("TextLabel")
	l.Size=UDim2.fromOffset(306,24)
	l.Position=UDim2.fromOffset(16,y)
	l.BackgroundTransparency=1
	l.TextColor3=color
	l.TextXAlignment=Enum.TextXAlignment.Left
	l.Font=Enum.Font.GothamBold
	l.TextSize=size
	l.Text=text
	l.Parent=panel
	return l
end
local function button(x: number,y: number,w: number,text: string,fn: ()->())
	local b=Instance.new("TextButton")
	b.Name=text
	b.Text=text
	b.Position=UDim2.fromOffset(x,y)
	b.Size=UDim2.fromOffset(w,30)
	b.Font=Enum.Font.GothamMedium
	b.TextSize=13
	b.TextColor3=white
	b.BackgroundColor3=slate
	b.Parent=panel
	corner(b,7)
	b.Activated:Connect(fn)
	return b
end
local function paint(b: TextButton,active: boolean,color: Color3)
	b.BackgroundColor3=if active then color else slate
	b.TextColor3=if active then dark else white
end

label(12,"ATLAS   /   ARCO NINJA",16,mint)
local status=label(39,"Conectando con Studio…",13,white)
status.TextTruncate=Enum.TextTruncate.AtEnd
local toggle=button(244,10,78,"Ocultar",function() panel.Visible=false end)
local reopen=button(14,10,110,"Ver panel",function() panel.Visible=true end)
reopen.Parent=gui
reopen.Visible=false
panel:GetPropertyChangedSignal("Visible"):Connect(function() reopen.Visible=not panel.Visible end)

local state: any=nil
local busy=false
local control=require(script.Parent:WaitForChild("CameraController"))
local aim=require(script.Parent:WaitForChild("InputController"))
local movement=require(script.Parent:WaitForChild("PlayerMovement"))
local movementConfig=require(game.ReplicatedStorage.Shared.MovementConfig)
movement.Start(player)
local follow: Vector3?=nil
local view=4
local yaw,zoom=0,1
local function cameraUpdate(dt: number)
	local cam=workspace.CurrentCamera
	if not cam then return end
	scale.Scale=math.min(1,(gui.AbsoluteSize.Y-18)/644,gui.AbsoluteSize.X/640)
	if not state then return end
	if view==4 then
		local char=player.Character
		local root=char and char:FindFirstChild("HumanoidRootPart")
		if not root or not root:IsA("BasePart") then return end
		local pos=root.Position
		local prev=follow
		local focus=if prev and (pos-prev).Magnitude<45 then prev:Lerp(pos,math.clamp(dt*control.Smoothness,0,1)) else pos
		follow=focus
		local touch=input.PreferredInput==Enum.PreferredInput.Touch
		local point=if touch then nil else aim.GetGroundAimPoint(root,pos.Y-2.8)
		control.UpdateLookAhead(dt,pos,point,touch)
		cam.CameraType=Enum.CameraType.Scriptable
		cam.FieldOfView=control.DefaultFieldOfView
		cam.CFrame=control.ComputeCameraCFrame(focus,cam.ViewportSize,touch)
		cam.Focus=CFrame.new(focus)
		return
	end
	local target=state.center+Vector3.new(0,6,0)
	local offset=Vector3.new(42,58,42)
	local fov=32
	if view==1 then
		offset=Vector3.new(100,134,116)*math.max(0.8,state.extent/124)
		fov=53
	elseif view==2 then
		target=state.entry
	else
		target=state.exit+Vector3.new(if state.boss then -14 else 0,9,if state.boss then 26 else 6)
		offset=Vector3.new(39,52,92)
		fov=if state.boss then 56 else 42
	end
	cam.CameraType=Enum.CameraType.Scriptable
	cam.FieldOfView=fov
	local pos=target+CFrame.Angles(0,math.rad(yaw),0):VectorToWorldSpace(offset)*zoom
	local cf=CFrame.lookAt(pos,target)
	local margin=if panel.Visible then (14+338*scale.Scale)*0.5 else 0
	local shift=margin*2*(pos-target).Magnitude*math.tan(math.rad(fov/2))/math.max(cam.ViewportSize.Y,1)
	cam.CFrame=cf*CFrame.new(-shift,0,0)
	cam.Focus=CFrame.new(target)
end
run:BindToRenderStep("AtlasCamera",Enum.RenderPriority.Camera.Value+1,cameraUpdate)
input.InputBegan:Connect(function(key,processed)
	if not processed and key.KeyCode==Enum.KeyCode.H then panel.Visible=not panel.Visible end
end)
local remote=game.ReplicatedStorage:WaitForChild("ArcPreview",20) :: RemoteFunction
if not remote then status.Text="Servidor no disponible. Revisa Salida." return end
local catalog=remote:InvokeServer()
local atmosphere=require(script.Parent:WaitForChild("ZabuzaAtmosphereController"))
atmosphere.Start()
require(script.Parent:WaitForChild("MapAmbientController")).Start()

local mapButtons,roomButtons,phaseButtons,views={},{},{},{}
local selected=1
local phases={"Intro","Phase1","Phase2","Victory","Reset"}
local names={"Intro","Fase 1","Fase 2","Victoria","Reiniciar"}
local function updatePhase()
	local stage=state and workspace:FindFirstChild(state.id.."Stage")
	local phase=stage and stage:GetAttribute("BossFightState")
	for i,b in phaseButtons do paint(b,state and state.boss and phase==phases[i],gold) end
end
local function pickView(i: number)
	view,yaw,zoom=i,0,1
	follow=nil
	for j,b in views do paint(b,j==i,mint) end
end
local function load(m: number,index: number,phase: string?)
	if busy then return end
	busy=true
	local map=catalog[m]
	status.Text="Preparando "..mapButtons[m].Text.."…"
	local ok,result=pcall(function() return remote:InvokeServer(map.id,index,phase) end)
	busy=false
	if not ok or not result or result.error then
		status.Text="Error de carga · Reintenta o revisa Salida"
		warn(result)
		return
	end
	local keep=phase and state and state.boss and selected==m
	selected,state=m,result
	local room=map.rooms[state.index]
	status.Text=room.name
	for i,b in mapButtons do paint(b,i==m,mint) end
	for i,b in roomButtons do paint(b,i==state.index,if map.rooms[i].kind=="Boss" then gold else mint) end
	if not keep then pickView(if view==4 then 4 elseif phase then 3 else 1) end
	atmosphere.ApplyServerState({Phase="Preview",InRun=true,UniverseId="Naruto",ArcStageId=map.id,Round=state.round,TotalRounds=state.total})
	updatePhase()
end

label(69,"01    MAPA",12,muted)
for i,map in catalog do
	local title=({Naruto="Pain",HidanKakuzu="Hidan / Kakuzu"} :: {[string]:string})[map.id] or map.id
	mapButtons[i]=button(16+(i-1)%3*104,96+math.floor((i-1)/3)*36,98,title,function() load(i,1) end)
end
label(208,"02    SALAS DE COMBATE",12,muted)
label(274,"EVENTOS",12,muted)
for i,room in catalog[1].rooms do
	local x,y,w=16+(i-1)*52,236,46
	if room.kind=="Event" then x,y,w=16+(i-7)*52,301,46 end
	if room.kind=="Boss" then x,y,w=224,301,98 end
	roomButtons[i]=button(x,y,w,if room.kind=="Boss" then "Arena" else tostring(i),function() load(selected,i) end)
end
label(345,"03    JEFE   /   IR A LA ARENA",12,gold)
for i,phase in phases do
	local x=if i<=3 then 16+(i-1)*104 else 16+(i-4)*156
	phaseButtons[i]=button(x,373+(if i<=3 then 0 else 36),if i<=3 then 98 else 150,names[i],function() load(selected,1,phase) end)
end
label(454,"04    CÁMARA",12,muted)
for i,name in {"General","Entrada","Salida"} do
	views[i]=button(16+(i-1)*104,481,98,name,function() pickView(i) end)
end
local function adjust(delta: number)
	if view==4 then
		control.AdjustZoom(delta)
	else
		zoom=math.clamp(zoom+delta,0.28,2)
	end
end
local function rotate(delta: number)
	if view==4 then pickView(1) end
	yaw+=delta
end
button(16,518,72,"−",function() adjust(0.12) end)
button(94,518,72,"+",function() adjust(-0.12) end)
button(172,518,72,"−45°",function() rotate(-45) end)
button(250,518,72,"+45°",function() rotate(45) end)
views[4]=button(16,556,150,"Recorrer  ·  G",function() pickView(4) end)
button(172,556,150,"Volver al inicio",function()
	if state and not busy then
		pickView(4)
		load(selected,state.index)
	end
end)
label(592,"WASD   Mover    ·    C   Correr    ·    V   Visión",12,muted)
label(613,"H   Mostrar u ocultar el panel",12,muted)
input.InputBegan:Connect(function(key,processed)
	if processed then return end
	if key.KeyCode==Enum.KeyCode.G then
		pickView(if view==4 then 1 else 4)
	elseif key.KeyCode==movementConfig.SprintKey then
		movement.ToggleSprint()
	elseif key.KeyCode==Enum.KeyCode.V then
		pickView(4)
		control.CycleVisionPreset()
	end
end)
input.InputChanged:Connect(function(key,processed)
	if not processed and key.UserInputType==Enum.UserInputType.MouseWheel then
		adjust(-key.Position.Z*0.06)
	end
end)
task.spawn(function()
	while gui.Parent do task.wait(0.3) updatePhase() end
end)
load(1,1)
