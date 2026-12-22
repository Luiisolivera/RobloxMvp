# Pain · Camino Deva

**Guía de producción para Sol · SalvandoDimensiones · Valle del Chakra**

Sol, empieza por la pose de la foto. Haz que se reconozca a Pain de espaldas, de frente y desde la cámara alta del juego. La manga pesada en un solo lado y la mano libre en el otro cuentan cómo pelea. Cuando abre la palma, el jugador se aleja. Cuando cierra los dedos, se aparta de la línea de atracción.

![Propuesta de modelado de Pain en Roblox, de frente, perfil y espalda](../art/Bosses/Pain/Vistas.png)

[Ver la imagen original](../art/Bosses/Pain/Referencia.png) · La lámina es una propuesta visual generada a partir del frente. El perfil, la espalda y las profundidades son interpretaciones. Si hay diferencias, conserva la asimetría, la expresión y el diseño de la ropa de la imagen original.

**Alcance.** Primero entrega el modelo articulado en reposo. Después prueba la pelea en una copia local. El Valle del Chakra ya tiene a Vael en la ronda 5. Mantén ese recorrido intacto y deja a Pain como variante de prueba hasta que el equipo elija el jefe de producción. Las medidas, la vida y los tiempos que siguen son valores iniciales para probar.

## 01 · Fija la silueta en Studio

1. Abre una base plana en Roblox Studio y activa Explorer y Properties. En modo edición crea `Workspace.PainStudio` como `Model`. Añade un avatar del juego a un lado para comparar tamaños. Trabaja con luz neutra y sin efectos.
2. Coloca el origen O en el suelo entre ambas sandalias. La mirada apunta hacia −Z. Vista desde −Z, la derecha del personaje es +X y aparece a la izquierda del dibujo. La espalda queda en +Z. Usa un `HumanoidRootPart` invisible de 2 × 2 × 1 en (0 / 8,50 / 0) como `PrimaryPart`. Ancla la raíz durante la exposición.
3. Monta una maqueta gris con bloques de `SmoothPlastic`. Usa los centros respecto a O y los tamaños en orden X × Y × Z. Las medidas ya incluyen la escala de jefe. En la tabla, ± indica dos piezas. Redondea solo las aristas exteriores con biseles cortos para conservar la forma de bloque.
4. Compara en vista frontal. La punta más alta debe quedar en Y = 16, los ojos a 13,66, la cintura a 8,60, los puños a 6,45 y el bajo a 1,90. Acepta ±0,15 studs en altura. Antes de detallar, confirma que los antebrazos y la falda se separan visualmente.

| Pieza | Centro X / Y / Z | Tamaño en studs |
|---|---|---|
| Cabeza sin pelo | 0 / 13,45 / −0,08 | 1,90 × 2,30 × 1,90 |
| Cuello | 0 / 12,05 / 0 | 1,45 × 0,65 × 1,35 |
| Pecho | 0 / 11,05 / 0 | 3,32 × 1,85 × 1,88 |
| Abdomen | 0 / 9,47 / 0 | 2,95 × 1,50 × 1,62 |
| Brazos | ±2,26 / 10,65 / 0 | 1,22 × 2,35 × 1,44 |
| Antebrazos | ±2,56 / 8,33 / −0,04 | 1,28 × 2,38 × 1,50 |
| Manos | ±2,70 / 6,48 / −0,12 | 1,22 × 1,20 × 1,40 |
| Muslos ocultos | ±1,02 / 6,88 / 0 | 1,46 × 3,50 × 1,55 |
| Pantorrillas | ±1,36 / 2,91 / 0 | 1,40 × 4,54 × 1,40 |
| Sandalias | ±1,45 / 0,44 / −0,26 | 1,54 × 0,88 × 2,45 |

**Para medir otras piezas.** En el frente de la lámina de 1536 × 1024 usa X ≈ (296 − píxel horizontal) / 62 e Y ≈ (1006 − píxel vertical) / 62. En el perfil, Z ≈ (píxel horizontal − 748) / 62. El dibujo tiene algo de perspectiva. Ajusta los encajes en el rig antes de copiar decimales.

## 02 · Traza la tela y el color

