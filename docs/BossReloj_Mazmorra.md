# Jefe del Reloj en Black Clover

La integración local activa al Jefe del Reloj en la ronda 4 de la Mazmorra de Maná cuando `DungeonPrototype.Enabled` está activo. Tras derrotar a Megicula en la ronda 3, se abre la tienda y el portal conduce al nuevo encuentro. La victoria contra el Jefe del Reloj termina este tramo temporal.

El jefe camina hacia jugadores alejados, gira al acercarse y planta los pies antes de atacar. Tiene 1 800 puntos de vida y cambia de fase al llegar a 900. Empieza con Pulso de las Doce, Corte del Segundero y Péndulo. En la segunda fase incorpora Eco inverso, Lluvia de Meteoros Oscuros y Medianoche. El servidor mueve la raíz y fija el origen de cada ataque al terminar la aproximación. El cliente mezcla la marcha con el reposo y las poses de ataque. Los clips editables están en `ReplicatedStorage.ReposoBossReloj` y `ReplicatedStorage.AtaquesBossReloj`. La marcha se calcula en `src/client/Controllers/BossRelojGait.luau`.

## Prueba directa

Abre `art/BossReloj/BossReloj_Meteoros.rbxl` y pulsa **F5** para ensayar **Lluvia de Meteoros Oscuros**. La sala lanza el ataque al inicio. **M** encola otra lluvia para después del ataque activo. **R** reinicia la sala.

La lluvia aparece en la fase 2 de la mazmorra. Son cuatro tandas de tres meteoros repartidos entre el área de los jugadores y distintos sectores de la arena. Cada círculo rojo marca 6,5 studs de radio durante 1,5 segundos. El servidor aplica 19 puntos por tanda a quien siga dentro de un aviso al caer. Los puntos se fijan al iniciar el ataque y los meteoros bajan con TweenService en cada cliente.

Abre `art/BossReloj/BossReloj_Caminata.rbxl` en Studio y pulsa **F5**. Quédate en el punto de aparición para ver cómo llega caminando. Aléjate durante la recuperación para que vuelva a caminar. Pulsa **Q** para golpear, **P** para bajar al jefe a media vida y probar la segunda fase, y **R** para reiniciar. También puedes usar los botones de la sala.

Para reconstruir la sala de meteoros ejecuta `rojo build tools/boss_reloj_preview/preview.project.json --output art/BossReloj/BossReloj_Meteoros.rbxl`. Si cambias las poses de ataque, regenera los clips con `python tools/build_boss_reloj_attacks.py`.

## Prueba en la mazmorra

Abre `art/BossReloj/SalvandoDimensiones_BossReloj.rbxl` en Studio y pulsa F5. Selecciona la Mazmorra de Maná, entra por la grieta y avanza por las salas. Para reconstruir esa copia usa `rojo build default.project.json --output art/BossReloj/SalvandoDimensiones_BossReloj.rbxl`.

La prueba automatizada en una copia local comprobó el paso de la ronda 3 a la 4, las 13 214 piezas unidas a la raíz, la recepción de daño y el regreso al lobby. La prueba aplicó daño directamente a los humanoides para acelerar la progresión.

El archivo local generado no incluye todos los recursos del lugar de la nube. Integra los cambios sobre la versión actual de Studio antes de publicar para conservar sus modelos y scripts.
