from pathlib import Path
import json
p=Path('src/client/ClientController.client.luau')
s=p.read_text().replace('require(script.Parent:WaitForChild("Enemies"):WaitForChild("Vetto"):WaitForChild("VettoMotion")).Start()\n','')
p.write_text(s)
Path('src/client/Enemies/Vetto/VettoMotionBoot.client.luau').write_text('require(script.Parent:WaitForChild("VettoMotion")).Start()\n')
def folder(**kwargs): return {'$className':'Folder','$ignoreUnknownInstances':True,**kwargs}
def path(p): return {'$path':'../'+p}
tree={'$className':'DataModel','$ignoreUnknownInstances':True,
'ServerScriptService':{'$className':'ServerScriptService','$ignoreUnknownInstances':True,'Server':folder(Enemies=folder(Vetto=folder(VettoController=path('src/server/Enemies/Vetto/VettoController.luau'),VettoCombatService=path('src/server/Enemies/Vetto/VettoCombatService.luau'))))},
'StarterPlayer':{'$className':'StarterPlayer','$ignoreUnknownInstances':True,'StarterPlayerScripts':{'$className':'StarterPlayerScripts','$ignoreUnknownInstances':True,'Client':folder(Enemies=folder(Vetto=folder(VettoMotion=path('src/client/Enemies/Vetto/VettoMotion.luau'),VettoMotionLibrary=path('src/client/Enemies/Vetto/VettoMotionLibrary.luau'),VettoMotionBoot=path('src/client/Enemies/Vetto/VettoMotionBoot.client.luau'))))}}}
Path('tools/vetto_sync.project.json').write_text(json.dumps({'name':'VettoSync','tree':tree},indent=2))
