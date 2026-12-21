"""Fase 3. Parte del archivo editable original. Blender -b -P tools/madara_phase3.py"""
import bpy,sys,hashlib,math,shutil,json,struct
import numpy as np
from pathlib import Path
from math import radians as rad,pi,sin,cos,sqrt,atan2,acos
from mathutils import Vector,Matrix,Quaternion
base=Path(__file__).resolve().parents[1]/'art/Personajes/Madara'
src=base/'Madara.blend'
out=base/'Fase3'
clips=out/'Animaciones'
tex=out/'Texturas'
for d in [out,clips,tex,out/'VFX']:d.mkdir(parents=True,exist_ok=True)
def digest():return hashlib.sha256(src.read_bytes()).hexdigest()
original=digest()
assert bpy.app.background and original=='4f4b3994b5be206b2ec40a0c24edcc12c07c69f31f9fc682cb17008bc30d4a19'
bpy.ops.wm.open_mainfile(filepath=str(src))
bpy.context.preferences.filepaths.save_version=0
sc=bpy.context.scene
rig=bpy.data.objects['Madara']
pieces=[o for o in sc.objects if o.type=='MESH']
bones=rig.data.bones
pb=rig.pose.bones
sc.render.fps=30
sc.render.fps_base=1
tree={b.name:b.parent.name if b.parent else None for b in bones}
assert len(bones)==17 and len(pieces)==52 and list(tree.values()).count(None)==1
assert all(b.length>.01 and (b.name=='Root' or b.parent_recursive[-1].name=='Root') for b in bones)
for s in ('.L','.R'):
    for parent,kid in [('UpperArm','Forearm'),('Forearm','Hand'),('Thigh','Shin'),('Shin','Foot')]:
        a,b=bones[parent+s],bones[kid+s]
        assert b.parent==a and (b.head_local-a.tail_local).length<.00001
assert sum(len(o.data.loop_triangles) for o in pieces)==19610
assert all(o.parent==rig and o.modifiers[0].object==rig and o.data.uv_layers.active for o in pieces)
atlas=bpy.data.materials['Madara | Sumi']
shutil.copyfile(base/'Madara_Albedo.png',tex/'Madara_Albedo.png')
im=next(n.image for n in atlas.node_tree.nodes if n.type=='TEX_IMAGE')
im.filepath=str(tex/'Madara_Albedo.png')
if not im.packed_file: im.pack()
def clamp(v):return min(1,max(0,v))
# Suavizar únicamente el nacimiento de las piezas móviles, sin desplazar la malla en reposo.
for o in pieces:
    n=o.vertex_groups[0].name
    if n not in ('Mane','Mantle'):continue
    g=o.vertex_groups.new(name='Head' if n=='Mane' else 'Root')
    for v in o.data.vertices:
        z=(o.matrix_world@v.co).z
        w=clamp((z-6.96)/1.30 if n=='Mane' else (z-3.56)/.88)
        if w:
            g.add([v.index],w,'REPLACE')
            if w>=1:o.vertex_groups[n].remove([v.index])
            else:o.vertex_groups[n].add([v.index],1-w,'REPLACE')
cloud=[]; bybone={k:[] for k in tree}
for o in pieces:
    for v in o.data.vertices:
        assert 1<=len(v.groups)<=4 and abs(sum(g.weight for g in v.groups)-1)<1e-5
        for g in v.groups:bybone[o.vertex_groups[g.group].name].append((len(cloud),g.weight))
        cloud.append(tuple(o.matrix_world@v.co)+(1,))
cloud=np.array(cloud)
assert abs(np.ptp(cloud[:,2])-10)<.001 and min(cloud[:,2])>-.001
assert all(bybone.values())
audit={'sha256':original,'bones':tree,'vertices':len(cloud),'triangles':19610,'meshes':{o.name:[g.name for g in o.vertex_groups] for o in pieces},'height':float(np.ptp(cloud[:,2]))}
weighted={}
for b,v in bybone.items():
    i,w=np.array(v).T;i=i.astype(int);weighted[b]=(i,cloud[i]*w[:,None])
basis={b.name:b.matrix_local.to_quaternion() for b in bones}
def X(x):return Quaternion((1,0,0),rad(x))
def Y(x):return Quaternion((0,1,0),rad(x))
def Z(x):return Quaternion((0,0,1),rad(x))
def height(rot):
    m={};h=np.zeros(len(cloud))
    for b in bones:
        n=b.name;v=b.head_local
        a=Matrix.Translation(v)@rot[n].to_matrix().to_4x4()@Matrix.Translation(-v)
        m[n]=m[tree[n]]@a if tree[n] else a
        idx,w=weighted[n];h[idx]+=w@np.array(m[n][2])
    return float(h.min())
