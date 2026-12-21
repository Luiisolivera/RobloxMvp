--!strict
-- Animación y aura locales para revisar el modelo en Studio.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local model = workspace:WaitForChild("ProphecyBoy")
local stage = workspace:WaitForChild("Estudio")
local spr = require(ReplicatedStorage:WaitForChild("ThirdParty"):WaitForChild("spr"))
local humanoid = model:WaitForChild("Humanoid") :: Humanoid
assert(humanoid.RigType == Enum.HumanoidRigType.R15, "El modelo de prueba debe ser R15")
local pelvis = model:WaitForChild("LowerTorso")
local torso = model:WaitForChild("UpperTorso")
local torsoJoint = pelvis:WaitForChild("Waist") :: Motor6D
local headJoint = torso:WaitForChild("Neck") :: Motor6D
local haloJoint = torso:WaitForChild("HaloRootJoint") :: Motor6D
local coatRight = pelvis:WaitForChild("CoatRightJoint") :: Motor6D
local coatLeft = pelvis:WaitForChild("CoatLeftJoint") :: Motor6D
local shoulderRight = torso:WaitForChild("RightShoulder") :: Motor6D
local shoulderLeft = torso:WaitForChild("LeftShoulder") :: Motor6D
local shoulders = {shoulderRight, shoulderLeft}
local resting = {shoulderRight.C0, shoulderLeft.C0}
local clothSpr = Instance.new("NumberValue")

local function attachment(at: Vector3, tangent: Vector3, parent: Instance): Attachment
	local axis = tangent.Unit
	local cross = Vector3.zAxis:Cross(axis).Unit
	local node = Instance.new("Attachment")
	node.CFrame = CFrame.fromMatrix(at, axis, cross)
	node.Parent = parent
	return node
end

local function beam(a: Attachment, b: Attachment, curve: number, tint: Color3,
	width: number, soft: boolean, parent: Folder): Beam
	local layer = Instance.new("Beam")
	layer.Attachment0 = a
	layer.Attachment1 = b
	layer.CurveSize0 = curve
	layer.CurveSize1 = curve
	layer.FaceCamera = true
	layer.Segments = 18
	layer.Width0 = width
	layer.Width1 = width * 0.68
	layer.LightEmission = if soft then 0.76 else 0.92
	layer.LightInfluence = 0
	layer.Color = ColorSequence.new(tint)
	layer.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.13, if soft then 0.73 else 0.27),
		NumberSequenceKeypoint.new(0.58, if soft then 0.80 else 0.17),
		NumberSequenceKeypoint.new(0.87, if soft then 0.83 else 0.52),
		NumberSequenceKeypoint.new(1, 1),
	})
	layer.Parent = parent
	return layer
end

local function buildAura()
	local layers = Instance.new("Folder")
	layers.Name = "AuraLocal"
	layers.Parent = model
	local anchor = model:WaitForChild("HaloRoot")
	local vivid = Color3.fromRGB(240, 10, 40)
	local pale = Color3.fromRGB(255, 79, 91)
	local violet = Color3.fromRGB(141, 33, 242)
	for _, side in {-1,1} do
		local data = {
			{Vector3.new(side*3.6,-12.58,.24), Vector3.new(side*6.86,-9.15,.68),
				Vector3.new(side,-.08,0), Vector3.new(-side*.2,1,0), 2.6, .29},
			{Vector3.new(side*6.50,-10.8,.7), Vector3.new(side*3.13,-6.6,1.45),
				Vector3.new(side,1,0), Vector3.new(-side,0,0), 2.8, .44},
			{Vector3.new(side*3.36,-7.75,1.04), Vector3.new(side*7.43,-3.04,-.03),
				Vector3.new(side,.0,.41), Vector3.new(side*.3,1,0), 2.7, .49},
			{Vector3.new(side*7.37,-4.42,.61), Vector3.new(side*3.56,-.84,1.21),
				Vector3.new(side,1,0), Vector3.new(-side,.3,0), 2.5, .40},
			{Vector3.new(side*5.23,-1.62,1.27), Vector3.new(side*6.78,.54,.48),
				Vector3.new(side,.18,0), Vector3.new(-side*.2,1,0), 1.70, .31},
		}
		for _, spec in data do
			local start = attachment(spec[1] :: Vector3, spec[3] :: Vector3, anchor)
			local finish = attachment(spec[2] :: Vector3, spec[4] :: Vector3, anchor)
			local curve, width = spec[5] :: number, spec[6] :: number
			beam(start, finish, curve, vivid, width, false, layers)
			beam(start, finish, curve * 1.12, pale, width * .19, false, layers)
			beam(start, finish, curve * .80, violet, width * 2.6, true, layers)
			local fork = attachment(start.Position + Vector3.new(side*.62,.20,.05),
				Vector3.new(side,.5,.12), anchor)
			local endFork = attachment(start.Position + Vector3.new(side*2.18,1.25,.10),
				Vector3.new(-side*.42,1,-.1), anchor)
			beam(fork,endFork,.85,vivid,.112,false,layers)
		end
		for i = 0, 3 do
			local node = attachment(Vector3.new(side*(4.9+i*.31),-11.50+i*3.37,.54), Vector3.xAxis, anchor)
			local specks = Instance.new("ParticleEmitter")
			specks.Texture = "rbxasset://textures/particles/fire_sparks_main.dds"
			specks.Color = ColorSequence.new(vivid, violet)
			specks.LightEmission = 0.85
			specks.Speed = NumberRange.new(.36,1.09)
			specks.Rotation = NumberRange.new(-180,180)
			specks.RotSpeed = NumberRange.new(-23,23)
			specks.Lifetime = NumberRange.new(.85,1.75)
			specks.Rate = 3
			specks.SpreadAngle = Vector2.new(42,42)
			specks.Size = NumberSequence.new(.28,.07)
			specks.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.30,.19),
				NumberSequenceKeypoint.new(.83,.45), NumberSequenceKeypoint.new(1,1),
			})
			specks.Parent = node
		end
	end
	return layers, anchor
