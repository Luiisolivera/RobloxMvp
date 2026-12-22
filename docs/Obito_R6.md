# Obito Uchiha en Blender y la galería

La carpeta [art/Bosses/Obito](../art/Bosses/Obito) conserva localmente el GLB de Tripo HD 2.5 y su copia descomprimida. La versión editable es `Obito_R6.blend`. Los archivos `Obito_R6.fbx` y `Obito_R6.glb` contienen el rig en reposo. Estos binarios se excluyen de Git.

## Modelo

Se redujo la geometría de 121.202 a 11.970 triángulos. La máscara es una pieza independiente con surco y abertura. Mantiene la textura de Tripo de 2048 × 2048 con UV reasignadas en las zonas reconstruidas. Las sandalias y vendas proceden de Madara y usan su paleta de 512 × 512.

El rig de Blender usa seis controles corporales y una raíz. Cada pierna gira rígidamente desde la cadera. La capa distribuye sus pesos entre torso y piernas. Para revisar las piernas en el editable, oculta las colecciones 01 y 02. La [prueba de zancada](../art/Bosses/Obito/RigTest.png) es una pose de control. El rig no incluye clips ni las articulaciones Motor6D de Roblox.

## Comprobaciones

Se reabrieron el editable, el GLB y el FBX en Blender. Se verificaron los 11 objetos de malla, los siete huesos, las UV, las dos texturas integradas y los pesos normalizados.

La galería reconstruye una copia estática de nueve studs con tres bloques de malla y un atlas de 1024 × 1024. Se validaron los datos de Obito en los builds de Python y Rojo. La [vista de inspección simulada](../art/Bosses/Obito/GalleryPreview.png) usa los datos recuperados del build y el encuadre de la cámara de inspección.

En Studio queda probar la entrada al lobby, seleccionar Obito Uchiha, abrir Inspeccionar y comprobar giro y zoom. La reconstrucción requiere acceso a Mesh / Image APIs. No se sincronizó ni publicó el lugar compartido.