def pose(lean=3,yaw=-4,knee=12,head=4,R=(65,4,14),L=(65,1,12),roll=0,fall=0,shift=0,cape=0,hair=0):
    return np.array([lean,yaw,knee,head,*R,*L,roll,fall,shift,cape,hair],float)
rest=pose()
keys={
'Attack1':[(0,rest),(6,pose(9,-18,22,0,(56,-12,51),(68,28,24),-4)),(11,pose(10,-32,34,-3,(55,-28,71),(73,41,26),-6)),(15,pose(16,23,24,-8,(80,75,7),(47,-18,39),6,shift=-.22,hair=12)),(17,pose(16,25,24,-8,(80,74,6),(49,-18,37),6,shift=-.22,hair=14)),(23,pose(11,9,26,-3,(69,36,36),(58,0,25),3)),(34,rest)],
'Attack2':[(0,rest),(9,pose(11,5,31,6,(63,25,46),(63,25,46))),(18,pose(5,12,27,3,(69,49,64),(70,46,63),hair=9)),(24,pose(-6,18,18,-5,(58,64,53),(68,41,55),hair=16)),(30,pose(12,-22,36,-6,(46,12,41),(78,74,6),-4,shift=-.18,cape=6,hair=19)),(34,pose(13,-25,34,-8,(44,8,38),(78,75,4),-4,shift=-.18,hair=20)),(46,pose(4,-13,20,1,(52,0,21),(70,38,15),hair=4)),(60,rest)],
'PowerUp':[(0,rest),(14,pose(13,0,31,14,(61,20,50),(61,20,50),hair=4)),(26,pose(16,0,39,10,(62,35,59),(62,35,59),hair=9)),(32,pose(-9,0,9,-15,(26,-14,9),(26,-14,9),cape=10,hair=25)),(37,pose(-7,0,9,-10,(30,-10,12),(30,-10,12),cape=6,hair=31)),(52,pose(-3,0,12,-4,(36,0,16),(36,0,16),cape=4,hair=20)),(65,pose(1,-2,13,3,(49,3,18),(49,3,18),hair=12)),(80,rest)],
'Damage':[(0,rest),(4,pose(-16,-16,22,-16,(45,-22,16),(36,-8,12),9,shift=.21,hair=-4)),(8,pose(-8,-13,32,-6,(53,-19,26),(48,-5,14),8,shift=.19,hair=10)),(15,pose(13,4,29,9,(62,17,36),(63,10,23))), (26,rest)],
'Death':[(0,rest),(6,pose(-12,-13,24,-12,(45,-4,23),(47,-5,12),6)),(18,pose(23,7,54,21,(68,9,26),(61,12,20),-6)),(27,pose(27,4,67,22,(72,3,13),(69,-3,15),-4,fall=-11,shift=.4)),(38,pose(8,0,43,14,(49,-6,14),(48,2,17),fall=-51,shift=2.46,hair=-12)),(45,pose(3,0,18,13,(42,3,8),(33,5,10),fall=-92,shift=3.65,hair=-18)),(49,pose(6,1,19,19,(44,6,11),(36,6,14),fall=-86,shift=3.73,hair=-14)),(58,pose(2,0,9,6,(46,6,8),(37,2,11),fall=-91,shift=3.8,hair=-14)),(76,pose(2,0,9,6,(46,6,8),(37,2,11),fall=-91,shift=3.8,hair=-14))]}
lengths={'Idle':120,'Walk':48,'Run':26,**{n:v[-1][0] for n,v in keys.items()}}
events={'Walk':[(1,'StepL'),(25,'StepR')],'Run':[(1,'StepL'),(14,'StepR')],'Attack1':[(16,'Impact')],'Attack2':[(19,'Seal'),(31,'Release')],'PowerUp':[(15,'Charge'),(33,'Burst'),(66,'Fade')],'Damage':[(5,'Hit')],'Death':[(46,'Fall')]}
def sample(k,f):
    for (t,a),(u,b) in zip(k,k[1:]):
        if f<=u:
            p=clamp((f-t)/(u-t));return a+(b-a)*p*p*(3-2*p)

