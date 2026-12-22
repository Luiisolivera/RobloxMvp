# Deidara en la galería

Modelo creado directamente en Blender desde las seis vistas con la plantilla R6 de 17 huesos. El editable abre con los brazos bajos y los intercambios salen en T. Los controles Mantle y Mane mueven las caras del faldón. Los laterales siguen las piernas. El perfil ShinobiAgile usa el mismo adaptador de tela que Kimimaro.

Desde la raíz del proyecto con Blender 5.3 y Python 3.14 se puede regenerar así.

```
blender -b --factory-startup --python-exit-code 1 -P tools/build_deidara.py
blender -b --factory-startup --python-exit-code 1 -P tools/kimimaro_motion.py -- --blend art/Bosses/Deidara/Deidara.blend --out-dir art/Bosses/Deidara/Motion --preset agile_male --foot-meshes Foot.L Foot.R --export-fbx --save-name DeidaraMotion --fbx-forward Z --fbx-scale FBX_SCALE_UNITS
python tools/pack_r6_gallery.py art/Bosses/Deidara/Deidara.blend
python build_rbxlx.py
```

Se verificaron la reimportación de GLB y FBX, los pesos, las UV y ambos clips. Los builds de Python y Rojo contienen tres bloques de malla con 10.808 triángulos, un atlas de 1024 px y una altura de nueve studs. La proyección inicial de inspección se comprobó matemáticamente.

Queda sincronizar con autorización, probar en Studio la selección después de Kimimaro, el giro y el zoom con Mesh / Image APIs habilitadas y confirmar el guardado. Para usar los clips en juego hay que publicarlos bajo el grupo y registrar sus identificadores en MinibossBaseMotionConfig.
