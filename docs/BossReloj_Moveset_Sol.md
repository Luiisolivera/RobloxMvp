# BossReloj · Plan de combate para Sol

**Encargo.** Sol, implementa y prueba cinco ataques para el Jefe del Reloj que ya está en la ronda 4 de la Mazmorra de Maná. Conserva su modelo, su báculo, los 1 800 puntos de vida y el reposo de 12 segundos. El jefe domina la arena desde su sitio. El jugador aprende a leer el puño, las alas y la dirección de las agujas antes de mirar el suelo.

**Alcance.** Este documento es el diseño de trabajo. Los clips de ataque y los efectos descritos están por crear. El pulso actual aporta el radio, el aviso y el daño iniciales. Los demás valores son propuestas para la primera prueba. Trabaja en una copia local y entrega el resultado sin publicar.

## 1. Comprueba la partida de referencia

1. Lee `AGENTS.md`, `docs/BossReloj_Mazmorra.md`, `art/Bosses/BossReloj/README.md` y `docs/Roblox_VFX_Herramientas.md`. La guía antigua `BossFinal_Sol.md` sirve para consultar las proporciones. La figura y el arma ya están construidas.
2. Revisa los cambios locales antes de editar. Conserva los archivos en curso. Desde la raíz ejecuta `rojo build default.project.json --output PruebaRelojAntes.rbxl` con un nombre libre. Abre la copia en Studio y pulsa F5.
3. Entra en la Mazmorra de Maná. Comprueba la secuencia de Megicula, tienda, portal y ronda 4. Graba unos segundos del reposo y un pulso desde la cámara del jugador. Anota tiempo por fotograma, memoria y tráfico de red para comparar después en la misma máquina.
4. Localiza el jefe mediante la etiqueta `BossRelojDungeon`. Comprueba que `JefeDelReloj` recibe daño, que al morir se concede la victoria una vez y que se vuelve al lobby. Si algo ya falla, déjalo anotado antes de tocarlo.

| Archivo existente | Qué debes conservar o ampliar |
| --- | --- |
| `src/server/GameServer.server.luau` | Mantén la entrada a la ronda 4, la barra del jefe, las recompensas y el final de partida. |
| `src/server/EnemyService.luau` | Conserva `SpawnBossReloj(position, onDied)` y el registro en enemigos activos. |
| `src/server/BossRelojService.luau` | Conserva `Spawn(floorPosition, parent, onDied)`, el montaje y el humanoide. Sustituye el bucle del pulso cuando funcione su versión nueva. |
| `src/client/BossRelojMotion.client.luau` | Amplía el reproductor de poses existente para mezclar reposo y ataques. |
| `src/client/Controllers/VFXController.luau` | Añade el despacho de efectos del reloj sin cambiar los mensajes de otros personajes. |
| `default.project.json` | Conserva `BossRelojAsset`, `ReposoBossReloj` y `ThirdParty`. Añade las nuevas secuencias editables al proyecto. |

**Listo cuando** puedas comparar el encuentro original con la copia y sepas qué parte de la partida controla cada archivo.

## 2. Prepara las herramientas y define el lenguaje visual

1. Aplica `roblox-gameplay-mobile` para tiempos de esquiva, validación del servidor y rendimiento. Para `roblox-vfx` de zriptic, lee primero `LESSONS.md` y después las referencias `vfx-design`, `vfx-craft`, `vfx-motion`, `vfx-textures` y `vfx-camera-world`.
2. Abre **VFX Editor** en Studio. Prepara tres efectos reutilizables en una carpeta de ensayo. Crea una marca de suelo con borde oscuro y divisiones de reloj, una estela doble del cristal y un estallido breve de astillas de luz. Usa `ParticleEmitter`, `Beam` y `Trail` con texturas. Los soportes invisibles solo sirven para situar los efectos. Evita construir destellos, humo o fragmentos con piezas 3D visibles.
3. Toma los colores del modelo. Usa negro azulado `#15141E` como fondo, plata `#BCCAED` para divisiones, hielo `#DAF0FF` en el instante de golpe y azul `#829BEF` para energía. Reserva ámbar `#FFC46B` para el borde que está a punto de golpear.
4. Indica el peligro también mediante formas. Delimita toda la zona desde el primer instante, raya su interior y deja limpio el espacio seguro. En ataques dobles, usa borde continuo para el siguiente golpe y discontinuo para el posterior. Marca el último cuarto de segundo engrosando la línea. Ningún destello debe ocultar la salida.
5. Usa `ReplicatedStorage.ThirdParty.spr` para el pequeño rebote del brillo del halo o de una luz local al terminar el golpe. Empieza con amortiguación 0,85 y frecuencia 4. Evita que un resorte altere la posición del borde peligroso o el instante del impacto.
6. Reserva **RbxCameraShaker**, instalado como `ReplicatedStorage.ThirdParty.CameraShaker`, para Pulso y el cierre de Medianoche. Ajusta la cámara en el paso 11.