| Superficie | Color | Cómo usarlo |
|---|---|---|
| Pelo | #ED791C | Crestas #FF9A2F y raíces #AC4512 |
| Piel | #E3C3AF | Laterales #C18E77 y línea fina de expresión |
| Túnica | #292B38 | Pliegues #191B28 y borde iluminado #393B4B |
| Forro | #67222D | Interior del cuello, vivo vertical y faja rota |
| Nubes | #933440 | Contorno marfil #FFF4EB |
| Receptores | #201E29 | Tapa gris #474450 con reflejo estrecho |
| Ojos | #B9ADC9 | Aros #423849 y pupila negra |
| Vendas | #E8E4E2 | Sandalias #44465B y suela #252433 |

1. **Hombro derecho (+X).** Levanta el cuello desde el hombro hasta Y = 13,20, junto a la oreja cubierta. Dale una abertura hacia fuera de 12° y 0,12 studs de grosor. Deja el forro vino visible desde arriba. Al otro lado el hombro queda al aire.
2. **Manga única.** Envuelve el brazo derecho en dos secciones articuladas. Usa 1,68 × 2,45 × 1,76 para la superior y ensancha la inferior de 1,68 a 2,12 de ancho hasta Y = 6,80. Inclina hacia fuera 7° y deja salir el puño. Reserva el brazo izquierdo (−X) para lanzar las técnicas.
3. **Desgarro.** Traza la solapa granate con vértices frontales (X / Y) en (+1,28 / 11,92), (+0,82 / 9,12), (+0,25 / 8,70), (−1,05 / 8,42) y (−1,88 / 8,60). Desde ahí vuelve hacia el centro con tres picos irregulares. El más largo baja a Y = 7,05. Deja ver una franja gris azulada bajo el abdomen. Separa la tela de la piel unos 0,04 studs.
4. **Túnica larga.** Construye dos faldones frontales independientes, dos laterales y uno trasero. Conecta con cuñas o malla los semianchos 1,85 / 2,42 / 2,90 en Y = 8,60 / 5,20 / 1,90. Usa profundidades totales de 2,15 / 3,00 / 3,90. Abre la costura vertical en X = +0,95, bordéala en granate y deja una ranura en V de 0,35 en el bajo.
5. **Nubes.** Dibuja primero la grande sobre el faldón del brazo desnudo, centro (−1,48 / 4,78), ancho 2,72 y alto 3,14. Haz tres lóbulos redondos, dos giros hacia dentro y una punta a la izquierda. El contorno marfil mide unos 0,12. Deja que el motivo continúe por el costado. Añade otra bajo la manga y una parcial hacia el borde opuesto. Usa una textura con UV o una calcomanía por panel, sin cortar un dibujo entre piezas que giren por separado.
6. **Espalda y pies.** Continúa la tela desde el hombro derecho hacia la cintura y deja libre la mitad superior izquierda. Repite una nube detrás bajo la solapa. Termina las piernas con dos o tres bandas blancas anchas, empeine gris y sandalia abierta. Adelanta el pie derecho 0,25 studs y gíralo 15° hacia fuera, como en la foto.

## 03 · Construye la expresión y los receptores

