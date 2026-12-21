# Galería de personajes

En el lobby, acércate al pedestal **Galería de personajes** y usa **Entrar**. En la sala, los controles **Anterior** y **Siguiente** cambian la exhibición para todos los jugadores. El control **Lobby** permite regresar.

Para observar la estatua, acércate al pedestal central y pulsa **Inspeccionar**. Arrastra con el ratón o el dedo para girar la cámara. Usa la rueda o los botones **+** y **−** para acercar y alejar. **Frente** restablece el encuadre y **Cerrar** o la tecla **Q** devuelve la cámara al juego. La inspección es local para cada jugador.

El catálogo se encuentra en `src/shared/Configs/GaleriaConfig.luau`. Incluye Jogo, Demonio blanco, Sukuna, Pain y Vetto. Las exhibiciones son estatuas y no participan en combate.

Para actualizar solo Sukuna, usa la guía de `art/Sukuna/V2`. El segundo comando conserva las otras estatuas y genera a la vez las seis piezas de combate y el atlas compartido de 1024 × 1024. Sincroniza ambos paquetes junto con el cliente.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/build_sukuna_v2.py
python tools/pack_sukuna_v2.py
python build_rbxlx.py
```

Vetto usa los datos de su versión Fase 3. Para actualizar su entrada desde el archivo Blender, ejecuta los dos comandos siguientes después de reconstruir el paquete base.

```powershell
blender -b --factory-startup --python-exit-code 1 -P tools/add_vetto_gallery.py
python tools/add_vetto_gallery.py --merge
```

Las mallas de Demonio blanco y Sukuna se generan en el servidor y se convierten en contenido estático de la sesión mediante `CreateDataModelContentAsync`. Así se distribuyen a los clientes sin consumir su presupuesto de mallas editables. La experiencia necesita permitir las API de mallas e imágenes editables. Pain usa una copia de su modelo existente en el servidor.

Para reconstruir los datos de los dos modelos desde sus GLB, ejecuta desde la raíz del proyecto con Blender y Python 3.14 disponibles.

```powershell
blender -b --factory-startup -t 4 --python-exit-code 1 -P tools/build_gallery_meshes.py
python tools/compress_gallery.py
python build_rbxlx.py
```

La reconstrucción sobrescribe `GaleriaModelos.rbxmx`. Para agregar otro GLB, incorpora su ruta al listado de `tools/build_gallery_meshes.py`, regenera los datos y añade su identificador al catálogo.