**Listo cuando** el aviso siga siendo comprensible en escala de grises, a distancia de juego y con las partículas secundarias apagadas.

## 3. Ajusta el cuerpo antes de animar

1. Abre `art/Bosses/BossReloj/BossReloj_SalaDePrueba.rbxl` para revisar el reposo desde el frente, el perfil y la espalda. La sala original prueba el reposo. Haz los ensayos de ataque en otra copia con el arma montada como en la mazmorra.
2. Comprueba las 26 articulaciones `Motor6D`. Identifica cada una por `Part1.Name`, igual que el reproductor. Mantén anclada la raíz a 9 studs sobre `floorPosition`. Toma ese punto del suelo como origen de las áreas de daño. El centro de la arena y el punto del jefe están separados 12 studs en Z.
3. Verifica qué brazo lleva el báculo mirándolo de frente. La cadena correcta es `Torso → UpperArmR → ForearmR → FistR → UnionDelBaculo → Grip`. `UnionDelBaculo` es un Weld. El arma sigue al puño. Evita animar sus piezas por separado.
4. **Comprueba la punta del cristal.** En el constructor, el puño está a Y 8,32, el pivote original a Y 10,80 y la punta a Y 0,10. Si al montar el arma se entierra, prueba a sujetarla por un punto del asta situado a Y 8,10 en el modelo original. Esto eleva el pivote unos 2,70 studs respecto al agarre. Compensa la inclinación inicial del puño y conserva la separación frontal de 0,8. Ajusta el desplazamiento local de la unión antes de crear los clips. Verifica la altura real de la punta y el contacto de la mano desde el perfil.
5. Construye tres poses de prueba. En guardia, baja los hombros y deja la esfera visible. En carga, lleva el peso hacia atrás, acerca el codo y pliega las alas. En descarga, adelanta el pecho y permite que el brazo libre compense el movimiento. Mantén los puños cerrados.
6. `Head` y `Cuello` cuelgan del torso. Orienta la cabeza directamente. Compensa en `LegL/R` y `FootL/R` la inclinación del torso para mantener los pies apoyados. Usa 4–9° de inclinación y hasta 25° de torsión como punto de partida. Si el manto atraviesa el suelo, reduce primero la inclinación.
7. Haz que la mirada preceda al brazo unos 0,10 s. El pecho inicia la fuerza, el hombro la transmite y el puño remata. Retrasa la melena entre 0,08 y 0,12 s. Deja que las puntas de las alas se asienten después del torso. El halo se mueve poco salvo en la segunda fase.

**Listo cuando** se distingan las tres poses a tamaño de juego, el báculo permanezca en la mano y el cuerpo vuelva a guardia sin saltos.

## 4. Crea una única tabla de tiempos

Crea `src/shared/BossRelojConfig.luau` para los identificadores, tiempos y dimensiones. Usa segundos desde el inicio de cada ataque y distancias en studs. La preparación dura hasta el primer impacto. La recuperación empieza justo después del último. El enfriamiento de cada habilidad cuenta desde el inicio de su uso.

