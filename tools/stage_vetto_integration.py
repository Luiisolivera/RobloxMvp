from pathlib import Path
import subprocess,json
root=Path.cwd()
stage=root/'tools/vetto_sync_stage'
stage.mkdir(exist_ok=True)
def local(p): return (root/p).read_text(encoding='utf-8-sig')
def head(p): return subprocess.check_output(['git','show','HEAD:'+p]).decode('utf-8-sig').replace('\r\n','\n')
def save(name,s): (stage/name).write_text(s,encoding='utf-8')
def insert(s,anchor,addition):
    assert s.count(anchor)==1,(anchor,s.count(anchor))
    return s.replace(anchor,addition+anchor,1)
es=head('src/server/EnemyService.luau')
ls=local('src/server/EnemyService.luau')
es=insert(es,'local AppearanceService =','local VettoController = require(EnemiesFolder:WaitForChild("Vetto"):WaitForChild("VettoController"))\n')
es=insert(es,'local activeMidRankDemons:', 'local activeVettoMiniBosses: { VettoController.VettoInstance } = {}\n')
block=ls[ls.index('-- Spawnea a Vetto,'):ls.index('function EnemyService.SpawnMegicula')]
es=insert(es,'function EnemyService.SpawnMegicula',block)
es=insert(es,'\tfor i = #activeMidRankDemons', '''\tfor i = #activeVettoMiniBosses, 1, -1 do
\t\tlocal instance = activeVettoMiniBosses[i]
\t\tif instance then instance.Destroy() end
\t\ttable.remove(activeVettoMiniBosses, i)
\tend
''')
save('EnemyService.luau',es)
mb=head('src/server/MapBuilder.luau')
lm=local('src/server/MapBuilder.luau')
block=lm[lm.index('\t-- Portal directo de desafío:'):lm.index('\t--------------------------------------------------------------------\n\t-- 2. SALA BÁSICA')]
mb=insert(mb,'\t--------------------------------------------------------------------\n\t-- 2. SALA BÁSICA',block)
mb=mb.replace('RiftPrompt: ProximityPrompt, NextRoundPortal:', 'RiftPrompt: ProximityPrompt, VettoPrompt: ProximityPrompt, NextRoundPortal:')
mb=insert(mb,'\t\tRiftPrompt = riftPrompt,','\t\tVettoPrompt = vettoPrompt,\n')
save('MapBuilder.luau',mb)
gs=head('src/server/GameServer.server.luau')
gs=insert(gs,'local AssetRegistry =','local VettoConfig = require(Configs:WaitForChild("VettoConfig"))\n')
gs=insert(gs,'local selectedUniverseId:', 'local vettoChallenge = false\n')
block='''\tif Config.DungeonPrototype.Enabled and activeUniverse.Id == "BlackClover" and roundNum == 3 and vettoChallenge then
\t\trunState.Phase = "Boss"
\t\trunState.IsFinalBoss = false
\t\trunState.EnemiesToKill = 1
\t\trunState.BossName = VettoConfig.DisplayName
\t\tlocal model = EnemyService.SpawnVettoMiniBoss(Config.Game.ArenaCenter + Vector3.new(0, 8, -24), isInRun, function(_, _)
\t\t\tif not runState.Active or runState.Phase ~= "Boss" or runState.Round ~= 3 then return end
\t\t\trunState.EnemiesKilled = 1
\t\t\trunState.BossHealth = 0
\t\t\tfor _, member in Players:GetPlayers() do
\t\t\t\tif isInRun(member) then
\t\t\t\t\tlocal state = getOrCreateState(member)
\t\t\t\t\tstate.Fragments += VettoConfig.Rewards.Fragments
\t\t\t\t\tstate.RunGold += VettoConfig.Rewards.Gold
\t\t\t\t\tHeroRuntime.AddXp(member, VettoConfig.Rewards.Xp)
\t\t\t\tend
\t\t\tend
\t\t\tfinishAntechamber(3)
\t\tend)
\t\tlocal hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
\t\trunState.BossMaxHealth = hum.MaxHealth
\t\trunState.BossHealth = hum.Health
\t\thum.HealthChanged:Connect(function(hp)
\t\t\tif runState.Active and runState.Round == 3 then
\t\t\t\trunState.BossHealth = math.max(0, math.ceil(hp))
\t\t\t\tbroadcastState()
\t\t\tend
\t\tend)
\t\tbroadcastState({ BannerMessage = "Ronda 3 · Vetto" })
\t\treturn
\tend
\n'''
gs=insert(gs,'\t-- Cierre temporal de Black Clover',block)
portal='''-- Desafío directo de Vetto desde el lobby.
mapRefs.VettoPrompt.Triggered:Connect(function(player: Player)
\tlocal st = getOrCreateState(player)
\tif st.InRun then return end
\tif runState.Active and (not vettoChallenge or runState.Round ~= 3) then
\t\tpushState(player, { BannerMessage = "Ya hay otra run activa en curso." })
\t\treturn
\tend
\tselectedUniverseId = "BlackClover"
\tactiveUniverse = Universes.BlackClover
\tvettoChallenge = true
\trunState.UniverseId = "BlackClover"
\trunState.TotalRounds = getTotalRounds()
\tplayer:SetAttribute("InDungeon", true)
\tst.InRun = true
\tif not Characters[st.CharacterId] or not Characters[st.CharacterId].KitModule then
\t\tst.CharacterId = Config.Hero.DefaultCharacterId
\tend
\tst.RunGold = 0
\tst.DamageMult = 1.0
\tst.CooldownMult = 1.0
\tst.MaxHPBonus = 0
\tst.WalkSpeedBonus = 0
\tst.EquippedItems = {}
\tHeroRuntime.Start(player, st.CharacterId)
\tHeroRuntime.EnsureMinLevel(player, VettoConfig.DirectChallengeHeroLevel)
\tapplyPlayerCharacterStats(player, true)
\tteleportPlayer(player, getActiveZoneEntryPos(3))
\tif not runState.Active then startRound(3) else pushState(player) end
end)
\n'''
gs=insert(gs,'-- Pasar a la siguiente sala (desde portal o botón en tienda)',portal)
gs=insert(gs,'\tplayer:SetAttribute("InDungeon", true)\n\tst.InRun = true','\tvettoChallenge = false\n') if gs.count('\tplayer:SetAttribute("InDungeon", true)\n\tst.InRun = true')==1 else gs
save('GameServer.server.luau',gs)
vfx=head('src/client/Controllers/VFXController.luau')
vfx=insert(vfx,'local BossRelojVFX =','local VettoVFX = require(EnemyVFX:WaitForChild("VettoVFX"))\n')
vfx=insert(vfx,'\tif kind == "BossRelojDeath"', '''\tif kind == "VettoBeastMagic" or kind == "VettoBeastMagicStart"
\t\tor kind == "VettoBeastMagicGolpe" or kind == "VettoAttackCancel"
\t\tor kind == "VettoEnrage" or kind == "VettoCurseGrip"
\t\tor kind == "VettoMythicalBeast" or kind == "VettoGalleryVFX" then
\t\tVettoVFX.PlayEffect(kind, data)
\t\treturn
\tend
''')
save('VFXController.luau',vfx)
print('Staged Vetto integration')
