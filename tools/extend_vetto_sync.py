from pathlib import Path
import json
p=Path('tools/vetto_sync.project.json')
j=json.loads(p.read_text(encoding='utf8'))
t=j['tree']
def folder(): return {'$className':'Folder','$ignoreUnknownInstances':True}
def path(s): return {'$path':'../'+s}
t['ServerStorage']={'$className':'ServerStorage','$ignoreUnknownInstances':True,'VettoRig':path('art/Personajes/Vetto/VettoRig.rbxmx')}
t['ReplicatedStorage']={'$className':'ReplicatedStorage','$ignoreUnknownInstances':True,'Shared':{**folder(),'Configs':{**folder(),'VettoConfig':path('src/shared/Configs/VettoConfig.luau'),'MinibossBaseMotionConfig':path('src/shared/Configs/MinibossBaseMotionConfig.luau')}}}
server=t['ServerScriptService']['Server']
server['EnemyService']=path('tools/vetto_sync_stage/EnemyService.luau')
server['MapBuilder']=path('tools/vetto_sync_stage/MapBuilder.luau')
server['GameServer']=path('tools/vetto_sync_stage/GameServer.server.luau')
client=t['StarterPlayer']['StarterPlayerScripts']['Client']
client['Controllers']={**folder(),'VFXController':path('tools/vetto_sync_stage/VFXController.luau'),'VFX':{**folder(),'Enemies':{**folder(),'VettoVFX':path('src/client/Controllers/VFX/Enemies/VettoVFX.luau')}}}
p.write_text(json.dumps(j,indent=2),encoding='utf8')