1. **Cabello.** Añade sobre la cabeza un casquete de 2,12 × 0,78 × 2,05 en Y = 14,65. Forma una estrella irregular con 10 a 12 cuñas grandes y una segunda fila trasera más corta. Abre el contorno hasta X = ±1,60. La punta central llega a Y = 16. Alterna las alturas laterales entre 14,9 y 15,85. Deja dos mechones largos junto a las sienes y una V limpia en el centro de la frente. Desde arriba deben verse facetas naranjas, sin un hueco central.
2. **Mirada.** Trabaja sobre la cara frontal de `Head` en Z local = −0,95. Coloca los centros de los ojos en (±0,48 / +0,21). Haz una abertura de 0,60 × 0,23 por ojo. Baja la esquina interior y dibuja una ceja casi recta. En cada iris lila grisáceo encaja tres aros finos, recortados por los párpados. Prueba una textura facial única para evitar que los aros parpadeen al alejar la cámara.
3. **Rostro.** A cada lado de la nariz coloca una barra negra vertical de 0,10 × 0,50 × 0,08 en X local = ±0,14, Y = −0,12. Añade boca corta en Y = −0,63, dos puntos bajo el labio en Y = −0,80 y cuatro aros pequeños por oreja. Comprueba la expresión seria con la boca cerrada. Mantén la frente despejada.
4. **Cuerpo.** Marca pectorales y abdomen con dos o tres cambios de plano. Haz un collar oscuro de púas cortas. Usa cilindros negros de diámetro 0,20–0,26 que sobresalgan 0,10 de la piel. Orienta el eje del cilindro perpendicular a la superficie. Coloca uno en el hombro desnudo, uno junto a la clavícula y cuatro en curva sobre el abdomen. En el brazo izquierdo separa dos sobre el codo y tres debajo. Suelda cada uno al segmento correspondiente.
5. **Lee la figura a 200 px de alto.** Deben sobrevivir el pelo naranja, el cuello alto, el brazo claro y la nube inferior. Si se pierden, ensancha primero la silueta y el contorno blanco. La luna roja de la referencia pertenece al fondo. Resérvala para la presentación y la definitiva. Mantén las manos vacías en reposo.

## 04 · Articula el modelo y guarda las poses

1. Crea una cadena de `Motor6D` desde la raíz a la pelvis, de ahí al pecho y a cada pierna. Del pecho cuelgan cabeza y brazos. Une cada brazo a su antebrazo y este a su mano. Usa pivotes mundiales en hombros (±1,72 / 11,60 / 0), codos (±2,43 / 9,50 / 0), muñecas (±2,66 / 7,12 / −0,08), caderas (±0,96 / 8,45 / 0) y rodillas (±1,22 / 5,15 / 0).
2. Para mantener la pose, elige el marco mundial P del pivote. Configura `Part0` como padre, `Part1` como hijo, `C0 = Part0.CFrame:ToObjectSpace(P)` y `C1 = Part1.CFrame:ToObjectSpace(P)`. Suelda los detalles rígidos a su soporte con `WeldConstraint`. Deja sin soldadura cruzada los codos, las rodillas y los faldones.
3. Da a cada faldón un pivote en la cintura. Haz que acompañe el paso unos 8° y que recupere el reposo con retraso. En los adornos usa `Massless = true` y desactiva `CanCollide`, `CanTouch` y `CanQuery`. Mantén el cuerpo detectable por el combate. Al probar locomoción libera la raíz según el controlador del NPC.
4. Guarda un ciclo de reposo de 4 s. En 0, 2 y 4 s marca pecho neutro, elevado 0,07 y neutro. La manga sigue 0,12 s después. En caminata usa zancada corta y torso erguido. Al atacar detén los pasos y mueve primero la mano izquierda. Añade un `Attachment` llamado `CastPalm` en la palma.
5. Guarda las poses `Idle`, `Walk`, `RodVolley`, `Push`, `Pull`, `Moon` y `Defeat`. Usa marcas `Tell`, `Hit` y `Recover` para revisar sincronización. En derrota baja la mano, dobla una rodilla y apaga los ojos. El servidor resuelve la muerte aunque el clip se interrumpa.

**Primera entrega.** Guarda `art/Bosses/Pain/Pain.rbxmx` editable y capturas de frente, perfil, espalda, cara y vista de juego. Revisa el paso, la elevación del brazo y el giro del cuello. Corrige cualquier intersección de manga, cara o faldón antes de añadir partículas.

## 05 · Ensaya la pelea en tres fases

**Primer ajuste.** Prueba 2400 de vida y `MovementConfig.BossWalkSpeed` (10 studs/s), tomando a Vael como referencia de escala de combate. Empieza con un jugador. Para 2–4 mide cuánto tarda el grupo en vencerlo antes de ajustar vida. Mantén el tamaño de la salida y el tiempo para reaccionar.

