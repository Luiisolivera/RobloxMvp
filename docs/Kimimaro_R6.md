# Kimimaro en la galería

El editable local en art/Bosses/Kimimaro/Kimimaro.blend usa la plantilla R6 de 17 huesos del proyecto. Se modeló directamente en Blender a partir de las seis vistas. La pose de galería mide nueve studs. Los intercambios FBX y GLB salen en T.

Para regenerarlo, ejecutar con Blender en segundo plano y desde la raíz del proyecto.

```
blender -b --factory-startup --python-exit-code 1 -P tools/build_kimimaro.py
blender -b --factory-startup --python-exit-code 1 -P tools/kimimaro_motion.py -- --blend art/Bosses/Kimimaro/Kimimaro.blend --out-dir art/Bosses/Kimimaro/Motion --preset agile_male --foot-meshes Foot.L Foot.R --export-fbx --save-name KimimaroMotion --fbx-forward Z --fbx-scale FBX_SCALE_UNITS
blender -b --factory-startup --python-exit-code 1 -P tools/check_kimimaro.py
python tools/pack_r6_gallery.py art/Bosses/Kimimaro/Kimimaro.blend
python build_rbxlx.py
```

El adaptador de movimiento usa la biblioteca compartida. Mantle controla el panel delantero y Mane controla el trasero. Ambos dependen de Root. Al generar clips nuevos, mantener esa adaptación para que la tela acompañe la zancada.

Se comprobaron las reimportaciones, la textura de 1024 × 1024, las tres mallas comprimidas del build y el encuadre inicial de inspección por proyección matemática. El lugar compartido sigue sin sincronizar. Queda probar en Studio la selección después de Zabuza, el giro y el zoom con las API de malla e imagen habilitadas. Los dos clips locales están pendientes de publicación bajo el grupo y de asignación de sus identificadores.