| Clip | Impactos | Recuperación | Fin del clip | Enfriamiento | Daño por golpe | Zona |
| --- | --- | --- | --- | --- | --- | --- |
| Pulso | 1,60 | 1,80 | 3,40 | 8 | 18 | Disco de radio 17 |
| Segundero | 1,25 | 1,20 | 2,45 | 5 | 14 | Carril de 76 × 8 |
| Pendulo | 1,40 y 2,80 | 1,40 | 4,20 | 11 | 12 | Dos lados de un disco de radio 22 |
| Eco | 2,00 y 3,20 | 1,50 | 4,70 | 13 | 13 | Dos posiciones de radio 7 |
| Medianoche | 2,20 y 4,00 | 2,40 | 6,40 | 26 | 20 y 24 | Corona de 18 a 36 y disco de 18 |

- Cada impacto es una comprobación instantánea en el servidor. La luz y la estela pueden durar más. Una misma persona solo puede recibir daño una vez por impacto.
- Crea cinco `KeyframeSequence` editables sin bucle en `ReplicatedStorage.AtaquesBossReloj`. Usa los identificadores exactos de la tabla. Nombra los fotogramas de contacto `Impacto1` e `Impacto2`. Añade claves intermedias en los cambios rápidos. El ejemplo de construcción está en `tools/build_boss_reloj_idle.py`.
- Conserva el reposo de fondo. Para cada articulación, combina la pose actual de reposo con la desviación del ataque. Empieza y termina cada desviación en identidad. Mantén un único escritor de `Motor6D.Transform` en `PreSimulation`. Guarda en caché las articulaciones y fotogramas al registrar el jefe.
- Los giros de `RuedaMayorL/R`, `RuedaBajaL/R` y `SateliteL/R` deben continuar aunque cambie el clip. Acumula el ángulo cuando cambies la velocidad. Evita reiniciar las ruedas al pasar a reposo.
- Implementa primero **Pulso completo**, desde el aviso hasta la recuperación. Cuando coincidan animación, borde e impacto en dos clientes, utiliza ese mismo sistema para los demás.

## 5. Pulso de las Doce · enseñar a salir

**Lectura del jugador.** El jefe alza el báculo en vertical y recoge las alas. Sal del círculo. Cuando golpee, vuelve a entrar para castigarlo.

| Tiempo | Cuerpo y arma | Efecto y combate |
| --- | --- | --- |
| 0,00–0,65 | Baja la mirada hacia el suelo, carga el hombro armado hacia atrás y eleva el puño. | Dibuja el borde fijo de radio 17 con doce marcas. Enciéndelas en orden hasta el impacto. |
| 0,65–1,32 | Sube el codo, inclina el torso 7° hacia atrás y recoge ambas alas unos 15°. | Atrae motas hacia la esfera del arma. Conserva el hueco negro del pecho. |
| 1,32–1,48 | Mantén la pose arriba y detén brevemente las ruedas. | Resalta la última marca y el contorno completo. |
| 1,48–1,60 | Baja el brazo con decisión, inclina el pecho hacia delante y planta la punta. | A 1,60 aplica 18 de daño si la distancia horizontal al jefe es ≤ 17. |
| 1,60–3,40 | Abre las alas con un pequeño rebote, baja la cabeza y recupera el equilibrio. | Destello corto en la punta, onda visual hasta el borde y polvo helado ascendente. Una sacudida leve. |

**Prueba.** Coloca personajes a 16,9 y 17,1 studs. El primero recibe 18 y el segundo queda intacto. La onda posterior no vuelve a dañar. Retira el cilindro de aviso antiguo y su bucle al activar la nueva versión.

## 6. Corte del Segundero · enseñar a apartarse

**Lectura del jugador.** El jefe mira a un objetivo, echa el brazo atrás y apunta el cristal como una aguja. Cruza uno de los bordes laterales.