1. **Entrada · 2,5 s.** Proyecta una luna roja al fondo durante la presentación local. Pain está inmóvil, baja el mentón y muestra los ojos. Retira la luna al devolver el control. Espera a que se vea el suelo antes de iniciar el primer aviso.
2. **Fase 1 · Más del 60 %.** Abre con Estacas y enseña Repulsión cuando alguien se acerque. Alterna ambos gestos. Deja al menos 0,60 s libres tras la recuperación. Si nadie está a distancia válida, acércate sin golpear.
3. **Fase 2 · Del 60 % al 25 % sin incluir el 25 %.** Al llegar a 1440 de vida termina la acción en curso y muestra los ojos encendidos durante 1 s. Introduce Atracción, deja recuperar el control y sigue con Estacas. Cambia de objetivo entre lanzamientos si hay otros jugadores válidos.
4. **Fase 3 · 25 % o menos.** A 600 de vida activa Luna de gravedad una vez al entrar y vuelve a la rotación. Permite otra luna solo si se cumple su enfriamiento. Si un golpe salta dos umbrales, entra directamente en la fase correspondiente. Si muere, cancela todo de inmediato.

## 06 · Programa cuatro habilidades que se puedan esquivar

Los tiempos están en segundos. Cuenta el aviso desde que la zona queda fija, la ventana activa desde que termina el aviso y la recuperación desde el fin de la ventana. Cuenta el enfriamiento desde el inicio del lanzamiento. Cada ataque golpea como máximo una vez a cada jugador, incluso si pisan dos franjas. El daño indicado es de prueba.

| Técnica | Aviso | Activa | Recuperación | Enfriamiento | Daño |
|---|---|---|---|---|---|
| Estacas negras | 0,95 | 0,12 | 0,85 | 4 | 16 |
| Repulsión · Shinra Tensei | 1,35 | 0,15 | 1,40 | 7 | 22 |
| Atracción · Banshō Ten’in | 1,10 | 0,30 | 1,25 | 9 | 10 |
| Luna de gravedad · Chibaku Tensei | 2,40 | 0,20 | 2,30 | 24 | 32 |

### A · Estacas negras

**Gesto.** Levanta dos dedos de la mano libre. Elige un objetivo visible a 28 studs o menos. Al iniciar el aviso bloquea tres franjas de 28 × 2,4 studs, en abanico a −22°, 0° y +22° respecto del objetivo. Recorta cada franja en la primera pared. El jefe mantiene su orientación.

**Impacto.** Al bajar la mano aparecen las tres líneas negras a la vez. Resuelve las cajas simultáneamente. Deja un rastro corto de polvo en los extremos. El jugador sale lateralmente del rayado o cruza detrás de Pain. Las estacas visuales se apagan sin causar daño adicional.

### B · Repulsión

**Gesto.** Con un jugador a 10 studs o menos, abre la palma hacia fuera y clava los pies. Dibuja de inmediato el disco peligroso de radio 12 centrado en el suelo bajo Pain. Mantén fijo el perímetro y contrae una línea interior hacia el centro para contar el tiempo.

**Impacto.** Una onda blanca rompe el polvo hacia fuera. Golpea a quien siga dentro y desplázalo hasta 5 studs en dirección radial, frenando antes del muro o del borde navegable. La salida es alejarse más de 12 studs. Deja la mano baja toda la recuperación para que el equipo pueda contraatacar.

### C · Atracción

**Gesto.** Apunta a un jugador entre 9 y 26 studs de distancia y gira la palma hacia arriba. Marca un único corredor de 6 de ancho por 26 de largo, limitado por paredes. Dibuja flechas hacia el jefe. Al cerrar el puño deja de emitir las flechas.

**Impacto.** Quien siga en la franja recibe un golpe y se acerca hasta 6 studs durante 0,30 s. Detén el movimiento a 4 studs del centro o antes de un obstáculo. Permite caminar en cuanto termine. Para salir basta con cruzar un borde lateral. Evita encadenar una repulsión inmediata.

### D · Luna de gravedad

**Gesto.** Junta ambas manos y eleva un núcleo oscuro. Fija el centro en el suelo bajo la posición inicial de un jugador visible a 24 studs o menos. Dibuja un disco rayado de radio 14. Las partículas ascienden sin arrastrar al jugador. Mantén el núcleo por encima de las cabezas y deja visible el círculo completo.

