"""Genera un lugar local que prueba activación, restauración y muerte durante Unión."""
from pathlib import Path
import xml.etree.ElementTree as ET

root = ET.Element('roblox', version='4')
def add(parent, cls, name, source=None):
    item = ET.SubElement(parent, 'Item', {'class': cls})
    props = ET.SubElement(item, 'Properties')
    ET.SubElement(props, 'string', name='Name').text = name
    if source:
        ET.SubElement(props, 'ProtectedString', name='Source').text = source
    return item

rs = add(root, 'ReplicatedStorage', 'ReplicatedStorage')
shared = add(rs, 'Folder', 'Shared')
add(shared, 'ModuleScript', 'AssetRegistry', Path('src/shared/AssetRegistry.luau').read_text(encoding='utf8'))
assets = add(rs, 'Folder', 'Assets')
for category, name in [('Characters', 'BC_AntiMagic'), ('Skins', 'BC_AntiMagic_AlterForm')]:
    data = ET.parse(Path('art') / category / name / (name+'MeshData.rbxmx')).getroot()[0]
    data.find("Properties/string[@name='Name']").text = name+'MeshData'
    add(add(assets, 'Folder', category), 'Folder', name).append(data)
server = add(root, 'ServerScriptService', 'ServerScriptService')
for name in ['CharacterModelBuilder', 'AntiMagicUnionAppearance']:
    add(server, 'ModuleScript', name, Path('src/server/Services', name+'.luau').read_text(encoding='utf8'))
add(server, 'Script', 'UnionTest', '''--!strict
local builder=require(script.Parent.CharacterModelBuilder)
local appearance=require(script.Parent.AntiMagicUnionAppearance)
local m=assert(builder.EnsureCharacterTemplate("BC_AntiMagic")):Clone()
m.Parent=workspace
local root=m:FindFirstChild("HumanoidRootPart") :: BasePart
root.Anchored=true
m:PivotTo(CFrame.new(0,5,0)*CFrame.Angles(0,math.pi,0))
local hum=m:FindFirstChildOfClass("Humanoid") :: Humanoid
hum.Health=73
local head=m:FindFirstChild("Head") :: BasePart
local original=head.Transparency
local position=root.CFrame
local function activate()
 m:SetAttribute("ActiveBuffId","DevilUnion")
 appearance.Apply(m)
 assert(m:GetAttribute("AntiMagicUnionModel")=="BC_AntiMagic_AlterForm")
 local folder=m:FindFirstChild("AntiMagicUnionAppearance") :: Folder
 assert(#folder:GetChildren()==15)
 for _,mesh in folder:GetChildren() do
  assert(mesh:IsA("MeshPart") and mesh.Massless and not mesh.CanCollide)
  assert(mesh:FindFirstChildOfClass("WeldConstraint"))
 end
 assert(head.Transparency==1 and hum.Health==73 and root.CFrame==position)
 print("UNION_TEST activated with 15 meshes; health and position preserved")
end
activate()
task.wait(3)
m:SetAttribute("ActiveBuffId",nil)
assert(not m:FindFirstChild("AntiMagicUnionAppearance") and head.Transparency==original)
print("UNION_TEST restored original appearance")
activate()
task.wait(3)
hum.Health=0
task.wait(.2)
assert(not m:FindFirstChild("AntiMagicUnionAppearance"))
print("UNION_TEST death cleanup PASS")
local n=assert(builder.EnsureCharacterTemplate("BC_AntiMagic")):Clone()
n.Parent=workspace
n:SetAttribute("ActiveBuffId","DevilUnion")
task.spawn(appearance.Apply,n)
n:SetAttribute("ActiveBuffId",nil)
task.wait(.2)
assert(not n:FindFirstChild("AntiMagicUnionAppearance"))
n:Destroy()
print("UNION_TEST expired request PASS; ALL PASS")
''')
out=Path('art/Skins/BC_AntiMagic_AlterForm/UnionTest.rbxlx')
ET.ElementTree(root).write(out,encoding='utf8')
print(out)