1. **0,00 s.** Elige al jugador válido más lejano. Guarda la dirección horizontal desde el jefe hasta su posición. Fija un carril que comienza en el jefe, mide 76 de largo y tiene 4 studs a cada lado del eje. Recorta el dibujo al límite del suelo jugable. El carril permanece inmóvil aunque el jugador se mueva.
2. **0,00–0,55 s.** La mirada anticipa el disparo. Gira el cuerpo hacia el eje fijado, lleva el hombro armado hacia atrás y adelanta el puño libre. Si el objetivo está detrás, gira el cuerpo completo sobre su eje vertical en el cliente. Usa la misma orientación para el arma y el aviso.
3. **0,55–1,07 s.** Flexiona el codo y alinea el cristal. Dos líneas paralelas y pequeñas divisiones transversales muestran ancho y dirección. Concentra la luz en la esfera del báculo.
4. **1,07–1,25 s.** Adelanta el hombro, extiende el brazo y frena en seco. A 1,25 s ilumina el carril completo con un haz fino y aplica 14 de daño dentro del rectángulo fijado.
5. **1,25–2,45 s.** Deja que el hombro pase ligeramente la línea del pecho. Recoge el arma y deja que la melena termine el giro. Disipa el haz en 0,18 s. Sin sacudida.

**Prueba.** Con dos jugadores alineados ambos reciben el golpe una vez. A 4,1 studs del eje, detrás del origen o tras el extremo, ninguno recibe daño. Cambiar de dirección durante la carga no arrastra el carril.

## 7. Péndulo · enseñar a cambiar de lado

**Lectura del jugador.** El báculo barre un lado y vuelve por el otro. El jugador puede quedarse en el pasillo central, salir del disco o pasar al lado que ya recibió el golpe.

1. **0,00 s.** Fija el frente hacia el jugador válido más cercano. Dibuja un disco de radio 22. Deja libre un pasillo de 6 studs de ancho a lo largo del frente. Llama derecha a la derecha del jefe. Para que la perspectiva no confunda al jugador, señala las mitades con una y dos muescas.
2. **0,00–1,19 s.** Prepara el báculo a la derecha del jefe. Tuerce el torso unos 22°, recoge el ala derecha y abre la izquierda para compensar. Marca como peligro inmediato la mitad izquierda. La otra mitad queda con línea discontinua.
3. **1,19–1,40 s.** Barre hacia la izquierda con el pecho primero y la punta al final. Enciende dos estelas texturizadas entre el borde interior y la punta del cristal. Usa duraciones iniciales de 0,09 s para el filo y 0,22 s para la estela suave. Aplica 12 de daño a la izquierda a 1,40 s.
4. **1,40–2,56 s.** Apaga por completo la marca de la izquierda. Resalta la derecha. Sostén el brazo al final del arco, deja que la melena lo alcance y carga el hombro opuesto. Mantén el eje original.
5. **2,56–2,80 s.** Invierte el giro. Aplica 12 de daño a la derecha a 2,80 s. Las chispas siguen el recorrido del cristal con pequeños desfases.
6. **2,80–4,20 s.** Frena el báculo con el codo, repliega el ala contraria y devuelve el torso al centro. Apaga las dos estelas.

**Prueba.** Si la coordenada lateral firmada es negativa hacia la izquierda, el primer golpe exige lateral ≤ −3 y el segundo ≥ 3. Ambos exigen distancia ≤ 22. Un jugador a 0 o ±2,9 permanece a salvo. Quien cambia de lado en el momento equivocado puede recibir ambos impactos.

## 8. Eco inverso · enseñar a abandonar posiciones anteriores

**Lectura del jugador.** El jefe registra dos lugares y los golpea en orden inverso. El jugador debe recordar dónde estuvo y seguir desplazándose. La habilidad nunca teletransporta ni inmoviliza al jugador.

