---
name: roblox-power-animation
description: Crea o ajusta animaciones de poderes de héroes, enemigos y jefes de SalvandoDimensiones en Roblox. Úsala para coreografiar ataques, combos, lanzamientos, transformaciones y definitivas en Blender o Luau, sincronizar cuerpo, arma, efectos y cámara con el combate o corregir desfases. Para partículas aisladas consulta roblox-vfx.
---

# Animación de poderes

## Definir el encargo

Lee AGENTS.md, GEMINI.md (§3, 3.1, 5 y 6) y docs/agent-guides/README.md desde la raíz. Revisa git status y conserva el trabajo existente. Localiza el modelo jugable y su rig, la habilidad, el controlador que reproduce sus poses y el código que determina el contacto. Una estatua de galería puede llevar un rig distinto.

Pregunta en español, en un solo bloque, únicamente lo que siga sin resolverse y cambie el resultado. Identifica personaje y variante, acción y objetivo, mano o arma, referencia o intención visual, restricciones de tiempo y entrega deseada. Si falta el rig, ofrece bloquear las poses en un maniquí compatible e indica qué falta validar. Para ajustes conserva los rasgos que ya funcionan.

Por defecto crea una animación de combate anime con poses marcadas e impactos rápidos. Sincroniza cuerpo, arma si corresponde, efectos visuales y cámara sobre una misma línea de tiempo. Elige Blender, Luau o ambos según el rig y el poder. Si el usuario delimita el encargo, respeta ese alcance. Avanza hasta una vista previa local aislada sin editar src/ ni los assets de producción.

Incluye en cada prompt de animación, incluso si el encargo solo pide texto, esta indicación explícita: «Muestra toda la habilidad con cámara isométrica 2.5D fija, elevada y en diagonal trasera al personaje, de modo que se vean su espalda y un costado. Mantén fijos el ángulo y la distancia durante toda la acción, sin órbitas, cortes ni zoom». Si el usuario pide otra cámara expresamente, describe su encuadre con la misma precisión.

Pide en cada prompt que la demostración incluya al menos un enemigo visible en el encuadre. Describe cómo participa según la habilidad. Colócalo en la trayectoria de los proyectiles o desplazamientos, dentro del alcance de los ataques de área, o como oponente durante las transformaciones y los movimientos de apoyo. Usa varios enemigos si la habilidad atraviesa o alcanza a varios objetivos.

## Coreografiar a partir del contacto

1. Lee el contrato real del poder. Anota el inicio, la liberación, cada contacto, el desplazamiento y el momento de recuperar el control. Distingue lanzamiento, viaje e impacto. Conserva tiempos, daño, alcance y enfriamiento salvo solicitud expresa.
2. Fija primero la pose de contacto. Marca en segundos y fotogramas la preparación, el impulso, el contacto y la recuperación. Usa los FPS de la escena y calcula cada fotograma desde el inicio para evitar deriva. Anota apoyo, línea de acción, trayectoria de mano o punta, evento y acento visual por pose.
3. Bloquea poses sin efectos. Comprueba la silueta al tamaño del personaje en juego. Adelanta el cambio de peso al movimiento del brazo, encadena cadera, torso, hombro y muñeca. Mantén pies plantados durante apoyos y agarres estables. Revisa arcos, penetraciones y límites articulares. Ajusta curvas para diferenciar tensión, aceleración y frenado.
4. Para combos, encadena la salida de un golpe con la carga del siguiente y conserva una salida si se interrumpe. Para cargas variables, separa entrada, bucle sin salto, liberación y cancelación. Para proyectiles, deja que el lanzador recupere la postura aunque el proyectil siga viajando.

### Ejemplo de encargo con tiempos precisos — Tornado oscuro

Aplica esta coreografía a un espadachín original o al modelo aportado para el encargo. Es un ejemplo de planificación, no una duración obligatoria para otras habilidades. La previa dura 3,75 s a 60 FPS (225 fotogramas desde f0 hasta f224, con el límite final en f225). Los intervalos entre poses son transiciones propuestas.

| Tiempo | Cuerpo y espada | Efectos y cámara |
| --- | --- | --- |
| 0,00–0,75 s | Mirada al frente, piernas separadas y rodillas flexionadas. Extiende a la derecha la espada negra con una mano. | Humo negro y chispas rojas y moradas nacen de la hoja. Mantén el encuadre estable. |
| 0,75–1,00 s | Lleva la empuñadura al pecho y acerca la mano izquierda hasta cerrar el agarre. | Sigue la hoja con el humo. Conserva visibles las manos. |
| 1,00–1,25 s | Con ambas manos al pecho, eleva la espada ligeramente hacia la derecha y carga la cadera. | Acerca suavemente la cámara sin recortar la punta. |
| 1,25–1,50 s | Pivota el pie de apoyo y deja que las caderas inicien el giro antes de extender los brazos. | Reduce el humo para revelar la salida del corte. |
| 1,50–2,00 s | Gira sobre el eje vertical con un corte horizontal amplio y brazos extendidos. | Dibuja estelas curvas negras, rojas y moradas siguiendo la base y la punta de la hoja. Abre el plano para mostrar el arco. |
| 2,00–2,25 s | Acelera en el mismo sentido, sin saltos de orientación. | Enlaza la estela con la base del vórtice a ras del suelo. |
| 2,25–3,75 s | Mantén el giro hasta quedar totalmente envuelto. | Eleva el tornado negro con anillos morados y destellos rojos. Simula grietas, polvo y rocas orbitando hasta el último fotograma. Aplica un impulso breve de cámara al surgir el vórtice y estabiliza el horizonte. |

