"""Comprueba los archivos de Sukuna y monta las seis vistas con cámara ortográfica."""
from pathlib import Path
import bpy, sys, math, struct, json
out=Path(__file__).resolve().parents[1]/'art'/'Sukuna'
if not bpy.app.background: raise RuntimeError('Ejecutar en segundo plano')
bpy.ops.wm.open_mainfile(filepath=str(out/'Sukuna.blend'))
scene=bpy.context.scene
imgs=[i for i in bpy.data.images if i.packed_file]
print('Texturas empacadas:', [(i.name,tuple(i.size)) for i in imgs])
assert len(imgs)>=5
assert len([o for o in scene.objects if o.type=='CAMERA'])==8
assert all(i.size[0]>0 for i in imgs)
obj=next(o for o in scene.objects if o.name.startswith('Obsidiana'))
pos=obj.location.copy()
scene.frame_set(40)
assert (pos-obj.location).length>.0001
scene.frame_set(121)
assert (pos-obj.location).length<.0001
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(out/'Sukuna.glb'))
meshes=[o for o in bpy.context.scene.objects if o.type=='MESH']
print('Mallas GLB:',[(o.name,len(o.data.polygons)) for o in meshes])
assert len(meshes)==7 and any(i.size[0]==1254 for i in bpy.data.images)
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
sc.render.engine='CYCLES'
sc.cycles.samples=4
sc.cycles.use_denoising=False
sc.view_settings.view_transform='Standard'
sc.render.resolution_percentage=100
sc.render.resolution_x=2000
sc.render.resolution_y=1840
sc.world=bpy.data.worlds.new('Fondo')
sc.world.use_nodes=True
next(n for n in sc.world.node_tree.nodes if n.type=='BACKGROUND').inputs[0].default_value=(.0012,.00045,.0022,1)
def link(data,x,y,z=0):
    ob=bpy.data.objects.new(data.name,data)
    sc.collection.objects.link(ob)
    ob.location=(x,y,z)
    return ob
cam=bpy.data.cameras.new('Lámina')
cam.type='ORTHO'
cam.ortho_scale=20
sc.camera=link(cam,0,0,25)
def material(name,col):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    nt=m.node_tree
    nt.nodes.clear()
    em=nt.nodes.new('ShaderNodeEmission')
    nt.links.new(em.outputs[0],nt.nodes.new('ShaderNodeOutputMaterial').inputs[0])
    if isinstance(col,str):
        tex=nt.nodes.new('ShaderNodeTexImage')
        tex.image=bpy.data.images.load(str(out/(col+'.png')))
        nt.links.new(tex.outputs[0],em.inputs[0])
    else:em.inputs[0].default_value=col
    return m
purple=material('Violeta',(.49,.019,.93,1))
white=material('Blanco',(.96,.87,1,1))
black=material('Tinta',(.01,.001,.025,1))
font=bpy.data.fonts.load('C:/Windows/Fonts/ARIALN.TTF')
def plane(x,y,w,h,z,m,uv=1,bevel=0):
    me=bpy.data.meshes.new(m.name)
    a,b=w/2,h/2
    d=bevel
    v=[(-a,-b,0),(a,-b,0),(a,b,0),(-a,b,0)] if not d else [(-a+d,-b,0),(a-d,-b,0),(a,-b+d,0),(a,b-d,0),(a-d,b,0),(-a+d,b,0),(-a,b-d,0),(-a,-b+d,0)]
    me.from_pydata(v,[],[list(range(len(v)))])
    layer=me.uv_layers.new()
    for i,(u,t,_) in enumerate(v):layer.data[i].uv=(.5+uv*u/w,.5+t/h)
    me.materials.append(m)
    link(me,x,y,z)
def panel(name,label,x,y,side,width,bottom,large=False):
    plane(x,y,width,side,0,material(name,name),width/side)
    size=.36 if large else .29
    t=bpy.data.curves.new(label,'FONT')
    t.font=font
    t.body='VISTA '+label
    t.align_x='CENTER'
    t.align_y='CENTER'
    t.size=size
    t.space_character=1.13
    t.materials.append(white)
    ob=link(t,x,bottom,.12)
    bpy.context.view_layer.update()
    for z,mat,border in [(.05,purple,.032),(.07,black,0)]:
        plane(x,bottom,ob.dimensions.x+.86+border,size*1.48+border,z,mat,bevel=.13)
panel('Frente','FRONTAL',-5,4.20,10,10,-.8,True)
panel('Espalda','TRASERA',5,4.20,10,10,-.8,True)
for i,n in enumerate(['Izquierda','Derecha','Superior','Inferior']):
    panel(n,n.upper(),-7.5+i*5,-4.95,7.46 if i<2 else 5,4.99,-8.72)
sc.render.filepath=str(out/'Vistas.png')
bpy.ops.render.render(write_still=True)
