--!strict
-- El encuentro solo observa al Humanoid. Cada cámara posee sus conexiones y su secuencia.
local Core = require(script.Parent.NonLinearMapCore)
local Art = require(script.Parent.ArcLandmarks)
local Encounter = {}
type Session = {
	room: Model, portal: Model?, lamps: {BasePart}, weather: ParticleEmitter,
	base: Color3, storm: Color3, serial: number, connections: {RBXScriptConnection},
}
local live: {[Model]: Session} = {}
local function release(session: Session)
	for _,connection in session.connections do connection:Disconnect() end
	table.clear(session.connections)
end

local function light(lamp: BasePart, active: boolean, color: Color3)
	lamp.Color = if active then color else color:Lerp(Color3.new(),0.78)
	lamp.Material = if active then Enum.Material.Neon else Enum.Material.Slate
	local source = lamp:FindFirstChildOfClass("PointLight")
	if source then source.Enabled,source.Color=active,color end
end

function Encounter.Phase(stage: Model, phase: string, instant: boolean?)
	local session=live[stage]
	if not session then return end
	if phase~="Reset" and phase~="Intro" and phase~="Phase1" and phase~="Phase2" and phase~="Victory" then return end
	session.serial+=1
	local serial=session.serial
	stage:SetAttribute("BossFightState",phase)
	local second=phase=="Phase2"
	local victory=phase=="Victory"
	session.weather.Enabled=second
	if not second then session.weather:Clear() end
	local color=if second then session.storm elseif victory then Color3.fromRGB(255,232,159) else session.base
	for j,lamp in session.lamps do
		light(lamp,phase~="Intro" and phase~="Reset",color)
		if phase=="Intro" then
			task.delay(if instant then 0 else j*0.38,function()
				if session.serial==serial and live[stage]==session then light(lamp,true,color) end
			end)
		end
	end
	if phase=="Intro" then
		task.delay(if instant then 0 else 2.36,function()
			if session.serial==serial and live[stage]==session then Encounter.Phase(stage,"Phase1") end
		end)
	end
	if victory or phase=="Reset" or phase=="Intro" then
		Core.SetExitPortalActive(session.portal,victory,true)
	end
	if phase=="Reset" then
		release(session)
		stage:SetAttribute("EncounterVersion",(stage:GetAttribute("EncounterVersion") or 0)+1)
	end
end

function Encounter.Reset(stage: Model, _instant: boolean?)
	Encounter.Phase(stage,"Reset",true)
end

function Encounter.Start(stage: Model, room: Model, portal: Model?, biome: string)
	local t=Art.Themes[biome]
	local size=room:GetAttribute("BoundsSize") :: Vector3
	local sand=biome=="Gaara"
	local ash=biome=="Naruto" or biome=="Madara"
	local volume=Core.CreateAmbientEmitter(room:GetPivot()*CFrame.new(0,14,0),Vector3.new(size.X*0.76,7,size.Z*0.76),t.storm,t.pale,6,1,1,2,3,5,0.23)
	volume.Name="PhaseWeather"
	local emitter=assert(volume:FindFirstChildWhichIsA("ParticleEmitter",true))
	emitter.Enabled=false
	emitter.ZOffset=-2
	emitter.Rate=if sand then 13 else 25
	emitter.EmissionDirection=Enum.NormalId.Bottom
	emitter.Acceleration=if sand then Vector3.new(13,-1,3) elseif ash then Vector3.new(3,-1,1) else Vector3.new(1,-2,1)
	emitter.RotSpeed=NumberRange.new(-70,70)
	emitter.Transparency=NumberSequence.new({NumberSequenceKeypoint.new(0,1),NumberSequenceKeypoint.new(0.2,if sand then 0.87 else 0.73),NumberSequenceKeypoint.new(1,1)})
	emitter.Size=NumberSequence.new(if sand then 9 else 0.78,if sand then 17 else 0.25)
	if sand then emitter.Texture="rbxasset://textures/particles/smoke_main.dds" end
	volume.Parent=room
	local session: Session={room=room,portal=portal,lamps={},weather=emitter,base=t.glow,storm=t.storm,serial=0,connections={}}
	for _,v in room:WaitForChild("Scenery"):GetChildren() do
		if v.Name=="Beacon" and v:IsA("BasePart") then table.insert(session.lamps,v) end
	end
	live[stage]=session
	room.Destroying:Once(function()
		release(session)
		if live[stage]==session then live[stage]=nil end
	end)
	Encounter.Phase(stage,"Intro")
end

function Encounter.Bind(stage: Model, boss: Model, callback: ((Player)->())?)
	local session=live[stage]
	local hum=boss:FindFirstChildOfClass("Humanoid")
	if not session or not hum then return end
	release(session)
	if stage:GetAttribute("BossFightState")=="Reset" or stage:GetAttribute("BossFightState")=="Victory" then
		Encounter.Phase(stage,"Intro")
	end
	local function check()
		if live[stage]~=session or session.room.Parent~=stage then return end
		local state=stage:GetAttribute("BossFightState")
		if state=="Victory" or state=="Reset" then return end
		if hum.Health<=0 then
			Encounter.Phase(stage,"Victory")
		elseif hum.Health<=hum.MaxHealth*0.5 and state~="Phase2" then
			Encounter.Phase(stage,"Phase2")
		end
	end
	table.insert(session.connections,hum.HealthChanged:Connect(check))
	table.insert(session.connections,hum.Died:Once(check))
	local portal=session.portal
	local prompt=portal and portal:FindFirstChildWhichIsA("ProximityPrompt",true)
	if portal and prompt and callback then
		table.insert(session.connections,prompt.Triggered:Connect(function(player)
			if portal:GetAttribute("Active") then callback(player) end
		end))
	end
	check()
end
return Encounter
