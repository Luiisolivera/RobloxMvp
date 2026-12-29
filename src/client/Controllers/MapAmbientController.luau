--!strict
-- Controlador ligero de animaciones ambientales en cliente para dar vida a los mapas
-- sin consumir presupuesto de servidor ni replicación de red.
-- Escucha 4 etiquetas de CollectionService con distance culling (<= 280 studs):
--   * AmbientSway  : balanceo suave por viento alrededor de un pivote (SwayPivotY).
--   * AmbientFloat : flotación vertical + giro lento en escombros, cubos y meteoros.
--   * AmbientPulse : respiración suave de transparencia en runas, fisuras y rayos de luz.
--   * AmbientSpin  : rotación continua en anillos de portal y halos.

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Sight = require(script.Parent.ArcSight)

local MAX_ACTIVE_DIST = 280
local MAX_ACTIVE_DIST_SQ = MAX_ACTIVE_DIST * MAX_ACTIVE_DIST
local TICK_INTERVAL = 1 / 30

type SwayEntry = {
	Inst: Instance,
	IsModel: boolean,
	BaseCf: CFrame,
	BasePos: Vector3,
	PivotOffset: CFrame,
	InvPivotOffset: CFrame,
	Axis: string,
	AmpRad: number,
	Speed: number,
	Phase: number,
}

type FloatEntry = {
	Inst: Instance,
	IsModel: boolean,
	BaseCf: CFrame,
	BasePos: Vector3,
	Amp: number,
	FloatSpeed: number,
	SpinSpeed: number,
	Phase: number,
}

type PulseEntry = {
	Inst: Instance,
	Kind: "Part" | "Beam" | "Light",
	MinTrans: number,
	MaxTrans: number,
	Speed: number,
	Phase: number,
	BaseBrightness: number,
}

type SpinEntry = {
	Inst: Instance,
	IsModel: boolean,
	BaseCf: CFrame,
	BasePos: Vector3,
	Axis: string,
	Speed: number,
	Phase: number,
}

local MapAmbientController = {}

local started = false
local elapsed = 0
local accumDt = 0

local swayMap: { [Instance]: SwayEntry } = {}
local floatMap: { [Instance]: FloatEntry } = {}
local pulseMap: { [Instance]: PulseEntry } = {}
local spinMap: { [Instance]: SpinEntry } = {}

local function getBaseCFrame(inst: Instance): (CFrame?, boolean)
	if inst:IsA("BasePart") then
		return inst.CFrame, false
	elseif inst:IsA("Model") then
		return inst:GetPivot(), true
	end
	return nil, false
end

local function applyCFrame(inst: Instance, isModel: boolean, cf: CFrame)
	if isModel then
		local model = inst :: Model
		model:PivotTo(cf)
	else
		local part = inst :: BasePart
		part.CFrame = cf
	end
end

local function registerSway(inst: Instance)
	if swayMap[inst] then
		return
	end
	local baseCf, isModel = getBaseCFrame(inst)
	if not baseCf then
		return
	end
	local axisAttr = inst:GetAttribute("SwayAxis")
	local axis = if axisAttr == "X" then "X" else "Z"
	local deg = (inst:GetAttribute("SwayDeg") :: number?) or 5
	local speed = (inst:GetAttribute("SwaySpeed") :: number?) or 1.5
	local phase = (inst:GetAttribute("SwayPhase") :: number?) or 0
	local pivotY = (inst:GetAttribute("SwayPivotY") :: number?) or 0
	local pivotOff = CFrame.new(0, pivotY, 0)
	swayMap[inst] = {
		Inst = inst,
		IsModel = isModel,
		BaseCf = baseCf,
		BasePos = baseCf.Position,
		PivotOffset = pivotOff,
		InvPivotOffset = CFrame.new(0, -pivotY, 0),
		Axis = axis,
		AmpRad = math.rad(deg),
		Speed = speed,
		Phase = phase,
	}
end

local function registerFloat(inst: Instance)
	if floatMap[inst] then
		return
	end
	local baseCf, isModel = getBaseCFrame(inst)
	if not baseCf then
		return
	end
	floatMap[inst] = {
		Inst = inst,
		IsModel = isModel,
		BaseCf = baseCf,
		BasePos = baseCf.Position,
		Amp = (inst:GetAttribute("FloatAmp") :: number?) or 1.6,
		FloatSpeed = (inst:GetAttribute("FloatSpeed") :: number?) or 0.85,
		SpinSpeed = (inst:GetAttribute("SpinSpeed") :: number?) or 0.25,
		Phase = (inst:GetAttribute("Phase") :: number?) or 0,
	}
end

local function registerPulse(inst: Instance)
	if pulseMap[inst] then
		return
	end
	local kind: ("Part" | "Beam" | "Light")? = nil
	local baseBrightness = 1
	if inst:IsA("BasePart") then
		kind = "Part"
	elseif inst:IsA("Beam") then
		kind = "Beam"
	elseif inst:IsA("PointLight") then
		kind = "Light"
		baseBrightness = inst.Brightness
	end
	if not kind then
		return
	end
	pulseMap[inst] = {
		Inst = inst,
		Kind = kind,
		MinTrans = (inst:GetAttribute("MinTrans") :: number?) or 0.15,
		MaxTrans = (inst:GetAttribute("MaxTrans") :: number?) or 0.55,
		Speed = (inst:GetAttribute("PulseSpeed") :: number?) or 1.4,
		Phase = (inst:GetAttribute("Phase") :: number?) or 0,
		BaseBrightness = baseBrightness,
	}
