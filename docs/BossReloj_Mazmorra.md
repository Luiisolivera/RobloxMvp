# Jefe del Reloj en Black Clover

La integración local activa al Jefe del Reloj en la ronda 4 de la Mazmorra de Maná cuando `DungeonPrototype.Enabled` está activo. Tras derrotar a Megicula en la ronda 3, se abre la tienda y el portal conduce al nuevo encuentro. La victoria contra el Jefe del Reloj termina este tramo temporal.

El jefe tiene 1 800 puntos de vida y cambia de fase al llegar a 900. En ambas fases alterna entre **Tajo del Vacío** y **Lluvia de Meteoros Oscuros**. Gira hacia el objetivo y lanza el tajo desde su posición.

## Prueba directa

La sala de ensayo abre con **Tajo del Vacío**. Pulsa **T** para encolar otro tajo, **M** para encolar meteoros o **R** para reiniciar. El aro de 28 studs avanza a 24 studs/s. El recorrido está limitado por la distancia máxima del ataque y el borde de la arena. Su borde aplica 16 de daño una vez. Para esquivarlo, salta cuando pase el filo violeta.

La lluvia conserva cuatro tandas de hasta tres meteoros de 5,1 studs de diámetro. Cada círculo morado avisa durante 1,5 segundos y marca un radio de 6,5 studs. El servidor aplica 19 puntos por tanda a quien esté dentro del aviso al caer.

Para reconstruir la sala, ejecuta `rojo build tools/boss_reloj_preview/preview.project.json --output art/Bosses/BossReloj/EnsayoTajoVacio.rbxl`. Si cambias las poses, regenera los clips con `python tools/build_boss_reloj_attacks.py`.

## Prueba en la mazmorra

Abre `art/Bosses/BossReloj/SalvandoDimensiones_BossReloj.rbxl` en Studio y pulsa F5. Selecciona la Mazmorra de Maná, entra por la grieta y avanza por las salas. Para reconstruir esa copia usa `rojo build default.project.json --output art/Bosses/BossReloj/SalvandoDimensiones_BossReloj.rbxl`.

La prueba automatizada en una copia local comprobó el paso de la ronda 3 a la 4, las 13 214 piezas unidas a la raíz, la recepción de daño y el regreso al lobby. La prueba aplicó daño directamente a los humanoides para acelerar la progresión.

El archivo local generado no incluye todos los recursos del lugar de la nube. Integra los cambios sobre la versión actual de Studio antes de publicar para conservar sus modelos y scripts.