**Impacto.** A los 2,40 s cierra las manos y colapsa el núcleo. Solo el disco marcado recibe daño. El jugador tiene que salir por el borde más cercano. Si la sala no ofrece una ruta transitable fuera del disco, cambia de centro antes de avisar o elige otro ataque. Al despejarse el polvo, Pain queda inclinado y vulnerable durante 2,30 s.

**Prueba de esquiva.** Con `PlayerWalkSpeed = 15`, recorrer 12 studs a velocidad constante lleva 0,80 s y recorrer 14 lleva 0,93 s. Prueba ambas salidas desde parado, junto a un muro y con latencia. Si hace falta correr o usar una habilidad de movilidad, amplía el aviso o reduce el radio. Comprueba también a quien esté fuera de cámara.

## 07 · Ajusta los efectos con las skills

1. **roblox-vfx de zriptic.** Lee `LESSONS.md` y las referencias `vfx-design`, `vfx-craft`, `vfx-motion`, `vfx-textures` y `vfx-camera-world`. Prepara en VFX Editor una plantilla por gesto. Usa un contorno oscuro, una línea marfil y rayas rojas para el peligro. Mantén limpio el suelo seguro. En los últimos 0,25 s engrosa el borde sin cambiar su radio.
2. **Capas.** En Estacas usa tres `Beam` oscuros con filo claro. En Repulsión expande una textura de anillo hacia fuera. En Atracción invierte el desplazamiento de la textura y concentra las motas en `CastPalm`. En Luna superpón un centro negro, un filo rojo y polvo ascendente con `ParticleEmitter`. Guarda el rojo intenso para la luna. Evita formar humo o explosiones con piezas visibles.
3. **Ensayo de Repulsión en VFX Editor.** En el instante de impacto emite un destello de palma de 0,07 s. A +0,03 s lanza el anillo blanco hasta el límite marcado durante 0,15 s. A +0,08 s levanta 12 ráfagas pequeñas de polvo que desaparecen antes de +0,60 s. Si usas las plantillas de la skill, configura `EmitCount` y `EmitDelay` en el reproductor correspondiente. El anillo es una consecuencia del golpe de área.
4. **spr.** Desde el cliente usa `ReplicatedStorage.ThirdParty.spr` para que un valor local de inclinación del faldón vuelva a cero al terminar el gesto. Prueba `spr.target(angle, 0.85, 4, {Value = 0})` sobre un `NumberValue`. Compón ese valor con la pose del faldón. Mantén el resorte fuera de la raíz, los límites de daño y el cronómetro.
5. **RbxCameraShaker.** Usa `ReplicatedStorage.ThirdParty.CameraShaker` solo en Repulsión y Luna. Prueba 0,16 y 0,25 s respectivamente, con rotación leve y reducción por distancia. Integra el desplazamiento después del encuadre base, como `BossRelojCameraOffset`. Devuelve identidad al terminar. Evita acumular cambios de cámara o duplicar la sacudida existente.
6. **roblox-ui.** Reutiliza la barra de jefe con el título «Pain · Camino Deva» y dos muescas al 60 % y al 25 %. Muestra el nombre de la técnica durante el aviso. Comprueba márgenes seguros, tamaño del texto y controles táctiles. Haz distinguibles las salidas por forma aun con el color desactivado.
7. **roblox-gameplay-mobile.** Con calidad baja reduce primero polvo y ráfagas secundarias. Conserva todas las señales y su duración. Compara tiempo por fotograma, memoria y tráfico con uno y cuatro jugadores en el mismo equipo. Mide durante la definitiva y después de diez reinicios.

## 08 · Integra la variante sin perder el encuentro actual

Lee `AGENTS.md`, las secciones 3 y 3.1 de `GEMINI.md` y `docs/Roblox_VFX_Herramientas.md`. Las rutas de Pain son propuestas para la implementación. Usa `--!strict` en Luau, identificadores en inglés y mensajes en español.

