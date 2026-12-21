"""Blender 5.3, modo background. Abrir una COPIA de Jogo.blend como entrada."""
import bpy, bmesh, math, json, sys, hashlib, os
from mathutils import Vector, Matrix, Quaternion
from mathutils.bvhtree import BVHTree
from math import radians as rad, pi, sin, cos, sqrt, acos, atan2
import numpy as np
from pathlib import Path
assert bpy.app.background
out=Path(__file__).resolve().parents[1]/'art'/'Personajes'/'Jogo'/'V2'
src=Path(bpy.data.filepath)
original=out.parent/'Jogo.blend'
assert src.resolve()!=original.resolve() and hashlib.sha256(src.read_bytes()).digest()==hashlib.sha256(original.read_bytes()).digest()
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
sc=bpy.context.scene
O=bpy.data.objects
rig=O['Jogo'];pb=rig.pose.bones
assert len(pb)==19 and len(O['Corteza y cráter'].data.vertices)==480
sc.render.fps=30
sc.render.fps_base=1
S=45
def W(p):return Vector(p)/S
def active(o):
    bpy.ops.object.select_all(action='DESELECT')
    o.select_set(True);bpy.context.view_layer.objects.active=o
def meshes(prop=False):
    return [o for o in sc.objects if o.type=='MESH' and (o.parent==O['Agarre'])==prop]
def contact(prop=False,check=False):
    # Every source mesh is a single component. Group physically intersecting
    # objects in the evaluated pose; never connect the prop to the character.
    graph=bpy.context.evaluated_depsgraph_get()
    items=[];parent={};nt=0
    def root(n):
        while parent[n]!=n:n=parent[n]
        return n
    for o in meshes(prop):
        ev=o.evaluated_get(graph);me=ev.data
        n=o.name;parent[n]=n
        vs=[ev.matrix_world@v.co for v in me.vertices]
        if check:
            bm=bmesh.new();bm.from_mesh(me)
            nt+=sum(len(f.verts)-2 for f in bm.faces)
            assert all(e.is_manifold and e.is_contiguous for e in bm.edges),n
            assert all(f.calc_area()>1e-10 for f in bm.faces),n
            assert bm.calc_volume(signed=True)>0,n
            frontier=[next(iter(bm.verts))];seen=set(frontier)
            for v in frontier:
                for e in v.link_edges:
                    p=e.other_vert(v)
                    if p not in seen:seen.add(p);frontier.append(p)
            assert len(seen)==len(bm.verts),n
            bm.free()
        pts=list(zip(*vs));lo=list(map(min,pts));hi=list(map(max,pts))
        tree=BVHTree.FromPolygons(vs,[p.vertices[:] for p in me.polygons],epsilon=.00001)
        for k,a,b,other in items:
            if root(k)==root(n) or any(hi[j]<a[j] or lo[j]>b[j] for j in range(3)):continue
            if tree.overlap(other):parent[root(n)]=root(k)
        items.append((n,lo,hi,tree))
    groups={}
    for n in parent:groups.setdefault(root(n),[]).append(n)
    groups=sorted(groups.values(),key=len,reverse=True)
    return nt,groups[1:]
if 'base' in args:
    for prop in [False,True]:print('BASE',prop,contact(prop,True))
    sys.exit(0)


def edit(o,fn):
    for v in o.data.vertices:
        xyz=(v.co+o.location)*S
        v.co=W(fn(v.index,*xyz))-o.location
    o.data.update()
def tint(code):
    key='Tinte '+code
    if key in bpy.data.materials:return bpy.data.materials[key]
    m=bpy.data.materials['Tinte 292631'].copy();m.name=key
    c=tuple(((x/255+.055)/1.055)**2.4 for x in bytes.fromhex(code))+(1,)
    m.diffuse_color=c;m.node_tree.nodes.get('Principled BSDF').inputs[0].default_value=c
    return m
def bands(o,slots,fn):
    offset=len(o.data.materials)
    for h in slots:o.data.materials.append(tint(h))
    for p in o.data.polygons:
        i=fn(p.index)
        if i!=None:p.material_index=offset+i
