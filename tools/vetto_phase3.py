"""Fase 3 de Vetto. Usa exclusivamente el archivo existente y guarda una copia."""
import bpy, sys, hashlib, json, math, numpy as np
from math import pi, sin, cos, radians as rad
from mathutils import Matrix, Quaternion, Vector
from pathlib import Path
base=Path(__file__).resolve().parents[1]/'art'/'Personajes'/'Vetto'
src=base/'Vetto.blend'
out=base/'Fase3'
clips=out/'Animaciones'
tex=out/'Texturas'
for d in [out,clips,tex]:d.mkdir(exist_ok=True,parents=True)
def digest():return hashlib.sha256(src.read_bytes()).hexdigest()
original=digest()
assert bpy.app.background and original=='615401f7320e20862f45111a51c4aacc103437c785234366cb6690f937f7c86f'
bpy.ops.wm.open_mainfile(filepath=str(src))
bpy.context.preferences.filepaths.save_version=0
sc=bpy.context.scene
sc.render.fps=30
rig=bpy.data.objects['Vetto']
pieces=[o for o in sc.objects if o.type=='MESH']
bones=rig.data.bones
tree={b.name:b.parent.name if b.parent else None for b in bones}
assert len(bones)==22 and len(pieces)==268 and list(tree.values()).count(None)==1
assert all(o.parent==rig and o.modifiers[0].object==rig and o['joint'] in bones for o in pieces)
assert all(b.length>.01 and (b.name=='Root' or b.parent_recursive[-1].name=='Root') for b in bones)
def stats():
    return sum(len(o.data.vertices) for o in pieces),sum(len(o.data.loop_triangles) for o in pieces)
initial=stats()
assert initial[1]==15750
# Conectar solo las articulaciones que ya comparten una posición
bpy.context.view_layer.objects.active=rig
bpy.ops.object.mode_set(mode='EDIT')
for b in rig.data.edit_bones:
    if b.parent and (b.head-b.parent.tail).length<1e-5:b.use_connect=True
bpy.ops.object.mode_set(mode='OBJECT')
# Las raíces del cabello y los bordes de la ropa quedan sujetos en el nacimiento.
def clamp(v):return min(1,max(0,v))
for o in pieces:
    n=o['joint']
    if n.startswith(('Mane','Drape')) or n=='Tabard':
        p='Head' if n.startswith('Mane') else 'Pelvis'
        g=o.vertex_groups.new(name=p)
        for v in o.data.vertices:
            z=(o.matrix_world@v.co).z
            w=clamp((z-7.1)/1.58) if p=='Head' else clamp((z-4.14)/.96)
            if w>0:
                g.add([v.index],w,'REPLACE')
                if w>=1:o.vertex_groups[n].remove([v.index])
                else:o.vertex_groups[n].add([v.index],1-w,'REPLACE')
# Anclas de efecto en las manos, sin añadir huesos ni polígonos
for s,t in [(1,'.L'),(-1,'.R')]:
    e=bpy.data.objects.new('FX_Fist'+t,None)
    rig.users_collection[0].objects.link(e)
    e.empty_display_type='SPHERE';e.empty_display_size=.09
    e.parent=rig;e.parent_type='BONE';e.parent_bone='Hand'+t
    e.location=(0,0,0)
# Conservar todos los materiales, afinar el metal y la laca
for name,hexcode,metal,rough in [('gold','efb646',.68,.28),('shine','ffe8a1',.58,.22),('brass','b77831',.62,.36),('purple','48236b',.24,.32),('violet','7548a4',.22,.31),('plum','2c163f',.15,.42)]:
    if name not in bpy.data.materials:continue
    m=bpy.data.materials[name]
    bs=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
    m.diffuse_color=tuple(((int(hexcode[j:j+2],16)/255+.055)/1.055)**2.4 for j in [0,2,4])+(1,)
    bs.inputs['Base Color'].default_value=m.diffuse_color
    bs.inputs['Metallic'].default_value=metal;bs.inputs['Roughness'].default_value=rough
def png(name,pix,alpha=False):
    h,w=pix.shape[:2]
    im=bpy.data.images.new(name,width=w,height=h,alpha=alpha)
    im.pixels.foreach_set(np.ascontiguousarray(pix,dtype=np.float32).ravel())
    im.update();im.filepath_raw=str(tex/(name+'.png'));im.file_format='PNG';im.save()
    im.pack();im.use_fake_user=True
    return im