Para giros completos, registra ángulos acumulados y muestrea con separaciones angulares menores de 180° para evitar que la interpolación invierta el giro. Verifica que la segunda mano permanezca en la empuñadura. Mantén la cámara independiente del giro. El cierre visual del ejemplo ocurre con el tornado activo. Limpia los recursos al finalizar sin añadir una recuperación al clip. No deduzcas daño ni destrucción real del escenario de estos efectos.

## Producir la animación

Genera un artefacto reproducible cuando se pida animar. Elige según el rig y la entrega.

- **Blender** para poses complejas, armas a dos manos o clips editables. Trabaja sobre una copia, comprueba escala, ejes, jerarquía, pose de reposo y deformación. Crea una acción independiente. Si reutilizas movimientos, consulta docs/Biblioteca_Movimientos_Base.md y tools/motion_library_catalog.json y aplica únicamente clips compatibles con tools/apply_motion_to_character.py. Hornea restricciones sobre los huesos de salida y revisa la reimportación del FBX cuando corresponda.
- **Luau** para dirección dinámica, duración variable o controladores procedurales existentes. Mapea las articulaciones reales. Mezcla entrada y salida con la locomoción y evita que dos controladores escriban en la misma articulación. Si el servidor mueve la raíz, elimina del clip el desplazamiento horizontal duplicado.
- **Flujo mixto** para reproducir poses editadas a tiempos de combate variables. Si existen, estudia archive/PulseDrive/exportFox.py y archive/AntiMagicTornado/build.py sin ejecutarlos directamente. Escriben en src y suponen rigs concretos. Adapta una copia a rutas de prueba y verifica conversión de ejes, reposo, lateralidad y altura. Para cada tramo interpola entre sus poses usando el tiempo transcurrido dividido por la duración del tramo, limitado a [0, 1]. Salta tramos de duración cero.

## Sincronizar con el juego

- Héroes. Sigue src/shared/Definitions/Characters/, src/server/Services/Combat/Kits/, src/client/Controllers/HeroAnimationController.luau y Animations/Heroes/ en la misma carpeta que el controlador. Para enemigos y jefes consulta src/shared/Configs/, src/server/Enemies/ y src/client/Enemies/ por nombre.
- Respeta los eventos existentes. Si hay StartedAt en tiempo de servidor, calcula el desfase con workspace:GetServerTimeNow() y entra en la fase vigente. Si existe CastId, asocia cada reproducción al actor y a ese identificador. Ignora cancelaciones antiguas. Los marcadores visuales nunca deciden daño, colisiones ni validaciones.
- Para efectos lee docs/agent-guides/roblox-vfx/LESSONS.md, SKILL.md y las referencias aplicables de esa carpeta. Coordina VFXController.luau y VFX/Heroes/ o VFX/Enemies/ en el cliente. Ancla la carga al emisor y separa el proyectil al soltarlo. Reserva la máxima intensidad para el contacto confirmado. Usa spr, VFX Editor o RbxCameraShaker si encajan con CameraController y evita acumular sacudidas.
- Al terminar, cancelar, morir o cambiar de personaje, desconecta callbacks, retira efectos y restaura articulaciones y cámara sin interferir con la siguiente acción.

## Verificar y entregar

Muestra la previa principal a velocidad real con el encuadre isométrico 2.5D fijo desde arriba y en diagonal trasera, salvo que el usuario haya pedido otro encuadre. Indica en la entrega si usaste la cámara de juego o una aproximación local. Prueba cada habilidad contra enemigos del juego en Studio cuando esté disponible. Para las habilidades ofensivas, comprueba el acierto y el fallo y revisa que el impacto y la reacción del enemigo se entiendan desde ese encuadre. Revisa el contacto fotograma a fotograma desde esa perspectiva y usa una vista lateral como comprobación adicional. Comprueba interrupción y repetición rápida. En Studio verifica también cómo lo ve otro jugador cuando sea posible. Si la previa solo usa un enemigo simulado, indícalo al entregar.

Presenta la previa local con las tres capas sincronizadas e indica si alguna está simulada o pendiente. Pregunta «¿Apruebas esta versión para integrarla o quieres ajustar el movimiento, los efectos o la cámara?». Espera la respuesta antes de integrar. Si hay ajustes, presenta una nueva previa. La aprobación de la integración local no autoriza una subida.

Al integrar usa --!strict, identificadores en inglés y comentarios y UI en español. Conserva originales y binarios de trabajo fuera del control de versiones. Tras tocar src/ o art/ ejecuta python build_rbxlx.py y confirma código 0. Para publicar o sincronizar requiere autorización del usuario y avisa antes de subir. Usa el grupo compartido o acceso al universo 10789141073. Nunca sustituyas el lugar con el build offline.

Entrega enlaces a archivos, duración, instante de contacto, pruebas realizadas y pendientes concretos.
