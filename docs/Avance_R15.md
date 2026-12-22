# Revisión de articulaciones R15

La primera conversión dividía las mallas por posición. La revisión utiliza los pesos y las piezas originales de Blender para separar cabello, capas, armas y extremidades. Hidan conserva la guadaña en el torso y la capa en la cintura. Sus mangas incluyen tapas interiores en las articulaciones.

## Modelos revisados

Se corrigieron las asignaciones de Hidan, Fana, Zabuza, Kimimaro, Kakuzu, Deidara, Madara, Vanica, Zenon, Demonio Blanco y Pain. Sukuna se reconstruyó desde los nodos del GLB. Licht se separó por componentes conectados y conserva ajustes manuales pendientes.

La [lámina de poses](previews/R15_Progress.png) muestra Hidan, Fana y Kimimaro de arriba abajo. La columna izquierda muestra reposo y la derecha una pose de prueba calculada fuera de Studio.

## Verificación

- Los 13 recursos conservan sus 15 piezas y pasan la comprobación de índices y superficie con `python tools/check_gallery_r15.py`.
- Las tapas interiores añaden superficie en Hidan.
- Falta comprobar las poses y las uniones en Roblox Studio. Se observan posibles solapamientos en poses extremas.
- Los modelos de combate y el lugar en la nube no se han sincronizado.

## Regeneración

La conversión inicial de `tools/build_gallery_r15.py` se complementa con `tools/repair_gallery_r15.py` para los modelos con originales de Blender, `tools/repair_sukuna_r15.py` y `tools/fix_licht_r15.py`. El reparador de Blender utiliza Python 3.14 y Blender 5.3. Ejecutar después la verificación y `python build_rbxlx.py`.
