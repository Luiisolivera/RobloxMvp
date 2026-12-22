"""Láminas de revisión con las cámaras ortográficas de Blender."""
from PIL import Image,ImageDraw,ImageFont
from pathlib import Path
from zipfile import ZipFile,ZIP_DEFLATED
base=Path(__file__).resolve().parents[1]
D=base/'art/Bosses/Zenon'
def font(file,n):return ImageFont.truetype('C:/Windows/Fonts/'+file+'.ttf',n)
def sheet(width,height,title,sub):
    global page,draw
    page=Image.new('RGB',(width,height),'#d9d6df')
    draw=ImageDraw.Draw(page)
    draw.rectangle((0,0,width,135),fill='#191827')
    draw.text((46,34),title,font=font('georgia',58),fill='#f5f2ea')
    draw.text((width-44,71),sub,font=font('consolab',25),fill='#c8b4e7',anchor='rm')
def block(name,x,y,w,h,label):
    frame=Image.open(D/(name+'.png')).convert('RGBA')
    frame.thumbnail((w,h),Image.Resampling.LANCZOS)
    page.paste(frame,(x+(w-frame.width)//2,y+h-frame.height),frame)
    draw.text((x+w//2,y+h+19),label,anchor='mt',font=font('bahnschrift',24),fill='#282036')
sheet(2048,1030,'Zenon Zogratis','BLACK CLOVER    /    MINIJEFE R6')
for i,(name,title) in enumerate([('Front','Frente'),('Angle','Tres cuartos'),('Profile','Perfil'),('Back','Espalda')]):
    block(name,16+504*i,157,504,785,title)
page.save(D/'Turnaround.jpg',quality=95,subsampling=0)
sheet(1576,1192,'Zenon Zogratis','R6    /    PRUEBAS DE MOVIMIENTO')
for i,(frame,name) in enumerate(zip([17,33,56,85,109,133,157,181],['Cabeza','Brazos','Piernas','Caminata','Carrera','Salto','Combate','Ataque'])):
    block('Pose'+str(frame),20+384*(i%4),142+510*(i//4),384,440,name)
page.save(D/'RigTests.jpg',quality=95,subsampling=0)
if (D/'README.md').exists():
    with ZipFile(D/'Zenon_R6.zip','w',ZIP_DEFLATED) as z:
        for file in ['Zenon_R6.blend','Zenon_R6.fbx','Zenon_Color.png','ZenonMeshData.rbxmx','Turnaround.jpg','Face.png','RigTests.jpg','README.md','Validation.json']:
            z.write(D/file,file)
        z.write(base/'tools/BuildZenonR6.luau','BuildZenonR6.luau')
    with ZipFile(D/'Zenon_R6.zip') as z:assert not z.testzip()
