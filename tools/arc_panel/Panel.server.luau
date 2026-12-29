--!strict
if not game:GetService("RunService"):IsStudio() then return end
local players=game:GetService("Players")
players.CharacterAutoLoads=false
local entry: Vector3?=nil
local busy=false

local function place(character: Model)
	local root=character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not entry then return end
	root.Anchored=true
	root.CFrame=CFrame.new(entry+Vector3.new(0,1.8,0))
	root.AssemblyLinearVelocity=Vector3.zero
	root.AssemblyAngularVelocity=Vector3.zero
	root.Anchored=false
end

local function spawnAvatar(player: Player)
	if not player.Parent then return end
	local ok,message=pcall(function() player:LoadCharacterAsync() end)
	if not ok then warn(message) return end
	local char=player.Character
	if not char then return end
	local hum=char:FindFirstChildOfClass("Humanoid")
	if hum then
		hum.Died:Once(function()
			task.wait(1.5)
			while busy do task.wait() end
			if player.Character==char or not player.Character then spawnAvatar(player) end
		end)
	end
	place(char)
end

local maps = script.Parent.Maps
local registry = require(maps.NarutoArcRegistry)
local catalog = {}
local layouts: {[string]: any} = {}
for _,id in registry.STAGE_ORDER do
	local layout = require(maps[id][id.."Layout"])
	layouts[id] = layout
	local rooms = {}
	for _,key in layout.AllTemplateIds do
		local z = layout.Templates[key]
		table.insert(rooms, {name=z.DisplayName, kind=z.Category})
	end
	table.insert(catalog, {id=id, rooms=rooms})
end

local current: any
local stage: Model?
local selected = ""
local phases = {Intro=true, Phase1=true, Phase2=true, Victory=true, Reset=true}
local function selectRoom(id: string, index: number, phase: string?)
	local layout = assert(layouts[id], "Mapa desconocido")
	local key = if phase then layout.BOSS_TEMPLATE_ID else layout.AllTemplateIds[index]
	local zone = assert(layout.Templates[key], "Sala desconocida")
	if phase then assert((phases :: any)[phase], "Fase desconocida") end
	if not current or current.Id ~= id or not stage then
		if current and stage then
			current.ResetBossEncounter(stage,true)
			current.Clear()
		end
		selected = ""
		stage = nil
		current = assert(registry.GetStage(id))
		stage = current.Build()
		current.ApplyLighting()
	end
	local model = assert(stage)
	local boss = zone.Category=="Boss"
	local round = if boss then layout.BOSS_ROUND else math.min(index,layout.BOSS_ROUND-2)
	if key~=selected or not phase then
		selected = ""
		current.LoadChamber(model,key,round)
		if not boss then
			local offers=current.PickBranchOffers(round,{},nil,false)
			current.SetupBranchDoors(model,offers,false,true)
		end
		selected = key
	end
	if phase then
		current.ResetBossEncounter(model,true)
		if phase~="Reset" then current.SetBossFightPhase(model,phase,false) end
	end
	local bounds=current.GetActiveZoneBounds(model,false)
	return {id=id,index=table.find(layout.AllTemplateIds,key),round=round,total=layout.BOSS_ROUND,
		center=bounds.Center, extent=math.max(zone.MaxX-zone.MinX,zone.MaxF-zone.MinF),
		entry=current.GetActiveEntryPosition(model), exit=layout.ToWorld(current.Origin,0,5,zone.MaxF),
		boss=boss,phase=if boss then model:GetAttribute("BossFightState") else ""}
end

local request=Instance.new("RemoteFunction")
request.Name="ArcPreview"
request.OnServerInvoke=function(player: Player,id: string?,index: number?,phase: string?)
	if not id then return catalog end
	if busy then return {error="Cambio en curso"} end
	busy=true
	local char=player.Character
	local root=char and char:FindFirstChild("HumanoidRootPart")
	local moving=not (phase and current and current.Id==id and selected==layouts[id].BOSS_TEMPLATE_ID)
	if moving and root and root:IsA("BasePart") then root.Anchored=true end
	local ok,result=pcall(selectRoom,id,index or 1,phase)
	if ok then
		entry=result.entry
		if not char then
			spawnAvatar(player)
		elseif moving then
			place(char)
		end
	end
	if moving and root and root:IsA("BasePart") and root.Parent then root.Anchored=false end
	busy=false
	if not ok then
		warn(result)
		return {error="No se pudo cargar la sala. Consulta Salida."}
	end
	return result
end
request.Parent=game:GetService("ReplicatedStorage")