| Ubicación | Trabajo para Sol |
|---|---|
| `art/Bosses/Pain/` | Conserva los dos PNG y exporta modelo y clips editables. Si el rig se carga con Rojo, monta solo el modelo en `ServerStorage.PainAsset` y los clips necesarios en ReplicatedStorage. Comprueba la ruta offline. |
| `src/shared/Definitions/Enemies/Bosses/Naruto_Pain_Boss.luau` | Declara un `Id` nuevo, universo `Naruto` y nivel `FinalBoss`. El catálogo recorre las subcarpetas. Conserva la definición de Vael. |
| `src/shared/Configs/PainConfig.luau` | Reúne escala, vida, colores, umbrales y la tabla de ataques. Reutiliza `MovementConfig`. |
| `src/server/Enemies/Pain/` | Separa montaje, IA y resolución de golpes. Revisa `Enemies/Vael/VaelController.luau` y `Enemies/BossReloj/BossRelojService.luau` dentro de `src/server/`. |
| `src/server/EnemyService.luau` | Añade `SpawnPainBoss`, registra el modelo en enemigos activos y retíralo al morir o limpiar la sala. Reutiliza los contratos de recompensas y victoria de `SpawnVaelBoss`. |
| `src/client/Enemies/Pain/PainMotion.client.luau` | Mezcla reposo, locomoción y ataques según la hora de inicio. Detén poses y resortes al retirar el modelo. |
| `src/client/Controllers/VFX/Enemies/PainVFX.luau` | Implementa avisos y efectos locales. Enruta los mensajes de `AbilityEffect` en `src/client/Controllers/VFXController.luau`. |
| `src/server/GameServer.server.luau` | En la copia de ensayo, selecciona la variante en `spawnBossForRound` antes de la rama de Vael. Ajusta nombre, barra y anuncio juntos. Limita la prueba a Studio, a Naruto y a `activeUniverse.FinalBossRound`. Deja el selector apagado por defecto. |

1. **Servidor.** Sigue la secuencia buscar → acercarse → avisar → golpear → recuperar. Valida fase, enfriamiento, pertenencia a la partida, vida, distancia, visibilidad y estado de inmunidad. Descarta objetivos fuera de la sala. Filtra por personajes válidos y comprueba la raíz en el plano XZ contra la misma forma marcada. Registra cada víctima una sola vez por lanzamiento.
2. **Cliente.** Recibe un identificador de lanzamiento, técnica, origen, dirección o centro, límites recortados y hora común de impacto. Muestra la parte del aviso que aún falta. Descarta eventos viejos o cancelados. El servidor aplica daño y desplazamiento aunque falten efectos. Ningún cliente decide víctimas.
3. **Cierre.** Si el jefe muere, se destruye o se reinicia la ronda, invalida el lanzamiento, cancela tareas y desconecta señales. Limpia marcas, cámara y restricciones de movimiento. Verifica una sola victoria y una sola recompensa por participante. Aísla las utilidades en `tools/` y exclúyelas de `default.project.json` y `build_rbxlx.py`.

## 09 · Comprueba y entrega

- [ ] Frente y espalda coinciden con la misma manga derecha. Se reconocen la V del pelo, ojos, dos barras nasales, collar, borde roto, nubes y sandalias.
- [ ] A 200 px y con la cámara del juego, desplazamiento (42 / 58 / 42) y FOV 32°, la palma se distingue de la manga. Repite la prueba al girar el jefe 90° y 180°.
- [ ] Revisa cada ataque al inicio, 0,25 s antes del impacto, al golpear, a +0,30 s y al acabar. Compara el borde visual y la zona real con un jugador justo dentro y otro justo fuera.
- [ ] Prueba cuatro jugadores, dos franjas superpuestas, un objetivo invulnerable y otro que reaparece. Interrumpe un ataque al morir el jefe. Confirma que nadie recibe un golpe tardío.
- [ ] Prueba teclado y móvil horizontal en Studio y, si hay dispositivo, en hardware real. Anota equipo, calidad, latencia y mediciones. Identifica las pruebas pendientes.
- [ ] Tras cambiar `src/` ejecuta `python build_rbxlx.py` y exige salida 0. Abre la copia local, prueba la variante y luego desactívala. Confirma que Vael y el Jefe del Reloj siguen entrando por sus rutas.
- [ ] Entrega el modelo, clips, cinco vistas, un vídeo de las tres fases y una lista breve de ajustes y pruebas. Mantén la publicación fuera del ensayo.
