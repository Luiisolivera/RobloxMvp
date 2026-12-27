---
name: roblox-character-modeling
description: Crear y adaptar personajes 3D anime para SalvandoDimensiones desde referencias en Blender con bpy, sin Tripo. Incluye accesorios, UV, texturas, rig rígido Roblox R15, animaciones, exportación FBX/GLB e integración en la galería. También admite encargos parciales de modelado o conversión R15.
---

# Personajes de Blender a Roblox R15

Para crear un personaje del proyecto, seguir por defecto el flujo completo hasta la validación local y la prueba en Studio cuando sea posible. Si el usuario pide solo una etapa, respetar ese alcance. Trabajar directamente en Blender sin Tripo.

## Preparación

- Antes de editar, leer AGENTS.md, GEMINI.md (especialmente 3, 3.1, 5 y 6), docs/agent-guides/README.md y las guías aplicables. Revisar git status y conservar los cambios ajenos.
- Identificar el AssetId y la categoría en art/{Characters,Skins,Enemies,Bosses,Gallery}. Comparar con las carpetas, definiciones, GalleryConfig y R15Builder. Por ejemplo, NAR_FoxyNinja difiere del ID registrado NAR_FoxNinja. Si la identidad es ambigua, preguntar antes de sustituir recursos o duplicar entradas y avanzar en una copia aislada.
- Estudiar las imágenes adjuntas o locales del personaje. Si solo hay un marcador de imágenes y faltan referencias, pedirlas mientras se verifica el entorno. No inventar el diseño ni usar como referencia otro personaje de la conversación.
- Al comenzar un personaje, recordar cómo podrían servir roblox-vfx de zriptic, spr para transiciones, VFX Editor para efectos y RbxCameraShaker para impactos. Si hacen falta efectos, consultar primero docs/agent-guides/roblox-vfx/SKILL.md, LESSONS.md y sus referencias. Mantener daño y validación en servidor, efectos temporales y cámara en cliente.

## Modelar en Blender

1. Aplicar [blender-core](../blender-core/SKILL.md). Comprobar versión y herramientas reales. Usar scripts bpy parametrizados en tools/character-modeling/<AssetId>/. Agrupar operaciones por etapa y devolver métricas y capturas útiles. MCP es opcional. Verificarlo con una lectura antes de actuar sobre una sesión abierta. La CLI solo ve archivos guardados. Nunca reiniciar la escena del usuario. Si falta Blender, preparar lo posible e indicar qué no se ejecutó.
2. Seguir [la guía de modelado](references/reference-modeling.md). Alinear frente, perfiles y espalda. Medir proporciones y registrar detalles inferidos. Revisar el volumen inicial desde esas vistas y tres cuartos. Corregir antes de detallar y mostrar avances sin imponer aprobaciones intermedias.
3. Reproducir silueta, anatomía, rostro, cabello, vestimenta, accesorios y paleta. Separar ropa, cabello y elementos especiales cuando facilite animarlos. Conservar modificadores útiles, simetría editable y versiones de trabajo.
4. Crear materiales, texturas y UV. Revisar con cuadrícula la distorsión, densidad, márgenes, costuras, solapes accidentales y emblemas invertidos. Hornear el detalle que deba sobrevivir fuera de Blender. Entregar mapas por separado y usar rutas relativas o empacadas. Consultar [UV](../blender-retopology-uv/SKILL.md) y [horneado](../blender-texture-baking/SKILL.md) según la tarea.
5. Comparar a tamaño de juego con la cámara isométrica vigente de src/client/Controllers/CameraController.luau y su configuración. Priorizar silueta, contraste y detalles reconocibles a esa distancia. Guardar y reabrir el original editable antes de dividir mallas.
6. Seguir [la guía R15](references/roblox-r15.md) para convertir, animar, exportar, integrar y verificar. Para encargos parciales entrar en la etapa correspondiente y comprobar sus dependencias.

## Entrega y permisos

- En la carpeta del asset entregar `<AssetId>.blend`, `R15/<AssetId>R15.blend`, `R15/<AssetId>R15.fbx`, `R15/<AssetId>R15.glb`, texturas, recurso de galería .rbxmx, scripts y vistas frontal, trasera, tres cuartos e isométrica. Añadir poses y previsualizaciones de movimiento. Si ya existen originales, usar una versión nueva. Ajustar las entregas al alcance solicitado.
- Registrar referencias, supuestos, versión de Blender, ejes, escala, accesorios, clips y conteos evaluados de triángulos, objetos y materiales. Enlazar archivos y distinguir pruebas realizadas, defectos y pendientes en Blender, exportaciones, build y Studio.
- Nombres de archivos e identificadores en inglés. Comentarios y textos visibles en español. Iniciar cada Luau de src/ con `--!strict`. No montar tools/ en Rojo ni en el build. En art/ versionar solo .rbxmx y metadatos o imágenes ligeras permitidas. Conservar los binarios locales y comprobar exclusiones de Git.
- Después de cambios en src/ o art/ y antes de cada commit ejecutar `python build_rbxlx.py`. Confirmar código 0 y validación de SalvandoDimensiones_Offline.rbxlx.
- Solicitar autorización antes de publicar recursos externos. No publicar ni sincronizar el lugar completo sin autorización. Avisar antes de una subida autorizada y limitarla a los recursos acordados. Evitar reemplazar el lugar compartido con el archivo offline. Publicar animaciones bajo el grupo compartido o conceder acceso al universo 10789141073. Verificar el guardado en Studio cuando corresponda.