1. **0,00 s.** Elige un jugador válido, alternando entre participantes en usos sucesivos. Guarda su posición horizontal A sobre el suelo. El jefe extiende el puño libre hacia él. Coloca un círculo de radio 7 con dos muescas, porque explotará en segundo lugar.
2. **0,80 s.** Guarda la posición B del mismo personaje. Marca otro círculo de radio 7 con una muesca y borde continuo. Une ambos con un hilo tenue que indique el sentido B → A. El hilo es decorativo. Si los centros coinciden, conserva un solo contorno y dos pulsaciones de cuenta atrás.
3. **0,80–1,72 s.** Lleva el puño al pecho como si tirara del hilo. Gira el halo en sentido inverso unos 30°. Invierte suavemente la marcha de los engranajes y recoge las alas.
4. **1,72–2,00 s.** Lanza el puño hacia B. Las motas se comprimen hacia el centro y saltan en vertical. A 2,00 s aplica 13 de daño en B y apaga su marca. Resalta A de inmediato.
5. **2,00–3,20 s.** Repite al revés parte del gesto inicial, con el codo alto y la mirada fija en A. Aplica 13 en A a 3,20 s. Si se superponen las zonas, comprueba la posición real del jugador en cada instante.
6. **3,20–4,70 s.** Suelta la tensión del brazo, deja caer los hombros y devuelve gradualmente las ruedas a su marcha normal. Borra el hilo y ambos avisos.

**Prueba.** Tras fijar B, cambia de dirección. Los círculos deben permanecer donde se registraron. Si el objetivo desaparece antes de tomar B, cancela el ataque y limpia A. Una vez fijados ambos puntos, las zonas se resuelven sobre los participantes válidos que sigan en la sala.

## 9. Medianoche · cerrar la secuencia con dos decisiones

**Lectura del jugador.** Las alas cubren el cuerpo y las agujas se alinean arriba. Primero golpea la corona exterior. Después golpea el centro. Quien está fuera de todo el dibujo puede quedarse allí. Quien pelea cerca entra y sale.

| Tiempo | Cuerpo y arma | Efecto y combate |
| --- | --- | --- |
| 0,00–0,85 | Junta los antebrazos frente al pecho e inclina la cabeza. Las alas envuelven la silueta. | Dibuja dos circunferencias de radios 18 y 36. Raya solo la corona exterior. |
| 0,85–1,85 | Eleva ambos brazos, endereza el torso y lleva la punta del báculo hacia arriba. | Doce haces cortos convergen sobre el halo. Ilumina las divisiones del borde exterior. |
| 1,85–2,20 | Mantén una pausa arriba y abre ambas alas de golpe. | A 2,20 aplica 20 de daño solo si 18 < distancia ≤ 36. Levanta pequeñas columnas de luz en la corona. |
| 2,20–3,67 | Recoge las alas de nuevo, eleva el puño armado y dirige la mirada al suelo. | Apaga la corona. Marca de inmediato todo el disco de radio 18. Quedan 1,80 s completos para salir. |
| 3,67–4,00 | Detén el halo, acelera el descenso del brazo y planta el báculo. | A 4,00 aplica 24 de daño si la distancia es ≤ 18. Destello en el cristal, estallido vertical y una sacudida corta. |
| 4,00–6,40 | Mantén los hombros caídos y el báculo apoyado. Recupera primero la cabeza y después las alas. | Deja apagarse el brillo en menos de 0,60 s. El jefe permanece vulnerable durante toda la recuperación. |

**Prueba.** A 18 exactos solo corresponde el segundo golpe. A 18,1 solo corresponde el primero si el jugador permanece quieto. A 36,1 ninguno. Desde el centro debe ser posible salir andando tras ver el cambio de aviso.

## 10. Programa la decisión del jefe en el servidor

