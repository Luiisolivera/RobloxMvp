# Jefe final del reloj

> **Política de archivos en Git:** los lugares de estudio/prueba (`.rbxl` y `BossReloj_Estudio.rbxlx`) y los binarios `.rbxm` se regeneran localmente con los scripts de `tools/` y están ignorados en `.gitignore`. En Git solo se versionan los `.rbxmx`, este `README.md` y las capturas `Vistas/*.jpg`.

Abre **BossReloj_Estudio.rbxlx** en Roblox Studio para inspeccionar la figura y el arma con iluminación de estudio. También están guardadas en `ReplicatedStorage > Assets > Bosses`. **BossReloj.rbxmx** contiene ambos modelos para importar en otro lugar.

En el editor de animaciones, selecciona **BossReloj_Estudio**. Sus 26 articulaciones `Motor6D` mueven el torso, la cabeza, brazos, antebrazos, manos, piernas, pies, alas, tres grupos de melena, halo y seis ruedas. El modelo incluye `AnimationController > Animator`. El arma tiene su propio pivote `Grip` para vincularla a una mano cuando la pose lo requiera.

La figura conserva el pelo, los desgarros, las grietas y la relojería como geometría facetada editable por piezas. La altura total con el halo es de unos 18,4 studs. Las fotos de revisión están en **Vistas**. Para regenerar los archivos XML desde el proyecto, ejecuta `python tools/build_boss_reloj.py`.

## Animación de reposo

Abre **BossReloj_Reposo.rbxl** y pulsa **F8** para simular sin avatar. El reposo se reproduce en bucle. La comprobación de las uniones y el movimiento escribe su resultado en **Salida** con la etiqueta `[BossRelojReposo]` al completar dos ciclos.

**ReposoBossReloj.rbxm** contiene el `KeyframeSequence` editable. El clip dura 12 segundos y tiene 49 fotogramas clave. Anima dos alas, tres grupos de melena y seis engranajes. También está dentro de `ServerStorage` en el lugar de prueba. El clip se registra localmente para la reproducción en Studio.

Para regenerar el clip y el lugar de prueba, ejecuta `python tools/build_boss_reloj_idle.py`. Añade `--repack-rig` para regenerar también los modelos y el lugar estático con sus soldaduras de posición explícita.

## Sala de inspección para jugadores

**BossReloj_SalaDePrueba.rbxl** reproduce los fotogramas en el cliente y ofrece vistas de frente, perfil, espalda y detalle. Ábrela en Studio y pulsa **F5** para probarla como jugador. Para regenerarla, ejecuta `python tools/build_boss_reloj_idle.py --playtest`.
