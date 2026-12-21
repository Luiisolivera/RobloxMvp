# Demonio blanco

[Modelo editable](DemonioBlanco.blend) · [Copia para importar](DemonioBlanco.glb) · [Referencia original](Referencia.png)

![Vista frontal del modelo](Frente.png)

[Tres cuartos](Tres%20cuartos.png) · [Espalda](Espalda.png) · [Perfil](Perfil.png) · [Rostro](Rostro.png) · [Isométrica](Isom%C3%A9trica.png)

## Modelado

La pose de reposo es una T. Los pies están en Z = 0 y el personaje mira hacia −Y. La altura hasta los cuernos es de 10 unidades y la envergadura de 13,82. Se tomó 1 unidad de Blender por stud como escala de diseño. Comprueba la escala al importar.

| Archivo | Mallas | Triángulos | Uso |
| --- | ---: | ---: | --- |
| Blender 5.3 | 408 | 68 028 | Edición por pieza, modificadores, cámaras y luces |
| GLB | 11 | 36 380 | Geometría agrupada con menos segmentos en las plumas, el pelo y la ropa |

Ambos archivos contienen los 25 huesos y cinco mapas de color integrados. Los materiales PBR usan valores independientes de rugosidad y metalicidad. Las UV reutilizan zonas de textura. Para hornear un atlas único se necesita otro despliegue UV.

## Animación

1. Activa las superposiciones con **Mayús + Alt + Z**. En la colección **00 | Esqueleto y anclajes**, selecciona **DemonioBlanco** y entra en **Modo Pose** con **Ctrl + Tab**.
2. Mueve **Root** para desplazar todo el personaje. Gira **Pelvis**, **Torso**, **Cuello** y **Cabeza** para cambiar la postura. Los lados se nombran desde la perspectiva del personaje.
3. Gira **Ala.L/R** y **Vuelo.L/R** para abrir y plegar las alas. Ajusta **Melena.L/R** y **Faldón.L/R** al inclinar el torso o levantar las piernas. La deformación es rígida por pieza. En poses extremas puede hacer falta corregir cruces entre la ropa, el pelo y las alas.
4. Con los huesos seleccionados, **Alt + R**, **Alt + G** y **Alt + S** restauran rotación, posición y escala. Para ver la cámara frontal pulsa **0** en el teclado numérico y **F12** para renderizar.

El archivo Blender incluye tres anclajes para futuros efectos, llamados `FX.Abismo`, `FX.Palma.L` y `FX.Palma.R`. El GLB contiene únicamente el modelo con su esqueleto personalizado. No incluye clips, controlador de combate ni lógica de Roblox.

## Reconstrucción opcional

El [generador de Blender](../../../tools/build_demonio_blanco.py) recrea el diseño base. Guarda una copia de cualquier edición manual antes de ejecutarlo porque sobrescribe las salidas del mismo nombre.

Desde la raíz del proyecto, con Blender en el PATH, ejecuta por separado los dos comandos.

```powershell
blender -b --factory-startup -P tools/build_demonio_blanco.py -- check final 0 1 2 3 4 5
blender -b --factory-startup -P tools/build_demonio_blanco.py -- check game
```