end

local layers, auraAnchor = buildAura()
local auraOn = true
local bodyOnly = false
local reference = false
local running = true
local elapsed = 0
local viewIndex = 1

local rigParts: {BasePart} = {}
local neckBridge = model:WaitForChild("NeckBridge") :: BasePart
local appearanceParts: {BasePart} = {}
for _, name in {
	"LowerTorso","UpperTorso","Head",
	"LeftUpperArm","LeftLowerArm","LeftHand","RightUpperArm","RightLowerArm","RightHand",
	"LeftUpperLeg","LeftLowerLeg","LeftFoot","RightUpperLeg","RightLowerLeg","RightFoot",
} do
	table.insert(rigParts, model:WaitForChild(name) :: BasePart)
end
for _, folder in model:GetChildren() do
	if folder:IsA("Folder") then
		for _, obj in folder:GetDescendants() do
			if obj:IsA("BasePart") then table.insert(appearanceParts,obj) end
		end
	end
end

local function updateAura()
	local visible = auraOn and not bodyOnly
	for _, effect in layers:GetChildren() do
		if effect:IsA("Beam") then effect.Enabled=visible end
	end
	for _, effect in auraAnchor:GetDescendants() do
		if effect:IsA("ParticleEmitter") then
			effect.Enabled=visible
			if not visible then effect:Clear() end
		end
	end
end

type Shot = {name: string, eye: Vector3, target: Vector3, fov: number, up: Vector3?}
local center = Vector3.new(0,8.55,0)
local shots: {Shot} = {
	{name="Tres cuartos", eye=Vector3.new(-6.7,10.66,-36.5), target=center, fov=31},
	{name="Frente", eye=Vector3.new(0,8.55,-40), target=center, fov=31},
	{name="Espalda", eye=Vector3.new(0,8.55,40), target=center, fov=31},
	{name="Izquierda", eye=Vector3.new(-37,8.55,0), target=center, fov=31},
	{name="Derecha", eye=Vector3.new(37,8.55,0), target=center, fov=31},
	{name="Superior", eye=Vector3.new(0,46,0), target=center, fov=31, up=-Vector3.zAxis},
	{name="Inferior", eye=Vector3.new(0,-28,0), target=center, fov=31, up=Vector3.zAxis},
	{name="Juego", eye=Vector3.new(42,58,42), target=Vector3.zero, fov=32},
	{name="Rostro", eye=Vector3.new(-2.3,14.15,-16), target=Vector3.new(0,13.25,0), fov=25},
}
local renderParts = {}
local studioLights: {[PointLight]: Color3} = {}
for _, part in stage:GetChildren() do
	if part:IsA("BasePart") then table.insert(renderParts,part) end
end
for _, light in stage:GetDescendants() do
	if light:IsA("PointLight") then studioLights[light]=light.Color end
end