def anim(n,f):
    phase=2*pi*f/lengths[n];u=sin(phase);c=cos(phase)
    move=n in ('Run','Walk');run=n=='Run'
    lift=sway=0
    if n=='Idle':
        a=pose(lean=3+.65*u,head=4-.52*u,hair=1.5*sin(phase-.7))
    elif move:
        a=pose(lean=(19 if run else 7)+1.6*sin(2*phase),yaw=(12 if run else 6)*c,roll=2.3*u,head=-12 if run else -2,cape=(10 if run else 4)+2*cos(phase*2),hair=(27 if run else 9)+3*sin(2*phase-.6))
        sway=(.07 if run else .12)*u
        lift=.16*max(0,-cos(2*phase+.9))**2 if run else 0
    else:a=sample(keys[n],f)
    lean,yaw,knee,head,dr,sr,er,dl,sl,el,roll,fall,shift,cape,hair=a
    lag=(sample(keys[n],max(0,f-4))[0]-lean)*.24 if n in keys else 0
    rot={'Root':X(fall),'Spine':Z(yaw)@Y(roll)@X(lean),'Head':Z(-yaw*.72)@Y(-roll*.7)@X(head),'Mane':X(hair-.36*lean+lag)@Z(-.46*yaw),'Mantle':X(cape+.06*(knee-12)+lag*.25)}
    for s,t,d,sw,e in [(1,'.L',dl,sl,el),(-1,'.R',dr,sr,er)]:
        bend=knee;thigh=-.48*knee;toe=0
        if move:
            step=s*c;flight=max(0,-s*u)
            bend=(22 if run else 14)+(65 if run else 37)*flight**1.6+6*max(0,s*u)
            thigh=-(31 if run else 18)*step-.48*bend
            toe=(29 if run else 13)*flight
            d=64 if run else 66
            sw=-(41 if run else 21)*step-(11 if run else 1)
            e=(52 if run else 21)-(15 if run else 8)*step
        rot['Thigh'+t]=X(thigh)
        rot['Shin'+t]=X(bend)
        rot['Foot'+t]=X(-thigh-bend+toe)
        arm=X(-sw)@Y(s*d)
        axis=Vector((s,0,0))
        swing=axis.rotation_difference(arm@axis)
        rot['UpperArm'+t]=swing
        rot['Forearm'+t]=swing.inverted()@arm@Z(-s*e)
        rot['Hand'+t]=Z(-s*min(6,e*.08))
    return rot,Vector((sway,shift,lift-height(rot)))
rig.animation_data_create()
def use(a):
    rig.animation_data.action=a
    if a:rig.animation_data.action_slot=a.slots[0]
    else:
        for b in pb:b.matrix_basis=Matrix.Identity(4)
    sc.frame_set(1)
actions={}
for n,end in lengths.items():
    a=actions[n]=bpy.data.actions.new(n)
    a.use_fake_user=True;a.use_cyclic=n not in keys
    rig.animation_data.action=a
    for f,name in events.get(n,[]):a.pose_markers.new(name).frame=f
    last={}
    for f in range(end+1):
        rot,loc=anim(n,f)
        for k,q in rot.items():
            p=pb[k];p.rotation_mode='QUATERNION'
            val=basis[k].inverted()@q@basis[k]
            if k in last and val.dot(last[k])<0:val.negate()
            last[k]=val;p.rotation_quaternion=val
            p.keyframe_insert('rotation_quaternion',frame=f+1,group=k)
        pb['Root'].location=basis['Root'].inverted()@loc
        pb['Root'].keyframe_insert('location',frame=f+1,group='Root')
    assert a.frame_range[1]==end+1
    print('ACTION',n,a.frame_range[:],flush=True)
    use(None)
audit['clips']=lengths;audit['events']=events
# Datos triangulados de la postura inicial del catálogo. Se leen del archivo evaluado.
def statue():
    use(actions['Idle']);sc.frame_set(1)
    graph=bpy.context.evaluated_depsgraph_get()
    triangles=[]
    for obj in pieces:
        o=obj.evaluated_get(graph);me=o.data;me.calc_loop_triangles()
        for tri in me.loop_triangles:
            m=me.materials[tri.material_index]
            corners=[]
            for i in tri.vertices:
                x,y,z=o.matrix_world@me.vertices[i].co
                corners.append((x,z,-y))
            triangles.append((m.name[-6:],corners))
    (out/'Vista.json').write_text(json.dumps(triangles))
    use(None)