end

local function registerSpin(inst: Instance)
	if spinMap[inst] then
		return
	end
	local baseCf, isModel = getBaseCFrame(inst)
	if not baseCf then
		return
	end
	local axisAttr = inst:GetAttribute("SpinAxis")
	local axis = if axisAttr == "Y" or axisAttr == "Z" then axisAttr else "X"
	spinMap[inst] = {
		Inst = inst,
		IsModel = isModel,
		BaseCf = baseCf,
		BasePos = baseCf.Position,
		Axis = axis,
		Speed = (inst:GetAttribute("SpinSpeed") :: number?) or 0.7,
		Phase = (inst:GetAttribute("Phase") :: number?) or 0,
	}
end

local function bindTag(tag: string, addFn: (Instance) -> (), mapRef: { [Instance]: any })
	for _, inst in ipairs(CollectionService:GetTagged(tag)) do
		addFn(inst)
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(addFn)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(inst: Instance)
		mapRef[inst] = nil
	end)
end

local function isWithinCamera(pos: Vector3, camPos: Vector3): boolean
	local dx = pos.X - camPos.X
	local dy = pos.Y - camPos.Y
	local dz = pos.Z - camPos.Z
	return (dx * dx + dy * dy + dz * dz) <= MAX_ACTIVE_DIST_SQ
end

local function getPulseWorldPos(inst: Instance): Vector3?
	if inst:IsA("BasePart") then
		return inst.Position
	elseif inst:IsA("Beam") then
		local att0 = inst.Attachment0
		if att0 then
			return att0.WorldPosition
		end
	elseif inst:IsA("PointLight") then
		local p = inst.Parent
		if p and p:IsA("BasePart") then
			return p.Position
		end
	end
	return nil
end

function MapAmbientController.Start()
	if started then
		return
	end
	started = true
	Sight.Start()

	bindTag("AmbientSway", registerSway, swayMap)
	bindTag("AmbientFloat", registerFloat, floatMap)
	bindTag("AmbientPulse", registerPulse, pulseMap)
	bindTag("AmbientSpin", registerSpin, spinMap)

	RunService.Heartbeat:Connect(function(dt: number)
		accumDt += dt
		if accumDt < TICK_INTERVAL then
			return
		end
		elapsed += accumDt
		accumDt = 0

		local cam = workspace.CurrentCamera
		local camPos = if cam then cam.CFrame.Position else Vector3.zero
		local t = elapsed
		Sight.Update(camPos)

		for inst, entry in pairs(swayMap) do
			if not inst.Parent then
				swayMap[inst] = nil
			elseif isWithinCamera(entry.BasePos, camPos) then
				local angle = math.sin(t * entry.Speed + entry.Phase) * entry.AmpRad
				local rot = if entry.Axis == "X" then CFrame.Angles(angle, 0, 0) else CFrame.Angles(0, 0, angle)
				applyCFrame(inst, entry.IsModel, entry.BaseCf * entry.PivotOffset * rot * entry.InvPivotOffset)
			end
		end

		for inst, entry in pairs(floatMap) do
			if not inst.Parent then
				floatMap[inst] = nil
			elseif isWithinCamera(entry.BasePos, camPos) then
				local dy = math.sin(t * entry.FloatSpeed + entry.Phase) * entry.Amp
				local spin = t * entry.SpinSpeed + entry.Phase
				applyCFrame(inst, entry.IsModel, (entry.BaseCf + Vector3.new(0, dy, 0)) * CFrame.Angles(spin * 0.35, spin, 0))
			end
		end

		for inst, entry in pairs(pulseMap) do
			if not inst.Parent then
				pulseMap[inst] = nil
			else
				local pPos = getPulseWorldPos(inst)
				if pPos and isWithinCamera(pPos, camPos) then
					local wave = (math.sin(t * entry.Speed + entry.Phase) + 1) * 0.5
					if entry.Kind == "Part" then
						local part = inst :: BasePart
						part.Transparency = entry.MinTrans + (entry.MaxTrans - entry.MinTrans) * wave
					elseif entry.Kind == "Beam" then
						local trans = entry.MinTrans + (entry.MaxTrans - entry.MinTrans) * wave
						local beam = inst :: Beam
						beam.Transparency = NumberSequence.new({
							NumberSequenceKeypoint.new(0, 1),
							NumberSequenceKeypoint.new(0.25, trans),
							NumberSequenceKeypoint.new(0.75, math.min(1, trans + 0.14)),
							NumberSequenceKeypoint.new(1, 1),
						})
					else
						local light = inst :: PointLight
						light.Brightness = entry.BaseBrightness * (0.75 + wave * 0.45)
					end
				end
			end
		end

		for inst, entry in pairs(spinMap) do
			if not inst.Parent then
				spinMap[inst] = nil
			elseif isWithinCamera(entry.BasePos, camPos) then
				local ang = t * entry.Speed + entry.Phase
				local rot = if entry.Axis == "Y"
					then CFrame.Angles(0, ang, 0)
					elseif entry.Axis == "Z" then CFrame.Angles(0, 0, ang)
					else CFrame.Angles(ang, 0, 0)
				applyCFrame(inst, entry.IsModel, entry.BaseCf * rot)
			end
		end
	end)
end

return MapAmbientController
