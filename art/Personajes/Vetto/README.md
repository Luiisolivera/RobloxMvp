# Vetto

[Blender editable](Vetto.blend) · [GLB con esqueleto](Vetto.glb) · [Generador de Blender](../../../tools/build_vetto.py)

![Frente](Frente.png)

[Rostro](Rostro.png) · [Tres cuartos](TresCuartos.png) · [Perfil](Perfil.png) · [Espalda](Espalda.png) · [Vista isométrica](Isometrica.png)

## Modelo

La pose de reposo es una T simétrica. Las plantas de los pies están en Z = 0 y el personaje mira hacia −Y en Blender. La altura de diseño es de 10 unidades, con una unidad por stud. Comprueba que la altura total sea de 10 studs si el importador aplica una conversión automática.

| Archivo | Mallas | Uso |
| --- | ---: | --- |
| Vetto.blend | 268 | Edición individual de los mechones, los dientes, las prendas y los accesorios en Blender 5.3 |
| Vetto.glb | 12 | Intercambio con 15 750 triángulos, un material y una paleta de color de 256 × 256 integrada |

El GLB agrupa las piezas por zonas. Las UV comparten las muestras de la paleta. Para pintar detalles exclusivos sobre cada cara hay que desplegar otras UV. El acabado metálico de los adornos se conserva en el archivo editable.

## Posado

1. Activa las superposiciones con **Mayús + Alt + Z**. Selecciona **Vetto** en la colección **00 | Esqueleto** y pulsa **Ctrl + Tab** para entrar en modo Pose.
2. Usa **Root** para mover el conjunto. Los 22 huesos incluyen controles para la cabeza, el torso, las extremidades, el cabello, los faldones y el tabardo. Los sufijos L y R corresponden al lado del personaje.
3. Ajusta **Mane**, **Mane.L/R**, **Drape.L/R** y **Tabard** si se cruzan el cabello o la ropa al mover el cuerpo. Cada pieza tiene asignación rígida a un hueso.
4. Para volver a la pose de reposo, selecciona los huesos y pulsa **Alt + R**, **Alt + G** y **Alt + S**.

Es un esqueleto personalizado sin clips ni lógica de juego. El GLB se reimportó en Blender para verificar la escala, las mallas y los pesos. No se probó en Roblox Studio.

El generador se ejecuta en segundo plano desde la raíz del proyecto con `blender -b --factory-startup -P tools/build_vetto.py -- save`. Sobrescribe los dos modelos, así que conserva una copia de tus ediciones manuales antes de regenerarlos.