statue()
if 'preview' in sys.argv:
    sc.render.engine='CYCLES';sc.cycles.samples=2;sc.cycles.max_bounces=0;sc.cycles.use_denoising=False
    sc.world.color=(1.15,1.15,1.15);sc.render.film_transparent=True
    sc.render.resolution_percentage=100;sc.render.resolution_x=320;sc.render.resolution_y=384
    cam=bpy.data.cameras.new('Check');ob=bpy.data.objects.new('Check',cam);sc.collection.objects.link(ob);sc.camera=ob
    cam.type='ORTHO';cam.ortho_scale=11.5
    for n,f,az in [('Idle',1,0),('Attack1',16,45),('Attack2',19,0),('Attack2',31,-45),('Run',7,58),('Walk',1,30),('PowerUp',33,12),('Damage',5,15),('Death',65,68)]:
        use(actions[n]);sc.frame_set(f)
        a=rad(az);el=rad(10 if n!='Death' else 30)
        ob.location=Vector((0,3 if n=='Death' else 0,2 if n=='Death' else 5))+25*Vector((sin(a)*cos(el),-cos(a)*cos(el),sin(el)))
        ob.rotation_euler=(pi/2-el,0,a)
        if n=='Death':cam.ortho_scale=14
        sc.render.filepath=str(out/(n+str(f)+'.png'));bpy.ops.render.render(write_still=True)
    sys.exit(0)

# Cuatro capas independientes de sprites, cada una en su colección. Fuera de la exportación del rig.
fxroot=bpy.data.collections.new('07 • VFX | Preview')
sc.collection.children.link(fxroot)
fxroot.hide_viewport=True;fxroot.hide_render=True
y,x=np.mgrid[-1:1:192j,-1:1:192j]
r=np.hypot(x,y)
def sat(v):return np.clip(v,0.,1.)
t=(y+1)/2
f=x+.16*np.sin(8*y+.4)*t+.09*np.cos(12*y)*t
width=.61*(1-t)**.85*(.45+np.sin(pi*t))
aura=sat((width-abs(f))*12)*sat(t*8)*(.34+.66*np.exp(-np.abs(f)*6))
aura=sat(aura+sat((width*.48-abs(x+.29+.14*np.sin(y*5)))*13)*sat(t*6)*(1-t)*.85)
spark=sat(np.exp(-abs(x*y)*360-r*r*8)*1.2+np.exp(-r*7)*.76)
edge=.51*(1-abs(y))**.7-abs(x+.09*y)
crystal=sat(edge*120)
ring=sat(.85*np.exp(-abs(r-.74)*37)+np.exp(-abs(r-.74)*105)+.34*np.exp(-r*3))
def sprite(name,mask,color):
    pixels=np.ones((192,192,4),'f');pixels[:,:,3]=mask
    if name=='Cristales':
        pixels[:,:,:3]=np.where((x+.09*y>0)[:,:,None],[.17,.10,.19],[.035,.025,.08])
        pixels[(edge<.04)|(abs(x+.09*y)<.012),:3]=[.92,.045,.15]
    im=bpy.data.images.new(name,width=192,height=192,alpha=True)
    im.pixels.foreach_set(pixels.ravel());im.update();im.file_format='PNG'
    im.filepath_raw=str(tex/(name+'.png'));im.save();im.pack()
    (out/'VFX'/(name+'.rgba')).write_bytes((pixels[::-1]*255).round().astype('uint8').tobytes())
    m=bpy.data.materials.new('FX | '+name);m.use_nodes=True
    nt=m.node_tree
    output=next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL')
    uv=nt.nodes.new('ShaderNodeTexImage');uv.image=im
    tr=nt.nodes.new('ShaderNodeBsdfTransparent');emit=nt.nodes.new('ShaderNodeEmission');mix=nt.nodes.new('ShaderNodeMixShader')
    emit.inputs[0].default_value=(*color,1)
    if name=='Cristales':nt.links.new(uv.outputs[0],emit.inputs[0])
    nt.links.new(uv.outputs[1],mix.inputs[0]);nt.links.new(tr.outputs[0],mix.inputs[1]);nt.links.new(emit.outputs[0],mix.inputs[2]);nt.links.new(mix.outputs[0],output.inputs[0])
    col=bpy.data.collections.new(name);fxroot.children.link(col)
    e=bpy.data.objects.new('FX_'+name,None);col.objects.link(e);e.parent=rig
    e.empty_display_size=.1
    for i in range({'Aura':9,'Particulas':18,'Cristales':6,'Aparicion':1}[name]):
        a=i*2.4;radius=3.6
        if name=='Aparicion':w=h=5;loc=(0,1,5)
        elif name=='Aura':w=1.85;h=3.8;loc=(3.05*cos(a),2.45+.8*sin(a),3.5+i*.35)
        elif name=='Particulas':w=.14;h=.24;loc=(radius*cos(a),2*sin(a),.6+(i*2.35)%8)
        else:w=.75;h=.68+.25*sin(a);loc=((3.9+.3*cos(a))*(-1)**i,1.5*sin(a),2.3+i*1.23)
        me=bpy.data.meshes.new(name)
        me.from_pydata([(-w,0,-h),(w,0,-h),(w,0,h),(-w,0,h)],[],[(0,1,2,3)])
        layer=me.uv_layers.new()
        for l,v in zip(layer.data,[(0,0),(1,0),(1,1),(0,1)]):l.uv=v
        me.materials.append(m)
        ob=bpy.data.objects.new(name+str(i),me);col.objects.link(ob);ob.parent=e;ob.location=loc
        if name=='Aparicion':
            expr='max(0.001,min(1.2,(frame-1)*0.08)) if frame<17 else 0.001'
            for j in (0,2):ob.driver_add('scale',j).driver.expression=expr
        else:
            amp={'Aura':.36,'Particulas':1.4,'Cristales':.29}[name]
            ob.driver_add('location',2).driver.expression=f'{loc[2]}+{amp}*sin(frame*{.045 if name=="Cristales" else .12}+{a})'
            ob.rotation_euler.y=.23*sin(a)