local ui = Instance.new("ScreenGui")
ui.Name = "VisorProfecia"
ui.ResetOnSpawn = false
ui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
local panel = Instance.new("TextLabel")
panel.AnchorPoint = Vector2.new(.5,1)
panel.Position = UDim2.new(.5,0,1,-14)
panel.Size = UDim2.new(.88,0,0,56)
panel.BackgroundColor3 = Color3.fromRGB(23,15,32)
panel.BackgroundTransparency = .12
panel.TextColor3 = Color3.fromRGB(252,221,239)
panel.TextScaled = true
panel.Font = Enum.Font.GothamMedium
local limit = Instance.new("UITextSizeConstraint")
limit.MaxTextSize = 17
limit.Parent = panel
panel.Parent = ui
ui.Parent = player:WaitForChild("PlayerGui")
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList,false)

local function caption()
	panel.Text = shots[viewIndex].name .. "  ·  " .. (if reference then "Pose en T" elseif running then "Reposo" else "Pausa")
		.. (if bodyOnly then "  ·  Cuerpo R15" else "")
		.. "\n1–9 Cámara     B Cuerpo R15     T Pose     V Aura     P Pausa     H Ocultar"
end
local numberKeys = {
	[Enum.KeyCode.One]=1,[Enum.KeyCode.Two]=2,[Enum.KeyCode.Three]=3,
	[Enum.KeyCode.Four]=4,[Enum.KeyCode.Five]=5,[Enum.KeyCode.Six]=6,
	[Enum.KeyCode.Seven]=7,[Enum.KeyCode.Eight]=8,[Enum.KeyCode.Nine]=9,
}
UserInputService.InputBegan:Connect(function(input,processed)
	if processed then return end
	local key=input.KeyCode
	local index=numberKeys[key]
	if index then
		viewIndex=index
		for _, part in renderParts do part.LocalTransparencyModifier=if index==7 then 1 else 0 end
	elseif key==Enum.KeyCode.T then
		reference=not reference
		for i, joint in shoulders do
			local saved = joint:WaitForChild("ReferenceT") :: CFrameValue
			joint.C0=if reference then saved.Value else resting[i]
		end
	elseif key==Enum.KeyCode.V then
		auraOn=not auraOn
		updateAura()
	elseif key==Enum.KeyCode.B then
		bodyOnly=not bodyOnly
		for _, part in rigParts do part.Transparency=if bodyOnly then 0 else 1 end
		neckBridge.Transparency=if bodyOnly then 0 else 1
		for _, part in appearanceParts do
			part.LocalTransparencyModifier=if bodyOnly then 1 else 0
		end
		for light, color in studioLights do
			light.Color=if bodyOnly then Color3.fromRGB(213,212,216) else color
		end
		updateAura()
	elseif key==Enum.KeyCode.P then
		running=not running
		if not running then spr.stop(clothSpr) end
	elseif key==Enum.KeyCode.H then
		panel.Visible=not panel.Visible
	end
	caption()
end)

caption()
RunService:BindToRenderStep("ProphecyPreview",Enum.RenderPriority.Camera.Value+1,function()
	local camera=workspace.CurrentCamera
	if not camera then return end
	local shot=shots[viewIndex]
	camera.CameraType=Enum.CameraType.Scriptable
	camera.CFrame=CFrame.lookAt(shot.eye,shot.target,shot.up or Vector3.yAxis)
	camera.Focus=CFrame.new(shot.target)
	camera.FieldOfView=shot.fov
	local avatar=player.Character
	if avatar then
		for _, part in avatar:GetDescendants() do
			if part:IsA("BasePart") then part.LocalTransparencyModifier=1 end
		end
	end
end)

RunService.PreSimulation:Connect(function(dt)
	if reference then
		torsoJoint.Transform=CFrame.identity
		headJoint.Transform=CFrame.identity
		haloJoint.Transform=CFrame.identity
		coatRight.Transform=CFrame.identity
		coatLeft.Transform=CFrame.identity
		return
	end
	if not running then return end
	elapsed+=dt
	local phase=elapsed*math.pi*2/5
	local rise=(1-math.cos(phase))/2
	torsoJoint.Transform=CFrame.new(0,.06*rise,0)*CFrame.Angles(math.rad(.5*rise),0,0)
	headJoint.Transform=CFrame.Angles(math.rad(-.8*rise),0,math.rad(.3*math.sin(phase)))
	haloJoint.Transform=CFrame.new(0,.12*math.sin(phase),0)
	spr.target(clothSpr,.9,1.5,{Value=math.sin(phase-.20)})
	coatRight.Transform=CFrame.Angles(math.rad(.68*clothSpr.Value),0,math.rad(.36*clothSpr.Value))
	coatLeft.Transform=CFrame.Angles(math.rad(.68*clothSpr.Value),0,math.rad(-.36*clothSpr.Value))
end)
