--!strict
-- Ejecutar en modo edición sobre una copia local recién compilada.
-- El modelo de prueba es efímero. Nunca se invoca un controlador de combate.
local maps = game.ServerScriptService.Server.Maps:Clone()
maps.Name = "AuditMaps"
maps.Parent = game.ServerScriptService.Server
local cam = workspace.CurrentCamera
local sight=require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.ArcSight)
local client=require(game.StarterPlayer.StarterPlayerScripts.Client.Controllers.ZabuzaAtmosphereController)
client.Start()
local function inspect(name: string)
 local layout = require(maps[name][name.."Layout"])
 local mod = require(maps[name][name.."Stage"])
 local orig = layout.DEFAULT_ORIGIN
 local stage = mod.Build({Origin=orig, InitialTemplateId=layout.AllTemplateIds[1]})
 local atm=game.Lighting:FindFirstChildOfClass("Atmosphere")
 local initial=atm.Density
 local region=Region3.new(orig+Vector3.new(-160,-8,-320),orig+Vector3.new(160,12,4)):ExpandToGrid(4)
 local function terrain()
  local m,o=workspace.Terrain:ReadVoxels(region,4)
  local lines={}
  for x,row in ipairs(m) do
   for y,col in ipairs(row) do
    for z,v in ipairs(col) do
     table.insert(lines,string.pack("I2f",v.Value,o[x][y][z]))
    end
   end
  end
  return table.concat(lines)
 end
 local original=terrain()
 for i,id in ipairs(layout.AllTemplateIds) do
  local z = layout.Templates[id]
  local boss = z.Category=="Boss"
  local chamber = mod.LoadChamber(stage,id,if boss then layout.BOSS_ROUND else 2)
  local offers={}
  for _,bay in ipairs(z.DoorBays) do
   table.insert(offers,{DoorIndex=bay.Index,TargetCategory="Combat",Slot="Skill1",Title="Tormenta de luz",SubTitle="+1 Nivel",TargetDisplayName="Paso de piedra",AccentColor=Color3.fromRGB(255,198,71)})
  end
  if not boss then mod.SetupBranchDoors(stage,offers,true,true) end
  local p,l,e,r,s,c=0,0,0,0,0,0
  for _,v in stage:GetDescendants() do
   if v:IsA("BasePart") then p+=1 if v:IsDescendantOf(chamber) then r+=1 end
    if v.CanCollide and v:IsDescendantOf(chamber.Props) then c+=1 end
   elseif v:IsA("PointLight") and v.Enabled then l+=1
   elseif v:IsA("ParticleEmitter") and v.Enabled and v.Rate>0 then e+=1
   elseif v.Name=="GateSignGui" then s+=1 end
  end
  print("COUNT",name,i,id,p,r,l,e,s,c)
  assert(p<800,"demasiadas piezas")
  assert(terrain()==original,"se modificó el terreno base")
  assert(l<=8 and e<=6 and s==#offers and c==0,"presupuesto o colisión")
  assert(chamber:FindFirstChild("SafetyFloor",true),"suelo ausente")
  local entry=mod.GetActiveEntryPosition(stage)
  local function free(pos: Vector3)
   local d=Vector3.new(42,58,42)
   for _,pt in chamber:GetDescendants() do
    if pt:IsA("BasePart") and pt.Transparency<0.8 and pt.Position.Y>chamber:GetPivot().Position.Y+3 and not pt:FindFirstAncestor("MossyEarthMound") then
     local a=pt.CFrame:PointToObjectSpace(pos)
     local b=pt.CFrame:VectorToObjectSpace(d)
     local lo,hi=0,1
     for _,ax in {"X","Y","Z"} do
      local half=pt.Size[ax]/2
      local vel=if math.abs(b[ax])<0.0001 then 0.0001 else b[ax]
      local x,y=(-half-a[ax])/vel,(half-a[ax])/vel
      lo=math.max(lo,math.min(x,y))
      hi=math.min(hi,math.max(x,y))
     end
     if lo<hi then
      assert(pt:HasTag("ArcOccluder") and sight.Intersects(pt,pos,pos+d),"BLOCKED "..pt:GetFullName())
     end
    end
   end
  end
  free(entry)
  for _,marker in chamber.Markers:GetChildren() do
   if marker:IsA("BasePart") then free(marker.Position+Vector3.new(0,3,0)) end
  end
  if z.Category=="Event" then assert(chamber:FindFirstChild("EventPlaceholderPad",true),"falta punto de evento") end
  for _,item in chamber:GetDescendants() do
   if item:IsA("PointLight") and not boss then assert(item.Brightness<=0.951,item.Name) end
   if item.Name=="GateSignGui" then
    for _,el in item:GetDescendants() do
     if el:IsA("GuiObject") then assert(el.Position.X.Offset==0 and el.Position.Y.Offset==0 and el.Size.X.Offset==0 and el.Size.Y.Offset==0,el.Name) end
    end
   end
  end
  free(chamber:GetPivot().Position+Vector3.new(0,3,0))
  for _,spot in z.EnemySpawns do free(layout.ToWorld(orig,spot.X,(layout.GROUND_Y or layout.DECK_Y)+3,spot.F)) end
  for _,v in chamber.Scenery:GetDescendants() do
   if v:IsA("BasePart") then assert(not v.CanCollide and not v.CanTouch and not v.CanQuery and not v.CastShadow,v.Name) end
  end
  if boss then
   local portal=assert(mod.GetExitPortal(stage),"falta portal")
   assert(stage:GetAttribute("BossFightState")=="Intro","intro")
   local dummy=Instance.new("Model")
   local hum=Instance.new("Humanoid")
   hum.RequiresNeck=false
   hum.Parent=dummy
   dummy.Parent=workspace
   client.ApplyServerState({UniverseId="Naruto",ArcStageId=name,Round=layout.BOSS_ROUND,TotalRounds=layout.BOSS_ROUND,InRun=true,Phase="Boss"})
   mod.BindPortalToBoss(stage,dummy,nil)
   task.wait(2.55)
   assert(stage:GetAttribute("BossFightState")=="Phase1","fase1")
   local weather=chamber.PhaseWeather:FindFirstChildWhichIsA("ParticleEmitter",true)
   assert(not weather.Enabled)
   local calm=atm.Density
   hum.Health=50
   task.wait(0.73)
   assert(stage:GetAttribute("BossFightState")=="Phase2" and weather.Enabled,"fase2")
   assert(atm.Density>calm,"niebla sin cambio")
   print("FOG",name,calm,atm.Density)
   hum.Health=0
   task.wait(0.73)
   assert(stage:GetAttribute("BossFightState")=="Victory" and portal:GetAttribute("Active") and not weather.Enabled,"victoria")
   assert(atm.Density<calm,"no despeja")
   client.ApplyServerState({Phase="Lobby",InRun=false})
   assert(math.abs(atm.Density-initial)<0.001,"niebla de lobby")
   mod.ResetBossEncounter(stage,true)
   mod.SetBossFightPhase(stage,"Intro")
   mod.ResetBossEncounter(stage,true)
   task.wait(2.55)
   assert(not portal:GetAttribute("Active") and stage:GetAttribute("BossFightState")=="Reset","reset")
   dummy:Destroy()
   print("CYCLE",name,"OK")
  else
   mod.SetBranchDoorsLocked(stage,false,true)
   assert(#mod.GetDoorTriggers(stage)==3)
   local single=mod.PickBranchOffers(layout.BOSS_ROUND-1,{},nil,true)
   mod.SetupBranchDoors(stage,single,false,true)
   assert(#mod.GetDoorTriggers(stage)==1 and single[1].TargetCategory=="Boss","puerta del jefe")
  end
 end
 mod.Clear(orig)
end
for _,n in {"Kimimaro","Gaara","Deidara","HidanKakuzu","Naruto","Kabuto","Obito","Madara"} do
 local ok,msg=xpcall(function() inspect(n) end,debug.traceback)
 if not ok then warn("FAILED",n,msg) end
end
maps:Destroy()
cam.CameraType=Enum.CameraType.Fixed
print("AUDIT_DONE")