for args in [('Aura',aura,(1,.003,.026)),('Particulas',spark,(2,.04,.075)),('Cristales',crystal,(1,1,1)),('Aparicion',ring,(2,.015,.025))]:sprite(*args)
use(actions['Idle']);sc.frame_end=121
bpy.context.view_layer.objects.active=rig;rig.select_set(True)
sc['Fase3']='30 fps | Actions | VFX opcionales en colección 07'
assert digest()==original
bpy.ops.wm.save_as_mainfile(filepath=str(out/'Madara_Fase3.blend'),compress=True)
# Una sola piel de 19 610 triángulos evita duplicar el esqueleto en la importación.
use(None)
bpy.ops.object.select_all(action='DESELECT')
for o in pieces:
    o.data.materials.clear();o.data.materials.append(atlas);o.select_set(True)
bpy.context.view_layer.objects.active=pieces[0];bpy.ops.object.join()
body=pieces[0];body.name='MadaraBody';body.data.name='MadaraBody'
bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
rig.select_set(True);bpy.context.view_layer.objects.active=rig
def export(path,bake):
    bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,object_types={'ARMATURE','MESH'},apply_scale_options='FBX_SCALE_UNITS',axis_forward='Z',axis_up='Y',add_leaf_bones=False,use_mesh_modifiers=False,use_triangles=True,path_mode='COPY',embed_textures=True,bake_anim=bake,bake_anim_use_all_bones=True,bake_anim_use_nla_strips=False,bake_anim_use_all_actions=False,bake_anim_force_startend_keying=True,bake_anim_step=1,bake_anim_simplify_factor=0)
export(out/'Madara_Fase3.fbx',False)
for n,a in actions.items():
    use(a);sc.frame_end=lengths[n]+1
    export(clips/(n+'.fbx'),True)
    use(None)
for path in [out/'Madara_Fase3.fbx',*sorted(clips.glob('*.fbx'))]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc=bpy.context.scene;sc.render.fps=30
    bpy.ops.import_scene.fbx(filepath=str(path),anim_offset=1.0)
    arm,=[o for o in sc.objects if o.type=='ARMATURE']
    mesh,=[o for o in sc.objects if o.type=='MESH']
    assert len(mesh.data.loop_triangles)==19610 and len(arm.data.bones)==17
    assert {b.name:b.parent.name if b.parent else None for b in arm.data.bones}==tree
    assert all(abs(sum(g.weight for g in v.groups)-1)<1e-4 for v in mesh.data.vertices)
    assert any(n.image and n.image.packed_file for n in mesh.data.materials[0].node_tree.nodes if n.type=='TEX_IMAGE')
    if path.stem in lengths:
        action=arm.animation_data.action
        start,end=action.frame_range
        print('VERIFY',path.stem,start,end,flush=True)
        assert abs(end-start-lengths[path.stem])<.1
        def matrix_at(f):
            sc.frame_set(int(f))
            return np.array([np.array(b.matrix) for b in arm.pose.bones])
        first=matrix_at(start)
        if path.stem not in keys:assert np.max(abs(first-matrix_at(end)))<.001
        assert max(np.max(abs(first-matrix_at(start+(end-start)*t))) for t in [.25,.5,.75])>.001
    else:
        assert abs(mesh.dimensions.z-10)<.001
        assert not bpy.data.actions
assert digest()==original
(out/'Revision.json').write_text(json.dumps(audit,indent=2))
print('MADARA OK',flush=True)