1. Conserva la firma del servicio y separa la selección de ataque, la geometría y la aplicación de daño. Usa una secuencia sencilla de estados. Al aparecer, espera 2 s en guardia. Después selecciona, avisa, resuelve cada impacto, recupera y vuelve a seleccionar. Al morir o retirarse, cancela todo.
2. **Fase 1, por encima de 900 de vida.** Empieza con Segundero si todos están lejos o con Pulso si alguien está a 22 studs o menos. Alterna Segundero, Pulso y Péndulo. Habilita Péndulo cuando haya alguien a 24 studs o menos. Salta las opciones fuera de alcance o en enfriamiento. Si todos permanecen lejos, vuelve a utilizar Segundero cuando esté listo.
3. **Al alcanzar 900 de vida o menos.** Marca la transición una sola vez. Termina el ataque y su recuperación si siguen en curso. Durante 1,8 s baja la cabeza, cruza los brazos, detén las ruedas 0,25 s y haz que arranquen al revés. Abre las alas de forma escalonada. El jefe sigue recibiendo daño. No borres las recargas.
4. **Fase 2.** Abre con Eco. Después prioriza Medianoche si hay alguien a 36 studs o menos. Continúa con Segundero, Péndulo, Eco y Pulso. Repite esa rotación incluyendo Medianoche cuando esté disponible. Si todos están lejos, alterna Eco y Segundero. Conserva los avisos completos incluso cuando baje la vida.
5. Deja al menos 0,45 s de guardia tras cada recuperación. Evita repetir el último movimiento cuando haya otra opción válida. Si nada está disponible, espera 0,25 s y vuelve a evaluar. Si no quedan participantes, suspende el ciclo. Nunca superpongas dos ataques.
6. Para elegir y volver a validar objetivos, exige que el jugador esté en la partida y tenga `InDungeon`, personaje actual, raíz, humanoide vivo y posición dentro de `CombatUtil.IsInsideArena`. Respeta `ForceField` y `Invulnerable`. Conserva la tolerancia vertical del pulso, inferior a 10 studs respecto del suelo.
7. Para calcular cada impacto, toma el desplazamiento XZ desde su origen. Usa magnitud para discos y coronas. Para el carril, proyecta sobre el frente y la derecha fijados al inicio. Exige avance entre 0 y 76 y lateral absoluto ≤ 4. Para Péndulo utiliza la regla del paso 7. Si la dirección tiene longitud casi cero, conserva el último frente válido.
8. Calcula cada plazo desde el mismo tiempo de inicio con `workspace:GetServerTimeNow()`. Antes de cada golpe comprueba que el jefe siga vivo, en la ronda correcta y con el mismo identificador de ataque. Registra los impactos por ataque, índice de golpe y usuario. El cliente nunca decide a quién se daña.
9. En muerte, destrucción, reinicio o cambio de ronda, invalida el ataque, detén las tareas y desconecta las señales. Ejecuta `onDied` una sola vez al morir. La victoria actual retira a los enemigos inmediatamente. Para el cierre visual, envía el último punto de suelo y deja allí un aro que se apaga en 0,35 s si la cámara aún muestra la sala. Evita retrasar la victoria o clonar el jefe entero.

## 11. Sincroniza animaciones, efectos y cámara

1. Amplía el canal existente `AbilityEffect` con mensajes propios del reloj para inicio, segunda marca de Eco, cancelación y final. Incluye identificador de jefe y ataque, nombre del clip, tiempo inicial del servidor, origen, dirección y puntos fijados cuando correspondan. Conserva la información del ataque activo en el modelo para que un cliente que lo reciba tarde pueda reconstruirlo.
2. Crea `src/client/Controllers/VFX/BossRelojVFX.luau`. Enlázalo desde `VFXController.HandleEffect`. Usa exactamente las dimensiones de la configuración compartida. Los avisos esenciales necesitan entrega fiable. Reserva los mensajes prescindibles para chispas o detalles que puedan perderse sin afectar la esquiva.
3. En el cliente calcula cuánto tiempo ha pasado desde el inicio. Entra en la pose y el aviso correspondientes. Si un impacto ya pasó, evita volver a reproducirlo. Descarta mensajes antiguos y elimina la marca previa al cancelar. Comprueba también que un jugador que haya vuelto al lobby deje de ver efectos.
4. En VFX Editor ajusta por capas. Empieza con el contorno, añade la carga, un destello de 0,06–0,10 s, el cuerpo del impacto de 0,20–0,35 s y restos de hasta 0,60 s. Para las ráfagas usa `EmitCount`, `EmitDelay` y `EmitDuration` si utilizas el reproductor de la skill. Si el proyecto carece de ese reproductor, programa esos mismos tiempos en el módulo local.
5. Para las estelas, coloca dos `Attachment` en el cristal. Actívalas solo durante el barrido. Evita dejar estelas al recolocar el arma. Guarda las texturas propias y su correspondencia de recursos en `vfx/BossReloj/`. Trabaja con recursos existentes o vistas previas locales y señala lo que quede pendiente de subir.
6. **Cámara.** El cliente ya asigna `cam.CFrame` en `ClientController.client.luau`. Compón la rotación que devuelve `CameraShaker:Update(dt)` sobre el encuadre recién calculado por `CameraController.ComputeCameraCFrame`. Usa una única actualización por fotograma. Evita combinarla con `TriggerScreenShake` en el mismo golpe.
7. Empieza con una sacudida de magnitud 0,45 durante 0,18 s en Pulso y 0,85 durante 0,28 s en el cierre de Medianoche. Usa influencia de posición cero, atenúa por distancia hasta anularla a 45 studs y reduce a la mitad en móvil. Respeta la opción de movimiento reducido si existe. No cambies el zoom ni bloquees la cámara.
8. El modelo tiene más de 13 000 piezas. Recorre sus descendientes una sola vez al registrarlo. Reutiliza los avisos y evita crear objetos en cada fotograma. En calidad baja reduce primero chispas, polvo, luces y estelas secundarias. Conserva el perímetro, el orden de los impactos y los tiempos de aviso. Detén `spr`, emisiones, estelas y sacudidas al cancelar.