names=sorted(set(m.name for o in pieces for m in o.data.materials))
pal=np.ones((3,8,8,4))
for j,n in enumerate(names):
    m=bpy.data.materials[n]
    bs=next(a for a in m.node_tree.nodes if a.type=='BSDF_PRINCIPLED')
    pal[0,j//8,j%8,:3]=np.maximum(0,1.055*np.array(m.diffuse_color[:3])**(1/2.4)-.055)
    for i,k in [(1,'Metallic'),(2,'Roughness')]:pal[i,j//8,j%8,:3]=bs.inputs[k].default_value
ims=[png('Vetto_'+n,a.repeat(32,0).repeat(32,1)) for n,a in zip(['Albedo','Metalness','Roughness'],pal)]
for o in pieces:
    me=o.data;uv=me.uv_layers.new(name='Palette')
    for p in me.polygons:
        idx=names.index(me.materials[p.material_index].name)
        for i,j in enumerate(p.loop_indices):
            a=2*pi*i/len(p.loop_indices)
            uv.data[j].uv=((idx%8+.5+.21*cos(a))/8,(idx//8+.5+.21*sin(a))/8)
# Dos máscaras blancas de partícula con transparencia
y,x=np.mgrid[-1:1:512j,-1:1:512j]
r=np.hypot(x,y)
star=np.clip(np.exp(-r*6)*.58+np.exp(-abs(x*y)*220-r*r*3)*1.45,0,1)
claw=np.zeros_like(x)
for k in [-1,0,1]:
    t=(y+.76-.07*k)/1.48
    z=abs(x-.31*k-.24*np.sin(t*pi)+.18-t*.16)
    claw=np.maximum(claw,np.clip((.055*np.sin(pi*np.clip(t,0,1))**.8*(1.4-t)-z)*190,0,1))
for name,a in [('Spark',star),('Claw',claw)]:
    pix=np.ones((256,256,4));pix[:,:,3]=a.reshape(256,2,256,2).mean(axis=(1,3))
    png(name,pix,True)
def Q(axis,a):return Quaternion(axis,rad(a))
def X(a):return Q((1,0,0),a)
def Y(a):return Q((0,1,0),a)
def Z(a):return Q((0,0,1),a)
# Cada guía controla inclinación, giro, rodillas, cabeza y ambos brazos.
rest=[6,0,10,-1, 54,4,20, 54,4,20, 0,0,0]
def pose(**kw):
    a=dict(zip('lean yaw bend head dr sr er dl sl el roll fall slide'.split(),rest))
    a.update(kw)
    return list(a.values())
guides={
'Attack1':[(0,rest),(7,pose(lean=11,yaw=-19,bend=22,dr=41,sr=-18,er=48,dl=57,sl=23,el=31,roll=-5)),(12,pose(lean=7,yaw=-29,bend=28,dr=36,sr=-30,er=62,dl=54,sl=32,el=20,roll=-7)),(16,pose(lean=15,yaw=22,bend=19,dr=73,sr=85,er=9,dl=40,sl=-21,el=39,roll=6,slide=-.29)),(19,pose(lean=16,yaw=27,bend=20,dr=72,sr=84,er=7,dl=38,sl=-26,el=35,roll=7,slide=-.32)),(25,pose(lean=10,yaw=10,bend=23,dr=55,sr=30,er=52,dl=49,sl=-7,el=26,roll=2)),(36,rest)],
'Attack2':[(0,rest),(10,pose(lean=19,bend=39,dr=53,sr=23,er=56,dl=53,sl=23,el=56,head=11)),(23,pose(lean=-11,bend=6,dr=47,sr=148,er=24,dl=47,sl=148,el=24,head=-12)),(30,pose(lean=-14,bend=4,dr=56,sr=157,er=15,dl=56,sl=157,el=15,head=-8)),(37,pose(lean=40,bend=61,dr=61,sr=69,er=7,dl=61,sl=69,el=7,head=-21,slide=-.27)),(41,pose(lean=44,bend=64,dr=63,sr=60,er=10,dl=63,sl=60,el=10,head=-25,slide=-.26)),(49,pose(lean=30,bend=45,dr=54,sr=39,er=19,dl=54,sl=39,el=19,head=-14)),(66,rest)],
'Damage':[(0,rest),(4,pose(lean=-18,yaw=-17,bend=24,head=-21,dr=31,sr=-20,er=17,dl=36,sl=-3,el=18,roll=9,slide=.29)),(8,pose(lean=-11,yaw=-14,bend=32,head=-9,dr=36,sr=-28,er=24,dl=40,sl=-10,el=28,roll=7,slide=.21)),(15,pose(lean=15,yaw=4,bend=25,head=7,dr=51,sr=15,er=30,dl=50,sl=12,el=26)),(25,rest)],
'Death':[(0,rest),(7,pose(lean=-15,bend=20,head=-12,dr=31,sr=-9,dl=30,sl=-8)),(19,pose(lean=25,bend=54,head=22,dr=58,sr=3,er=38,dl=55,sl=5,el=39,roll=5)),(27,pose(lean=19,bend=62,head=18,fall=-15,slide=.42)),(37,pose(lean=2,bend=38,head=10,fall=-43,dr=34,dl=39,slide=1.94)),(44,pose(lean=-1,bend=9,head=4,fall=-86,dr=26,dl=30,er=7,el=9,slide=3.7)),(48,pose(lean=5,bend=14,head=9,fall=-82,dr=29,dl=32,er=9,el=10,slide=3.78)),(56,pose(lean=0,bend=4,head=5,fall=-89,dr=31,dl=35,sr=-12,sl=-16,er=2,el=4,slide=3.82)),(72,pose(lean=0,bend=4,head=5,fall=-89,dr=31,dl=35,sr=-12,sl=-16,er=2,el=4,slide=3.82))]}
def sample(keys,f):
    for (t,a),(u,b) in zip(keys,keys[1:]):
        if f<=u:
            p=clamp((f-t)/(u-t));p=p*p*(3-2*p)
            return [x+(y-x)*p for x,y in zip(a,b)]
lengths={'Idle':96,'Walk':42,'Run':26,**{n:ks[-1][0] for n,ks in guides.items()}}
events={'Walk':[(1,'StepL'),(22,'StepR')],'Run':[(1,'StepL'),(14,'StepR')],'Attack1':[(17,'Impact')],'Attack2':[(24,'Charge'),(38,'Claw')],'Damage':[(5,'Hit')],'Death':[(45,'Fall')]}

pb=rig.pose.bones
basis={b.name:b.matrix_local.to_quaternion() for b in bones}
def local(n,q):return basis[n].inverted()@q@basis[n]
def anim(n,f):
    phase=2*pi*f/lengths[n];c=cos(phase);u=sin(phase)
    run=n=='Run';move=n in ('Walk','Run')
    sway=lift=0
    if n=='Idle':
        a=pose(lean=6+2*u,yaw=2.7*c,bend=12+5*u,head=-1-3*u,dr=52+3*u,dl=52+3*u,er=21+5*c,el=21+5*c,sr=5+3*u,sl=5+3*u)
        sway=.048*c
    elif move:
        a=pose(lean=(17 if run else 8)+2*sin(2*phase),yaw=(11 if run else 6)*c,bend=19 if run else 12,roll=3*u,head=-9 if run else -3)
        sway=(.09 if run else .14)*u
        lift=.135*max(0,-cos(2*phase))**2 if run else 0
    else:a=sample(guides[n],f)
    lean,yaw,bend,head,dr,sr,er,dl,sl,el,roll,fall,slide=a
    lag=sin(phase-.5)*2 if not n in guides else (sample(guides[n],max(0,f-4))[0]-lean)*.32
    rot={'Root':Quaternion(),'Pelvis':X(fall),'Torso':Z(yaw)@Y(roll)@X(lean),'Head':Z(-yaw*.72)@Y(-roll*.6)@X(head),'Mane':X(-lean*.44+lag)@Z(-yaw*.32),'Tabard':X(-.41*bend-(12 if move else 0)+lag*.4)}
    for s,t,d,sw,e in [(1,'.L',dl,sl,el),(-1,'.R',dr,sr,er)]:
        step=s*c;flight=max(0,-s*u)
        knee=bend
        thigh=-.49*bend
        toe=0
        if move:
            knee+=flight**1.6*(51 if run else 31)
            thigh=-(34 if run else 20)*step-knee*.52
            toe=flight*(23 if run else 13)
            d=53 if run else 56
            sw=-(40 if run else 23)*step-(7 if run else 1)
            e=(47 if run else 21)-(14 if run else 7)*step
        rot['Thigh'+t]=X(thigh)
        rot['Shin'+t]=X(knee)
        rot['Foot'+t]=X(-thigh-knee+toe)
        arm=X(-sw)@Y(s*d)
        axis=Vector((s,0,0))
        swing=axis.rotation_difference(arm@axis)
        rot['UpperArm'+t]=swing
        rot['Forearm'+t]=swing.inverted()@arm@Z(-s*e)
        rot['Hand'+t]=Z(-s*min(7,e*.12))
        rot['Drape'+t]=X(.55*thigh)@Y(-s*(bend*.08+abs(lag)*.32))
        rot['Mane'+t]=X(lag*.6)@Y(-s*(1.5+abs(lag)*.35))
    if n=='Attack2':
        rot['Mane']=X(-head*.8-max(0,lean)*.16+max(-3,lag*.35))@Z(-yaw*.32)
    return rot,Vector((sway,slide,lift))
# Evaluación vectorizada de los pesos y del contacto con el suelo
cloud={n:[] for n in bones.keys()}
for o in pieces:
    for v in o.data.vertices:
        assert 1<=len(v.groups)<=4 and abs(sum(g.weight for g in v.groups)-1)<1e-5
        cloud[o['joint']].append(tuple(o.matrix_world@v.co)+(1,))
cloud={n:np.array(v) for n,v in cloud.items() if v}
def height(rot):
    world={};lo=100
    for b in bones:
        n=b.name
        m=Matrix.Translation(b.head_local)@rot[n].to_matrix().to_4x4()@Matrix.Translation(-b.head_local)
        world[n]=world[tree[n]]@m if tree[n] else m
        if n in cloud:lo=min(lo,float((cloud[n]@np.array(world[n][2])).min()))
    return lo
rig.animation_data_create()
def activate(a):
    rig.animation_data.action=a
    if a and len(a.slots):rig.animation_data.action_slot=a.slots[0]
def clear():
    activate(None)
    for p in pb:p.matrix_basis=Matrix.Identity(4)
    sc.frame_set(1)
actions={}
for n,end in lengths.items():
    a=actions[n]=bpy.data.actions.new(n)
    a.use_fake_user=True
    a.use_cyclic=n not in guides
    activate(a)
    for f,title in events.get(n,[]):a.pose_markers.new(title).frame=f
    last={}
    for f in range(end+1):
        rot,pos=anim(n,f)
        pos.z-=height(rot)
        for b,q in rot.items():
            p=pb[b];p.rotation_mode='QUATERNION'
            value=local(b,q)
            if b in last and value.dot(last[b])<0:value.negate()
            last[b]=value
            p.rotation_quaternion=value
            p.keyframe_insert('rotation_quaternion',frame=f+1,group=b)
        p=pb['Pelvis'];p.location=basis['Pelvis'].inverted()@pos
        p.keyframe_insert('location',frame=f+1,group='Pelvis')
    assert a.frame_range[1]==end+1
    print('CLIP',n,end+1,flush=True)
    clear()
sc.frame_start=1;sc.frame_end=97
assert stats()==initial and digest()==original
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Vetto_Fase3.blend'),compress=True)
# La unión se hace después de guardar la versión editable
mat=bpy.data.materials.new('Vetto_Atlas')
mat.use_nodes=True
bs=next(n for n in mat.node_tree.nodes if n.type=='BSDF_PRINCIPLED')
node=mat.node_tree.nodes.new('ShaderNodeTexImage')
node.image=ims[0]
mat.node_tree.links.new(node.outputs[0],bs.inputs['Base Color'])
bpy.ops.object.select_all(action='DESELECT')
for o in pieces:
    o.data.materials.clear();o.data.materials.append(mat)
    o.select_set(True)
bpy.context.view_layer.objects.active=pieces[0]
bpy.ops.object.join()
ob=bpy.context.object
ob.name='VettoBody';ob.data.name='VettoBody'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
rig.select_set(True);bpy.context.view_layer.objects.active=rig
def export(path,animated):
    bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,object_types={'ARMATURE','MESH'},apply_scale_options='FBX_SCALE_UNITS',axis_forward='Z',axis_up='Y',add_leaf_bones=False,use_armature_deform_only=False,use_mesh_modifiers=False,use_triangles=True,path_mode='COPY',embed_textures=True,bake_anim=animated,bake_anim_use_all_bones=True,bake_anim_use_nla_strips=False,bake_anim_use_all_actions=False,bake_anim_force_startend_keying=True,bake_anim_step=1,bake_anim_simplify_factor=0)
export(out/'Vetto_Fase3.fbx',False)
for n,a in actions.items():
    activate(a);sc.frame_end=lengths[n]+1;sc.frame_set(1)
    export(clips/(n+'.fbx'),True)
    clear()
assert digest()==original
(out/'Rig.json').write_text(json.dumps(dict(source=original,parents=tree,frames={n:l+1 for n,l in lengths.items()},events=events,triangles=initial[1],vertices=initial[0]),indent=2))
print('OK',initial,flush=True)
