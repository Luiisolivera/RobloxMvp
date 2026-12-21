# Madara Uchiha | Jefe final

[Blender](Madara.blend) · [GLB](Madara.glb) · [FBX](Madara.fbx) · [Paleta](Madara_Albedo.png)

[Frente](Front.png) · [Espalda](Back.png) · [Perfil izquierdo](Side_L.png) · [Perfil derecho](Side_R.png) · [Tres cuartos](ThreeQuarter.png) · [Rostro](Portrait.png)

## Edición

El original de Blender 5.3 contiene 52 mallas en seis colecciones. El personaje mira hacia −Y, con las plantas de los pies en Z = 0. Mide 10 unidades hasta la punta del pelo y 7,72 de mano a mano. La escala de diseño es de un stud por unidad.

El esqueleto personalizado de 17 huesos descansa en T. Para verlo, activa las superposiciones con **Mayús + Alt + Z**. Selecciona **Madara** en el esquema de la escena y pulsa **Ctrl + Tab** para entrar en modo Pose. **Root** desplaza el conjunto. **Spine** y **Head** controlan el torso y la cabeza. Usa **Mane** y **Mantle** para apartar el pelo y los faldones al animar. Los sufijos **.L** y **.R** corresponden a los lados del personaje.

La armadura sigue cada segmento de forma rígida. Las mangas y las perneras tienen transiciones de pesos. Revisa posibles cruces de la melena, las mangas y la ropa en poses extremas.

## Importación

Elige un solo archivo de intercambio. Tanto el GLB como el FBX contienen el esqueleto, 19 610 triángulos y seis mallas agrupadas por función. Comparten una textura de color integrada de 512 × 512. Si el importador omite la textura, aplica **Madara_Albedo.png** como mapa de color en las seis mallas. Las UV reutilizan muestras de la paleta. Para pintar detalles únicos se necesita un nuevo despliegue UV.

En Roblox Studio comprueba que la altura total sea de 10 studs y ajusta la escala uniformemente si el importador convierte las unidades. El rig es personalizado y se entrega en reposo, sin clips, armas ni lógica de combate.

Los dos formatos se reimportaron en Blender para verificar dimensiones, textura, pesos y flexión del antebrazo. La prueba en Studio queda pendiente. [Vista renderizada desde el GLB](GLB.png).
