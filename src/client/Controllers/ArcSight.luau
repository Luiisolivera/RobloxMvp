--!strict
-- Despeja la línea de visión local incluso si los adornos tienen CanQuery desactivado.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local Sight = {}
local tracked: {[BasePart]: boolean} = {}
local saved: {[BasePart]: number} = {}
local tag = "ArcOccluder"

local function interval(origin: number, delta: number, half: number): (number, number)
	if math.abs(delta) < 0.00001 then
		if math.abs(origin) > half then return 2, -1 end
		return 0, 1
	end
	local a, b = (-half-origin)/delta, (half-origin)/delta
	return math.min(a,b), math.max(a,b)
end

function Sight.Intersects(p: BasePart, target: Vector3, camera: Vector3): boolean
	local cf = p.CFrame
	local a = cf:PointToObjectSpace(target)
	local d = cf:VectorToObjectSpace(camera-target)
	local h = p.Size*0.5 + Vector3.new(1.3,1.9,1.3)
	local x0,x1 = interval(a.X,d.X,h.X)
	local y0,y1 = interval(a.Y,d.Y,h.Y)
	local z0,z1 = interval(a.Z,d.Z,h.Z)
	return math.max(0,x0,y0,z0) <= math.min(1,x1,y1,z1)
end

local function restore(p: BasePart)
	local old = saved[p]
	if old ~= nil then
		p.LocalTransparencyModifier = old
		saved[p] = nil
	end
end

function Sight.Start()
	local function add(item: Instance)
		if item:IsA("BasePart") then tracked[item]=true end
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(add)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(item)
		if item:IsA("BasePart") then
			restore(item)
			tracked[item]=nil
		end
	end)
	for _,item in CollectionService:GetTagged(tag) do add(item) end
end

function Sight.Update(camera: Vector3)
	local player = Players.LocalPlayer
	local char = player and player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		for p in saved do restore(p) end
		return
	end
	local target = root.Position
	for p in tracked do
		local offset = p.Position-target
		if offset:Dot(offset)<10000 and Sight.Intersects(p,target,camera) then
			if saved[p]==nil then
				saved[p] = p.LocalTransparencyModifier
				p.LocalTransparencyModifier = math.max(0.88,p.LocalTransparencyModifier)
			end
		else
			restore(p)
		end
	end
end
return Sight
