# Hidan en la galería

La base R6 de 17 huesos usa el perfil ShinobiAgile. La guadaña y el cable siguen la espalda mediante Spine. La galería muestra la pose estática entre Kakuzu y Deidara.

Para regenerar desde la raíz con Blender 5.3 y Python 3.14 se usan estos comandos.

```
blender -b --factory-startup --python-exit-code 1 -P tools/build_hidan.py
blender -b --factory-startup --python-exit-code 1 -P tools/kimimaro_motion.py -- --blend art/Bosses/Hidan/Hidan.blend --out-dir art/Bosses/Hidan/Motion --preset agile_male --foot-meshes Foot.L Foot.R --export-fbx --save-name HidanMotion --fbx-forward Z --fbx-scale FBX_SCALE_UNITS
python tools/pack_r6_gallery.py art/Bosses/Hidan/Hidan.blend
python build_rbxlx.py
```

Se verificaron pesos, UV, reimportación de FBX y GLB y ambos clips. Los builds offline y Rojo contienen cuatro bloques con 17 448 triángulos y un atlas de 1024 px. La proyección inicial cabe en pantalla cuadrada y horizontal.

Queda sincronizar con autorización y comprobar selección, giro, zoom y guardado en Studio. Para activar la locomoción se deben publicar Walk_Agile y Run_Ninja con acceso del universo compartido y registrar los identificadores en MinibossBaseMotionConfig.
