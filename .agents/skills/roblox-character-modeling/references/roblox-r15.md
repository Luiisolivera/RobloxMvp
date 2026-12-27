# Conversión y pruebas R15

## Geometría y pivotes

Leer tools/build_kabuto_r15.py como referencia para la jerarquía, cortes y adaptación de poses. Revisar sus rutas y operaciones antes de reutilizar código. Trabajar en una copia independiente y calcular los pivotes sobre el personaje actual. Las medidas y la limpieza de escena de Kabuto son específicas de su archivo.

Usar la geometría visible del personaje para las 15 piezas. La raíz invisible HumanoidRootPart queda fuera del conteo. Cada fila sigue el orden padre → hijo, con los motores en el mismo orden.

| Cadena | Motores |
|---|---|
| HumanoidRootPart → LowerTorso → UpperTorso → Head | Root, Waist, Neck |
| UpperTorso → LeftUpperArm → LeftLowerArm → LeftHand | LeftShoulder, LeftElbow, LeftWrist |
| UpperTorso → RightUpperArm → RightLowerArm → RightHand | RightShoulder, RightElbow, RightWrist |
| LowerTorso → LeftUpperLeg → LeftLowerLeg → LeftFoot | LeftHip, LeftKnee, LeftAnkle |
| LowerTorso → RightUpperLeg → RightLowerLeg → RightFoot | RightHip, RightKnee, RightAnkle |

- Marcar izquierda y derecha anatómicas. Ubicar centros de giro en pelvis, cintura, cuello, hombros, codos, muñecas, caderas, rodillas y tobillos. Documentar transformación de ejes de Blender a Roblox y escala en studs. Verificar frente, suelo y altura tras convertir.
- Cortar en espacio común preservando UV por esquina y materiales. Cerrar los cortes, dar UV a las tapas y corregir normales, duplicados y caras degeneradas. Redondear o solapar discretamente los extremos internos. Comparar reposo y flexión para evitar huecos y parpadeos.
- Vincular rígidamente cada pieza a su hueso correspondiente. Separar prendas que crucen articulaciones según su movimiento. Asociar cabello a Head y accesorios a la parte que realmente los sostiene. Incorporar detalles al lote rígido correspondiente o usar WeldConstraint para piezas independientes en Roblox. Evitar doble transformación.

## Movimiento y exportación

1. Consultar docs/Biblioteca_Movimientos_Base.md, tools/motion_library_catalog.json y tools/apply_motion_to_character.py. Seleccionar según locomoción. Para agilidad usar `--preset agile_male` o `ninja` y probar Walk_Agile y Run_Ninja. Para pesados usar `--preset heavy_13`. Para locomoción femenina usar `--preset female` y probar Walk_Female y Run_Female.
2. Usar el aplicador con --blend y --out-dir separados del original. Comprobar nombres, ejes locales, pies y compatibilidad de map_pose_to_rig. Adaptar el retarget R15 de Kabuto cuando el mapeo genérico no encaje. Ajustar desplazamiento, zancada e inclinación a las proporciones. Conservar el rig en reposo y las acciones en una copia de movimiento.
3. Revisar ciclos completos y capturar contactos, paso cruzado, máxima flexión y transición final-inicio. Inspeccionar pies deslizantes, huecos, penetraciones, ropa y accesorios sueltos desde frente, perfil e isométrica. Corregir y volver a probar. Entregar poses y una secuencia reproducible o vídeo por movimiento probado.
4. Exportar FBX y GLB desde la copia R15 con el rig y las piezas previstas, sin cámaras, luces ni referencias. Documentar dónde se guardan los clips. Reimportar ambos por separado en escenas desechables y comprobar dimensiones, orientación, nombres, jerarquía, pivotes, UV, mapas, colores y acciones incluidas.

## Galería y Studio

- Leer src/shared/Configs/GalleryConfig.luau y los módulos Gallery, GalleryMeshes y R15Builder de src/server/Maps/Gallery/. Seguir el formato de un recurso comparable. Para héroes con atlas consultar tools/package_vessel.py y tools/check_vessel.py. Para el flujo de Kabuto consultar tools/pack_kabuto_r15.py. Adaptar las rutas al AssetId y comprobar que el .rbxmx se monta una sola vez en Rojo y en el build.
- En la ruta de GalleryMeshes con Rig, empaquetar exactamente 15 lotes y el StringValue Rig con 15 registros JSON en idéntico orden. Cada registro contiene name, parent, motor y pivot en studs desde el suelo del pedestal. Validar índices, UV, textura, nombres únicos, padres y ausencia de ciclos. Si se incluyen GalleryClips comprobar que el reproductor reconoce sus nombres y datos. No añadir accesorios como lotes corporales extra.
- Registrar el ID una sola vez en GalleryConfig y comprobar R15Builder.Supports y la ruta Attach o Create aplicable. Reutilizar el constructor para crear HumanoidRootPart y los 15 Motor6D. Comprobar Part0, Part1 y coincidencia de Part0.CFrame * C0 con Part1.CFrame * C1 en reposo. Verificar que solo la raíz queda anclada en exhibición y que los detalles rígidos siguen a su padre.
- Comprobar Config.Gallery.Enabled sin cambiar la configuración compartida para una prueba. Verificar la conexión de Studio con una consulta de lectura. Probar en una copia local aislada, entrar al juego, observar el pedestal, la inspección, la cámara real y los ciclos. Revisar errores de carga y permisos de mallas e imágenes. Si falta Studio o acceso, completar las comprobaciones locales y detallar lo pendiente. El build por sí solo no verifica la apariencia ni la articulación en Studio.
