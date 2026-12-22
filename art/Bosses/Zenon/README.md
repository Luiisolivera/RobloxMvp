# Zenon Zogratis · R6

## Modelo y pruebas

Abre **Zenon_R6.blend** en Blender 5.3. La pose neutra está en el fotograma 1. Reproduce la acción **QA • R6** a 24 fps para revisar las ocho pruebas. Para editar el esqueleto, activa las superposiciones en el visor, selecciona Zenon_R6 en la colección 03 Skeleton y entra en modo Pose. Para empezar una animación nueva, conserva la acción de pruebas con un usuario ficticio y desvincúlala en la pose neutra.

| Prueba | Fotogramas |
| --- | --- |
| Cabeza | 1–24 |
| Ambos brazos | 25–48 |
| Piernas alternadas | 49–72 |
| Caminata | 73–96 |
| Carrera | 97–120 |
| Salto | 121–144 |
| Combate | 145–168 |
| Ataque | 169–193 |

El personaje mide 5,73 unidades de la suela al cabello. En Blender mira hacia −Y con Z vertical. Se conserva una unidad por stud en los datos de galería antes de ampliar la estatua. El FBX se exportó con Y arriba y −Z como eje frontal de exportación. La altura de referencia para ajustar la importación es 5,73 studs. El archivo **Zenon_R6.fbx** lleva la textura incrustada y el armature en reposo. El PNG adjunto sirve para editar o volver a asignar el color base.

Cada vértice tiene un único peso de 1. El esqueleto contiene HumanoidRootPart, Torso, Head, Left Arm, Right Arm, Left Leg y Right Leg. La capa y ambos faldones siguen al torso de forma rígida. El cabello sigue a la cabeza. Cada bota sigue a su pierna. La tira lateral acompaña al muslo derecho. La textura comparte zonas de color plano entre caras.

Las pruebas de Blender compararon las posiciones evaluadas de todos los vértices con la transformación rígida de su hueso en los 193 fotogramas. Se comprobaron intersecciones de piernas y botas contra la capa y los dos faldones. Los ángulos más extremos de animaciones futuras requieren otra comprobación. Ver Validation.json, RigTests.jpg y Turnaround.jpg.

## Galería y conversión en Studio

El proyecto local SalvandoDimensiones incluye **ZenonMeshData.rbxmx** en ReplicatedStorage.GalleryModels.Zenon. La estatua de 9 studs usa el sistema de galería existente. Requiere las API de mallas e imágenes habilitadas en la experiencia. Para inspeccionarla en el lobby, abre la galería con Config.Gallery.Enabled activo. Desde Jogo pulsa Anterior para llegar a Zenon y abre la inspección del pedestal.

Para crear una copia nativa de animación en el proyecto local, ejecuta **tools/BuildZenonR6.luau** en la barra de comandos de Studio en modo edición. En el ZIP se incluye con el nombre BuildZenonR6.luau. La utilidad lee las mismas mallas y pivotes desde la galería del proyecto y crea un modelo nuevo delante de la cámara. No necesita importar el FBX. El FBX por sí solo conserva el esqueleto de Blender.

La utilidad crea Humanoid R6, Animator, HumanoidRootPart, RootJoint, Neck, los dos Shoulder y los dos Hip. Los accesorios usan 14 WeldConstraint. La raíz queda anclada para el editor de animaciones. Antes de usarlo como enemigo móvil, hay que configurar la colisión y soltar la raíz según el controlador de juego.

La conversión y la vista en Studio quedan pendientes de comprobación. No se publicaron recursos, animaciones ni cambios del lugar.
