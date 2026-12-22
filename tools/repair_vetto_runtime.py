from pathlib import Path
p=Path('src/server/Enemies/Vetto/VettoController.luau')
s=p.read_text()
s=s.replace('local tracks = loadBaseTracks(humanoid)','local tracks: { [string]: AnimationTrack } = {}')
start=s.index('\tlocal function playBaseOnce(')
end=s.index('\n\tlocal function updateLocomotion',start)
s=s[:start]+'''\tlocal motionSequence = 0
\tlocal function playBaseOnce(name: string, _fadeIn: number?): AnimationTrack?
\t\tif not alive then return nil end
\t\tmotionSequence += 1
\t\tlocal sequence = motionSequence
\t\tlocal def = MinibossBaseMotionConfig.BaseLibrary[name]
\t\tif not def then return nil end
\t\tmodel:SetAttribute("VettoMotionStart", workspace:GetServerTimeNow())
\t\tmodel:SetAttribute("VettoMotion", name)
\t\ttask.delay(def.DurationSeconds, function()
\t\t\tif model.Parent and motionSequence == sequence and not VettoCombatService.IsAttacking(model) then
\t\t\t\tmodel:SetAttribute("VettoMotion", "")
\t\t\tend
\t\tend)
\t\treturn nil
\tend
''' + s[end:]
s=s.replace('local function stopLocomotion()','local function stopLocomotion()')
s=s.replace('playBaseOnce("Death_Collapse", 0.1)','alive = true\n\t\tplayBaseOnce("Death_Collapse", 0.1)\n\t\talive = false')
s=s.replace('task.wait(math.min(dur + 0.15, dur + rec * 0.3))','task.wait(dur + rec * 0.3)')
p.write_text(s)
p=Path('src/server/Enemies/Vetto/VettoCombatService.luau')
s=p.read_text()
start=s.index('local function loadAttackTrack(')
end=s.index('\nlocal function wireInterrupts',start)
s=s[:start]+'''-- Managed rigs use the local pose player. Combat timing remains on the server.
local function loadAttackTrack(_model: Model, _animName: string): (AnimationTrack?, Animation?, boolean)
\treturn nil, nil, false
end
''' + s[end:]
s=s.replace('model:SetAttribute("ActiveAttack", "")','model:SetAttribute("ActiveAttack", "")\n\t\tmodel:SetAttribute("VettoMotion", "")')
s=s.replace('model:SetAttribute("ActiveAttack", key)','model:SetAttribute("VettoMotionStart", workspace:GetServerTimeNow())\n\t\tmodel:SetAttribute("VettoMotion", key)\n\t\tmodel:SetAttribute("ActiveAttack", key)')
s=s.replace('model:SetAttribute("BeastAuraActive", false)\n\t\t\tmodel:SetAttribute("ActiveAttack", "")','model:SetAttribute("BeastAuraActive", false)\n\t\t\tmodel:SetAttribute("ActiveAttack", "")')
p.write_text(s)
