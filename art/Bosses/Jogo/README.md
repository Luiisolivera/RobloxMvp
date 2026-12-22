# Jogo · Jefe volcánico

[Abrir en Blender](Jogo.blend) · [Personaje GLB](Jogo.glb) · [Bastón GLB](Baston.glb)

![Jogo en pose T y bastón independiente](Tres%20cuartos.png)

[Frente](Frente.png) · [Espalda](Espalda.png) · [Perfil](Perfil.png) · [Rostro](Rostro.png) · [Picado](Picado.png)

## Modelo

La coronilla alcanza Z = 10, las suelas descansan en Z = 0 y el frente apunta hacia −Y. La escala de diseño es de una unidad por stud. La envergadura mide 9,62 unidades. Al importar en Studio, comprueba que el personaje mida 10 studs de alto.

| Archivo | Mallas | Triángulos | Contenido |
| --- | ---: | ---: | --- |
| Jogo.blend | 167 | 25 688 | Piezas editables, esqueleto, bastón, luces y cámaras |
| Jogo.glb | 18 | 24 042 | Personaje con esqueleto y mapa de color de 2048 × 2048 |
| Baston.glb | 1 | 1 646 | Bastón con pivote en la empuñadura y paleta de 128 × 128 |

Los archivos incorporan los materiales y texturas. Las UV de los colores lisos del GLB reutilizan muestras de la paleta. Para pintar detalles distintos en esas caras, primero sepáralas en el mapa UV.

## Edición en Blender 5.3

Pulsa **0 del teclado numérico** para salir de la cámara y **Mayús + Alt + Z** para mostrar las superposiciones. Selecciona **Jogo** en la colección **00 | Esqueleto** y usa **Ctrl + Tab** para entrar en modo Pose.

- Los 19 huesos forman un esqueleto personalizado. Las extremidades giran por segmentos rígidos. Los sufijos L y R corresponden a los lados del personaje.
- **Manto** mueve el cuello de lana y la capa. **Capa** y **Faldón** deforman el paño trasero. En poses amplias conviene revisar el contacto con los brazos y las piernas.
- **Agarre** controla el bastón completo. En el GLB independiente el origen coincide con ese punto. El accesorio mide 4,66 unidades.
- Para recuperar la T, selecciona todos los huesos en modo Pose y usa **Alt + R**, **Alt + G** y **Alt + S**.

La entrega cubre el modelo y el esqueleto en reposo. La integración en Studio, las animaciones y el combate quedan para la fase de juego.

## Reconstrucción

El [generador](../../../tools/build_jogo.py) recrea los archivos y las vistas. Guarda las ediciones manuales en otra copia antes de ejecutarlo. Desde la raíz del proyecto, con Blender disponible en el PATH, ejecuta

```powershell
blender -b --factory-startup -P tools/build_jogo.py -- final
```