def thin(o,width,rows):
    bm=bmesh.new();bm.from_mesh(o.data);bm.verts.ensure_lookup_table()
    edges=[e for e in bm.edges if e.verts[0].index//width==e.verts[1].index//width and e.verts[0].index//width in rows]
    bmesh.ops.dissolve_edges(bm,edges=edges,use_verts=True)
    bm.to_mesh(o.data);bm.free();o.data.update()
def clamp(x):return min(1,max(0,x))
def smooth(x):
    x=clamp(x);return x*x*(3-2*x)
# Preserve the original pattern including all existing UVs. Give inked
# petals a fine embroidered return and tint the old bark fissures.
img=bpy.data.images['Jogo_Albedo']
px=np.empty(2048*2048*4,'f');img.pixels.foreach_get(px);px=px.reshape(2048,2048,4)
cloth=px[:1536,:1024,:3];flower=cloth[:,:,1]<.105
def inset(mask,k):
    return mask & np.roll(mask,k,0) & np.roll(mask,-k,0) & np.roll(mask,k,1) & np.roll(mask,-k,1)
cloth[flower & ~inset(flower,2)]=[.04,.035,.052]
cloth[inset(flower,3)&~inset(flower,5)]+=[.066,.058,.046]
cloth[~flower]*=[.968,1.055,1.025]
y,x=np.indices(flower.shape)
cloth[~flower]+=((.009*np.cos(.058*x+.01*y)+.005*np.sin((x-y)*1.1))[~flower])[:,None]
bark=px[1536:,:1024,:3];dark=bark[:,:,0]<.098
bark[dark]*=[.74,.6,.66]
bark[np.roll(dark,3,1)&~dark]+=[.116,.063,.033]
# Paint branching incisions in the existing cylindrical bark unwrap.
def line(points,color,scale=1):
    for (x,y,w),(a,b,d) in zip(points,points[1:]):
        r=slice(max(0,min(y,b)-9),max(y,b)+10);c=slice(max(0,min(x,a)-9),max(x,a)+10)
        v,u=np.mgrid[r,c];t=np.clip(((u-x)*(a-x)+(v-y)*(b-y))/((a-x)**2+(b-y)**2),0,1)
        alpha=np.clip(scale*(w+(d-w)*t)-np.hypot(u-x-t*(a-x),v-y-t*(b-y))+.45,0,1)
        bark[r,c]+=(np.array(color)-bark[r,c])*alpha[...,None]
for path in [[(491,451,3),(497,400,5),(486,356,2),(502,312,4),(496,277,2),(506,212,0)],
    [(502,312,3),(517,288,2),(518,261,0)],[(589,431,4),(581,390,2),(583,329,4),(568,272,3),(573,227,1),(561,180,0)],
    [(583,330,2),(593,318,1),(596,300,0)],[(402,404,0),(408,334,2),(401,308,4),(406,267,2),(392,229,3),(397,183,0)],
    [(653,362,1),(650,286,4),(642,260,2),(642,195,4),(635,171,0)]]:
    line([(x+4,y,w) for x,y,w in path],[.65,.415,.225],.72)
    line(path,[.064,.032,.042],1.22)
    line(path[1:4],[.42,.155,.058],.30)
# Palette patch at the top right reserves guard pixels for minification.
palette={}
for i,m in enumerate(sorted((m for m in bpy.data.materials if m.name.startswith('Tinte ')),key=lambda m:m.name)):
    palette[m.name]=(i%16*64+1056,i//16*64+544)
def bake_palette():
    for m in bpy.data.materials:
        if not m.name.startswith('Tinte '):continue
        i=len(palette)
        x,y=palette.setdefault(m.name,(i%16*64+1056,i//16*64+544))
        px[y-32:y+32,x-32:x+32,:3]=np.array(list(bytes.fromhex(m.name.split()[1])))/255
    img.pixels.foreach_set(px.clip(0,1).ravel());img.update()
    img.filepath_raw=str(out/'Jogo_Albedo.png');img.file_format='PNG';img.save()
    baked=bpy.data.images.load(str(out/'Jogo_Albedo.png'),check_existing=False)
    baked.pack()
    img.user_remap(baked)
    bpy.data.images.remove(img)
    baked.name='Jogo_Albedo'
# More pronounced rim chips, striated slopes and an inset lava throat.
def crater(i,x,y,z):
    row=i//40;j=abs(i%40-20)
    if row in (7,8,9):z-=([0,1,4.5,0,1,0,2,0,0,3,0,0,2,0,1,5,0,0,1,0,0][j] if z<449.9 else 0)
    if row>9:z-=(row-9)*3.5
    g=(1+(.026*cos(2.24*j)+.022*cos(3.14*j))*sin(pi*min(1,row/8)))
    if row in [1,2] and 4<=j<=9:z-=2.0+(j%3)*1.2
    return x*g,(y+5)*g-5,z
edit(O['Corteza y cráter'],crater)
bands(O['Corteza y cráter'],['6d3c29','44221d','351e1a'],lambda i: (0 if i%4 else 1) if i//40==9 else 2 if i//40==10 else None)
edit(O['Máscara de ceniza'],lambda i,x,y,z:(x*(1+.029*clamp((360-z)/15)),y,z-2*clamp((340-z)/14)))
# Each existing eye layer is sculpted in place.
for n in ['Iris','Pupila','Reflejo','Esclerótica','Órbita']:
    o=O[n];a={'Iris':1.21,'Pupila':.95,'Reflejo':1.31}.get(n,1.015)
    edit(o,lambda i,x,y,z:(x*a,y-.20*(i//(48 if a!=1.015 else 30)),374+(z-374)*a-.58))
bands(O['Iris'],['37201c','a85b2d','e19548'],lambda i:0 if i<48 else 1 if i%6 in (1,2) else 2)
O['Reflejo'].data.materials[0]=tint('fff8db')
edit(O['Párpado superior'],lambda i,x,y,z:(x,y-.65,z+.00165*x*x-.38))
edit(O['Línea de mirada'],lambda i,x,y,z:(x,y-.55,z+.00165*x*x-.40))
for name in ('Iris','Pupila','Reflejo'):
    ob=O[name]
    # Dissolve alternating meridians of concentric rings; preserve the iris rim.
    bm=bmesh.new();bm.from_mesh(ob.data)
    es=[e for e in bm.edges if e.verts[0].index%48==e.verts[1].index%48 and e.verts[0].index%48%2==1]
    bmesh.ops.dissolve_edges(bm,edges=es,use_verts=True);bm.to_mesh(ob.data);bm.free()
# Give the fleece a second value at the roots and break up its silhouette.
for o in bpy.data.collections['07 | Cuello'].objects:
    if not o.name.startswith('Mechón'):
        thin(o,12,set(range(1,32,2)));continue
    j=int(o.name.split('.')[-1])%44 if '.' in o.name else 0
    def fleece(i,x,y,z):
        s=1 if x>=0 else -1
        row=i//7
        scale=[1.11,1.24,1.18,1.09,1.02][row]
        xx,yy,zz=o.location*S
        a=clamp((abs(xx)+8)/45)
        return (xx+(x-xx)*scale+xx*.046*a,yy+(y-yy)*scale+(yy+3)*.063,
                zz+(z-zz)*scale+(3.8+1.5*cos(j*1.8))*a-(3.5 if row==0 else 0))
    edit(o,fleece)
    bands(o,['d3c2ae','f3e8d9'],lambda i:0 if i//7==3 else 1 if j%4==0 and i//7==1 and j>=11 else None)
    thin(o,7,{3})
# Reshape the cape, binding and shoulder fronts together.
def drape(i,x,y,z):
    u=abs(x)/188
    t=clamp((311-z)/237)
    return (x*(1+.024*t),y+t*(6*cos(5*pi*u)-3*cos(9*pi*u)+8)-3*t*u**3,z+t*(4*cos(5*pi*u)-4))
for name in ['Capa | espalda','Dobladillo']:edit(O[name],drape)
for o in list(bpy.data.collections['08 | Capa'].objects):
    if o.name.startswith(('Esclavina','Orla','Drapeado','Broche')):
        edit(o,lambda i,x,y,z:(x,y-3.1*sin(abs(x)*.063)*clamp((321-z)/40),z-3.6*clamp((320-z)/51)*sin(abs(x)*.036)))
    if o.name.startswith('Drapeado'):bpy.data.objects.remove(o,do_unlink=True)
for name in ('Esclavina.L','Esclavina.R'):thin(O[name],29,{5,7,9})
thin(O['Capa | espalda'],57,{5,7,9,11,13,15})
thin(O['Capucha'],33,{1,3,5,7})
# Accentuate the sewn edges and narrow the wrist/boot transitions.
for o in meshes():
    if o.name.startswith(('Orla','Dobladillo','Costura capucha')):
        bands(o,['887a42','4a4526'],lambda i:0 if i%6 in [1,2] else 1)
    if o.name=='Faja':
        edit(o,lambda i,x,y,z:(x*.94,y*.93,218) if z>198 else (x,y,z))
    if o.name.startswith('Bocamanga'):
        edit(o,lambda i,x,y,z:(x,y*.978,285+(z-285)*.978))
    if o.name.startswith('Manga'):
        o.modifiers[0].width=9.5/S
        edit(o,lambda i,x,y,z:(x,y*(.865 if abs(x)<110 else .995),285+(z-285)*(.865 if abs(x)<110 else .995)))
    if o.name.startswith('Pantalón'):
        edit(o,lambda i,x,y,z:(x,y*(1-.032*clamp((104-z)/20)),z))
    if o.name.startswith('Polaina'):
        edit(o,lambda i,x,y,z:(x,y, z+3 if z>80 else z))
for o in meshes(True):
    if o.name.startswith('Veta'):thin(o,5,{1,3})
bake_palette()
for isprop in (False,True):print('MESH',isprop,contact(isprop,True),flush=True)



# Move pivots inside the sleeves to avoid collapsing the arm into the ribcage.
active(rig);bpy.ops.object.mode_set(mode='EDIT')
for s,su in [(1,'.L'),(-1,'.R')]:
    rig.data.edit_bones['Brazo'+su].head=W((100*s,0,285))
    rig.data.edit_bones['Muslo'+su].head=W((45*s,0,172))
    rig.data.edit_bones['Muslo'+su].tail=W((45*s,0,81))
    rig.data.edit_bones['Pierna'+su].head=W((45*s,0,81))
    rig.data.edit_bones['Pierna'+su].tail=W((45*s,0,33))
    rig.data.edit_bones['Pie'+su].head=W((45*s,0,33))
    rig.data.edit_bones['Pie'+su].tail=W((45*s,-54,12))
bpy.ops.object.mode_set(mode='OBJECT')
for o in meshes():
    if not o.name.startswith(('Esclavina','Orla','Capa | espalda')):continue
    for su in ['.L','.R']:o.vertex_groups.new(name='Brazo'+su)
    for v in o.data.vertices:
        x,y,z=(v.co+o.location)*S
        w=.07*smooth((abs(x)-90)/65)*smooth((z-265)/55)
        if y<0:w+=.31*smooth((abs(x)-85)/55)*smooth(-y/50)
        v.co.z+=smooth((abs(x)-70)/75)*smooth((z-281)/45)*7/S
        if y<0:v.co.y-=smooth((abs(x)-78)/47)*smooth(-y/50)*7/S
        if w>1e-5:
            for entry in list(v.groups):
                o.vertex_groups[entry.group].add([v.index],entry.weight*(1-w),'REPLACE')
            o.vertex_groups['Brazo'+('.L' if x>0 else '.R')].add([v.index],w,'REPLACE')
for o in meshes():
    for v in o.data.vertices:
        assert len(v.groups)<=4 and abs(sum(g.weight for g in v.groups)-1)<.0001 and all(o.vertex_groups[g.group].name!='Root' for g in v.groups),o.name
def X(d):return Quaternion((1,0,0),rad(d))
def Y(d):return Quaternion((0,1,0),rad(d))
def Z(d):return Quaternion((0,0,1),rad(d))
def pose(b,r,loc=(0,0,0)):
    p=pb[b];rest=p.bone.matrix_local.to_quaternion()
    q=rest.inverted()@r@rest
    if p.rotation_quaternion.dot(q)<0:q.negate()
    p.rotation_quaternion=q;p.location=rest.inverted()@W(loc)
def track(t,ks):
    for (i,a),(j,b) in zip(ks,ks[1:]):
        if t<=j:return a+(b-a)*smooth((t-i)/(j-i))
    return ks[-1][1]
clips={'Idle':90,'Caminar':36,'Ataque':42,'Impacto':24}
def sample(name,f):
    ph=f*2*pi/clips[name];walk=name=='Caminar'
    bob=sin(ph);sway=sin(ph+.4)
    crouch=1.45+.85*(1-cos(ph));tilt=3+1.35*bob;twist=1.3*sin(ph)
    side=0;nod=-1+2*sin(ph-.6);roll=1.4*sin(ph);cape=2.7+1.5*sway
    prep=hit=hurt=0
    if walk:
        crouch=4.65+2.25*cos(ph*2);tilt=6+1.7*sin(ph*2);twist=-5*cos(ph)
        side=4*sin(ph);roll=-2*sin(ph);nod=-3+1.6*cos(ph*2)
        cape=7+3*sin(ph*2-.6)
    elif name=='Ataque':
        prep=track(f,[(0,0),(10,1),(14,.96),(18,0),(42,0)])
        hit=track(f,[(0,0),(12,0),(18,1),(21,.93),(32,.24),(42,0)])
        crouch+=9*prep+5*hit;tilt+=-10*prep+14*hit;twist+=-25*prep+29*hit
        nod+=6*prep-10*hit;roll+=4*prep-6*hit;cape+=4*prep+11*hit
    elif name=='Impacto':
        hurt=track(f,[(0,0),(3,1),(6,.92),(13,-.15),(19,.08),(24,0)])
        tilt-=19*hurt;twist-=12*hurt;nod-=13*hurt;roll+=8*hurt
        crouch+=track(f,[(0,0),(5,6),(10,14),(17,4),(24,0)])
        cape+=track(f,[(0,0),(5,13),(12,2),(20,4),(24,0)])
    pose('Root',X(0))
    pose('Pelvis',X(0),(side,0,-crouch))
    pose('Torso',Z(twist)@X(tilt)@Y(roll*.44))
    pose('Cabeza',Z(-twist*.66)@Y(roll)@X(nod))
    pose('Manto',X(0))
    pose('Capa',X(cape-tilt*.6)@Y(roll*.4))
    pose('Faldón',X(cape*.65+2*sin(ph-.65))@Y(-roll*.45))
    for s,su in ((1,'.L'),(-1,'.R')):
        down=78+1.7*bob;swing=-9-2*sway;elbow=-12-2*bob
        if walk:swing=-6+s*22*cos(ph);elbow=-9+4*s*sin(ph);down=78-1.3*sin(ph*2)
        if s<0:
            swing+=38*prep-63*hit+33*hurt
            elbow+=-27*prep-12*hit-9*hurt
            down-=23*prep+4*hit+26*hurt
        else:
            swing+=-28*prep+34*hit+42*hurt
            elbow+=-17*prep-9*hit-15*hurt
            down-=8*prep+10*hit+29*hurt
        pose('Brazo'+su,X(swing)@Y(s*down),(s*20,0,-1-8*hit-5*hurt))
        pose('Antebrazo'+su,Y(-s*down)@X(elbow)@Y(s*down))
        pose('Mano'+su,Y(-s*down)@X(-.12*elbow)@Y(s*down))
        # Two-link sagittal leg IK with flat planted soles and a lifted recovery.
        y=lift=0.
        if walk:
            r=(f/36+(.5 if s<0 else 0))%1
            y=-32+128*r if r<=.5 else 32-64*smooth((r-.5)*2)
            lift=16*max(0,-sin(2*pi*r))**2
        h=139-crouch-lift
        d=math.hypot(h,side);r=math.hypot(d,y)
        assert r<=139.0001
        knee=acos(max(-1,min(1,(r*r-91*91-48*48)/(2*91*48))))
        hip=atan2(y,d)-atan2(48*sin(knee),91+48*cos(knee))
        a=Y(math.degrees(atan2(side,h)))@X(math.degrees(hip))
        b=X(math.degrees(knee))
        pose('Muslo'+su,a);pose('Pierna'+su,b);pose('Pie'+su,(a@b).inverted())
def reset():
    if rig.animation_data:rig.animation_data.action=None
    for p in pb:p.matrix_basis=Matrix.Identity(4)
    sc.frame_set(1)
def assign(a):
    rig.animation_data.action=a
    rig.animation_data.action_slot=a.slots[0] if len(a.slots) else None
rig.animation_data_create()
for p in pb:p.rotation_mode='QUATERNION'
for name,length in clips.items():
    reset()
    a=bpy.data.actions.new(name);a.use_fake_user=True
    rig.animation_data.action=a
    for f in range(length+1):
        sample(name,f)
        for p in pb:
            p.keyframe_insert(data_path='rotation_quaternion',frame=f+1,group=p.name)
            p.keyframe_insert(data_path='location',frame=f+1,group=p.name)
    print('ACTION',name,tuple(a.frame_range),flush=True)
reset()
sc.frame_start=1;sc.frame_end=91
punch=O['Tres cuartos'].copy();punch.data=O['Tres cuartos'].data.copy()
bpy.data.collections['10 | Estudio'].objects.link(punch);punch.name='Golpe'
punch.location.x=-punch.location.x
punch.rotation_euler=(W((0,-15,219))-punch.location).to_track_quat('-Z','Y').to_euler()
def preview(camera,label,width):
    sc.camera=O[camera];sc.cycles.samples=3 if width<960 else 5
    sc.render.resolution_x=sc.render.resolution_y=width
    sc.render.filepath=str(out/(label+'.png'))
    bpy.data.collections['09 | Bastón'].hide_render=camera in ('Perfil','Rostro') or label in clips
    bpy.ops.render.render(write_still=True)
if 'test' in args:
    for n,f in [('Idle',16),('Caminar',8),('Ataque',19),('Impacto',4)]:
        assign(bpy.data.actions[n]);sc.frame_set(f);print(n,contact(),flush=True)
        if 'preview' in args:preview('Tres cuartos' if n!='Ataque' else 'Golpe',n,550)
    reset()
    if 'preview' in args:preview('Rostro','Rostro',540)
    sys.exit(0)



# Test all poses on the evaluated, separate parts before batching them.
report={'source_sha256':hashlib.sha256(original.read_bytes()).hexdigest(),'frames':{},'contacts':{},'bones':list(pb.keys())}
def limits(o):
    ev=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
    vs=[ev.matrix_world@v.co for v in ev.data.vertices]
    return [[min(a),max(a)] for a in zip(*vs)]
def rigtest():
    reset()
    assert len(pb)==19
    assert max(abs(c) for c in pb['Root'].head)<1e-6
    assert abs(limits(O['Corteza y cráter'])[2][1]-10)<1e-4
    for side,sign in (('.L',1),('.R',-1)):
        for bone in ('Brazo','Antebrazo','Mano'):
            b=pb[bone+side]
            assert abs(b.head.z-b.tail.z)<1e-6 and sign*(b.tail.x-b.head.x)>0
    for name,frames in clips.items():
        assign(bpy.data.actions[name]);bad=[];foot=0.;cycles=[]
        for i in range(frames+1):
            sc.frame_set(i+1)
            if i==0 or i==frames:cycles.append([p.matrix.copy() for p in pb])
            floor=min(limits(O['Suela'+s])[2][0] for s in ('.L','.R'))
            foot=max(abs(floor),foot)
            missing=contact()[1]
            if missing:bad.append((i+1,missing))
        loop=max(abs(x-y) for a,b in zip(*cycles) for r,s in zip(a,b) for x,y in zip(r,s))
        report['frames'][name]=dict(count=frames+1,sole_error=foot,end_error=loop)
        report['contacts'][name]=bad
        print('MOTION',name,foot,loop,bad[:3],flush=True)
    reset()
    report['joints']={}
    for bone in pb:
        p=bone.tail.copy()
        pose(bone.name,X(12)@Z(8))
        bpy.context.view_layer.update()
        move=(p-bone.tail).length
        assert move>.0001,bone.name
        report['joints'][bone.name]=round(move,5)
        bone.matrix_basis=Matrix.Identity(4);bpy.context.view_layer.update()
    reset()
    (out/'Controles.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf8')
    assert not any(report['contacts'].values())
    assert max(v['sole_error'] for v in report['frames'].values())<.001
if 'check' in args:rigtest()



if 'save' in args:
    active(rig);reset()
    bpy.context.preferences.filepaths.save_version=0
    sc['Versión']='Jogo V2 • Copia de Jogo.blend • 30 fps'
    sc['Animaciones']='En Editor de acciones, selecciona Idle, Caminar, Ataque o Impacto. Sin acción se conserva la T.'
    sc['Escala']='10 unidades. FBX Unit Scale, Z Forward, Y Up.'
    sc.render.filepath='//Vista_'
    bpy.ops.wm.save_as_mainfile(filepath=str(out/'Jogo_V2.blend'),compress=True)
def fbx(path,selection,animation=False):
    active(selection[0])
    for o in selection:o.select_set(True)
    ret=bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,object_types={'MESH','ARMATURE'},
        axis_forward='Z',axis_up='Y',global_scale=1,apply_unit_scale=True,apply_scale_options='FBX_SCALE_UNITS',
        add_leaf_bones=False,use_custom_props=False,use_mesh_modifiers=False,
        use_triangles=True,mesh_smooth_type='OFF',path_mode='COPY' if not animation else 'RELATIVE',
        embed_textures=not animation,bake_anim=animation,bake_anim_use_all_actions=False,
        bake_anim_use_nla_strips=False,bake_anim_use_all_bones=True,bake_anim_step=1,bake_anim_simplify_factor=0)
    assert 'FINISHED' in ret
def export():
    reset();graph=bpy.context.evaluated_depsgraph_get()
    material=bpy.data.materials['Jogo']
    image=next(n.image for n in material.node_tree.nodes if n.type=='TEX_IMAGE')
    image.filepath=str(out/'Jogo_Albedo.png')
    data=[];groups={}
    for prop in (False,True):
        for o in meshes(prop):
            label=o.users_collection[0].name.split('|')[-1].strip()
            if label in ['Rostro','Volcán','Cilindros']:label='Cabeza'
            if label=='Túnica':label='Torso'
            if label=='Bastón':label='Baston'
            if label in ['Piernas','Brazos']:label+=o.vertex_groups[0].name[-2:]
            groups.setdefault(label,[]).append(o)
            me=bpy.data.meshes.new_from_object(o.evaluated_get(graph),preserve_all_data_layers=True,depsgraph=graph)
            data.append((o,me))
    for o,me in data:
        o.modifiers.clear();o.data=me
        layer=me.uv_layers.active or me.uv_layers.new(name='UVMap')
        for p in me.polygons:
            m=me.materials[p.material_index]
            if m!=material:
                x,y=palette[m.name]
                for j,l in enumerate(p.loop_indices):
                    t=2*pi*j/len(p.loop_indices)
                    layer.data[l].uv=((x+10*cos(t))/2048,(y+10*sin(t))/2048)
            p.material_index=0
        me.materials.clear();me.materials.append(material)
        if o.parent==rig:
            me.transform(o.matrix_world);o.matrix_basis=Matrix.Identity(4)
    main=[rig];summary={}
    for name,objects in groups.items():
        o=objects[0];active(o)
        for ob in objects:ob.select_set(True)
        if len(objects)>1:bpy.ops.object.join()
        o.name='Jogo_'+name;o.data.name=o.name
        if name=='Baston':
            prop=o;prop.parent=None;prop.location=Vector()
        else:
            main.append(o);o.modifiers.new('Pose','ARMATURE').object=rig
            assert all(abs(sum(g.weight for g in v.groups)-1)<.0001 for v in o.data.vertices)
        summary[o.name]=sum(len(p.vertices)-2 for p in o.data.polygons)
    print('FBX COUNTS',summary,flush=True)
    fbx(out/'Jogo_V2.fbx',main)
    (out/'Animaciones').mkdir(exist_ok=True)
    for name,duration in clips.items():
        assign(bpy.data.actions[name]);sc.frame_start=1;sc.frame_end=duration+1;sc.frame_set(1)
        fbx(out/'Animaciones'/(name+'.fbx'),main,True)
    reset()
    # The accessory only needs the swatch quadrant of the existing texture.
    small=bpy.data.images.new('Baston_Albedo',128,128,alpha=False)
    small.pixels.foreach_set(px[516:1536:8,1028:2048:8].copy().ravel())
    small.update();small.filepath_raw=str(out/'Baston_Albedo.png');small.file_format='PNG';small.save()
    m=material.copy();m.name='Baston';prop.data.materials[0]=m
    next(n for n in m.node_tree.nodes if n.type=='TEX_IMAGE').image=small
    for v in prop.data.uv_layers.active.data:
        u,w=v.uv;v.uv=(u*2-1,w*2-.5)
    fbx(out/'Baston.fbx',[prop])
if 'export' in args:export()