## 12. Prueba, corrige y entrega

1. **Poses.** Revisa cada ataque en cámara lenta y a velocidad normal. Comprueba el frente, perfil, espalda y cámara isométrica del juego. Como referencia, el desplazamiento inicial de cámara es (42, 58, 42) y el campo de visión es 32°. Usa también los modos amplio y cercano.
2. **Coincidencia visual.** Para cada golpe captura el comienzo del aviso, la carga máxima, el contacto, 0,30 s después y el final de la recuperación. Compara la punta o gesto de descarga, el cambio del suelo y el registro de daño del servidor. Usa reproducción lenta para revisar las estelas.
3. **Esquiva sin mejoras.** Prueba con la marcha base de 15 studs/s de `MovementConfig`, sin carrera ni dash. Desde el centro hacen falta unos 1,13 s para abandonar Pulso y 1,20 s para recorrer 18 studs en Medianoche. Mide también la reacción real en pantalla táctil. Si falta tiempo, amplía el aviso y desplaza las claves correspondientes.
4. **Multijugador.** Inicia un servidor con dos clientes. Repite con latencia simulada. Prueba los bordes de cada zona, dos jugadores en la misma zona, un objetivo protegido, un jugador en el lobby, reaparición, cambio de objetivo y desconexión durante Eco. Verifica que nadie reciba un golpe duplicado.
5. **Interrupciones.** Derrota al jefe en plena carga, entre los dos golpes y durante la transición. Reinicia la ronda con un aviso activo. Comprueba que no quede daño pendiente, luz, hilo, movimiento de cámara ni conexión activa.
6. **Rendimiento.** Ejecuta tres encuentros consecutivos en PC y emulador móvil, en horizontal y vertical. Si hay un teléfono disponible, repite en hardware real. Compara con el paso 1 durante Medianoche y habilidades simultáneas de los jugadores. Registra dispositivo, calidad, tiempo por fotograma, memoria y red. Si hay caídas, baja una capa cosmética cada vez y vuelve a medir.
7. **Partida completa.** Construye una copia nueva con Rojo. Juega desde la ronda 3 hasta la victoria de la 4 usando ataques normales. Verifica tienda, portal, barra de vida, recompensas y lobby. Revisa la ventana Salida y confirma que el jefe original de cada otra ronda sigue funcionando.

### Lista final de Sol

- [ ] Cinco clips editables con los tiempos de la tabla y transición de fase.
- [ ] Reposo conservado, arma unida, pies apoyados y melena con movimiento secundario.
- [ ] Avisos legibles y daño validado en el servidor, con una sola aplicación por golpe y jugador.
- [ ] Efectos y cámara locales con limpieza al interrumpir el combate.
- [ ] Copia local de prueba, fuentes modificadas y configuración de balance.
- [ ] Una grabación desde la cámara del jugador que muestre los cinco ataques, la transición y una esquiva de cada patrón.
- [ ] Resumen de resultados, valores ajustados y pruebas pendientes. Deja la publicación para una autorización aparte.
